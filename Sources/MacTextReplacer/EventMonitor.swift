import AppKit
import ApplicationServices
import MacTextReplacerCore
import OSLog

private let syntheticEventMarker: Int64 = 0x4D_54_52_01

private let eventTapCallback: CGEventTapCallBack = { _, type, event, userInfo in
    guard let userInfo else {
        return Unmanaged.passUnretained(event)
    }
    let monitor = Unmanaged<EventMonitor>.fromOpaque(userInfo).takeUnretainedValue()
    return monitor.handle(type: type, event: event)
}

final class PasteboardReplacementSession: @unchecked Sendable {
    private struct ItemSnapshot {
        let representations: [(type: NSPasteboard.PasteboardType, data: Data)]
    }

    private var pasteboard: NSPasteboard?
    private var snapshot: [ItemSnapshot] = []
    private var temporaryChangeCount: Int?

    func begin(replacement: String, on pasteboard: NSPasteboard) -> Bool {
        guard self.pasteboard == nil else {
            return false
        }

        let originalChangeCount = pasteboard.changeCount
        var snapshot: [ItemSnapshot] = []
        for item in pasteboard.pasteboardItems ?? [] {
            var representations: [(type: NSPasteboard.PasteboardType, data: Data)] = []
            for type in item.types {
                guard let data = item.data(forType: type) else {
                    return false
                }
                let detachedData = data.withUnsafeBytes { Data($0) }
                representations.append((type: type, data: detachedData))
            }
            snapshot.append(ItemSnapshot(representations: representations))
        }

        guard pasteboard.changeCount == originalChangeCount else {
            return false
        }

        self.pasteboard = pasteboard
        self.snapshot = snapshot
        temporaryChangeCount = pasteboard.clearContents()
        guard pasteboard.setString(replacement, forType: .string) else {
            restoreIfUnchanged()
            return false
        }
        temporaryChangeCount = pasteboard.changeCount
        return true
    }

    func restoreIfUnchanged() {
        defer {
            pasteboard = nil
            snapshot = []
            temporaryChangeCount = nil
        }
        guard let pasteboard,
              let temporaryChangeCount,
              pasteboard.changeCount == temporaryChangeCount else {
            return
        }

        var items: [NSPasteboardItem] = []
        for itemSnapshot in snapshot {
            let item = NSPasteboardItem()
            for representation in itemSnapshot.representations {
                guard item.setData(representation.data, forType: representation.type) else {
                    return
                }
            }
            items.append(item)
        }

        // Preparing representations may take time; check ownership again before clearing.
        guard pasteboard.changeCount == temporaryChangeCount else {
            return
        }
        pasteboard.clearContents()
        guard !items.isEmpty else {
            return
        }
        pasteboard.writeObjects(items)
    }
}

final class EventMonitor: @unchecked Sendable {
    private static let logger = Logger(
        subsystem: "app.mactextreplacer.local",
        category: "EventMonitor"
    )

    private var detector: ShortcutDetector
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var focusedElement: AXUIElement?
    private var pasteboardSession: PasteboardReplacementSession?
    private let diagnosticsEnabled = UserDefaults.standard.bool(forKey: "diagnosticsEnabled")

    var isEnabled = true {
        didSet {
            detector.reset()
            focusedElement = nil
        }
    }

    init(replacements: [Replacement]) {
        detector = ShortcutDetector(replacements: replacements)
    }

    deinit {
        stop()
    }

    func update(replacements: [Replacement]) {
        detector.update(replacements: replacements)
    }

    func start() -> Bool {
        guard eventTap == nil else {
            return true
        }

        let monitoredTypes: [CGEventType] = [
            .keyDown,
            .leftMouseDown,
            .rightMouseDown,
            .otherMouseDown
        ]
        let mask = monitoredTypes.reduce(CGEventMask(0)) { partialResult, type in
            partialResult | (CGEventMask(1) << type.rawValue)
        }
        let pointer = Unmanaged.passUnretained(self).toOpaque()
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: eventTapCallback,
            userInfo: pointer
        ) else {
            diagnostic(
                "start failed: event tap unavailable listen=\(CGPreflightListenEventAccess()) post=\(CGPreflightPostEventAccess()) accessibility=\(AXIsProcessTrusted())"
            )
            return false
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        eventTap = tap
        runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        diagnostic(
            "start succeeded: listen=\(CGPreflightListenEventAccess()) post=\(CGPreflightPostEventAccess()) accessibility=\(AXIsProcessTrusted())"
        )
        return true
    }

    func stop() {
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: false)
            CFMachPortInvalidate(eventTap)
        }
        runLoopSource = nil
        eventTap = nil
        detector.reset()
        focusedElement = nil
        pasteboardSession?.restoreIfUnchanged()
        pasteboardSession = nil
    }

    fileprivate func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            diagnostic("event tap was disabled and has been re-enabled")
            if let eventTap {
                CGEvent.tapEnable(tap: eventTap, enable: true)
            }
            return Unmanaged.passUnretained(event)
        }

        guard event.getIntegerValueField(.eventSourceUserData) != syntheticEventMarker else {
            return Unmanaged.passUnretained(event)
        }
        if type == .leftMouseDown || type == .rightMouseDown || type == .otherMouseDown {
            diagnostic("context reset: mouse event")
            resetContext()
            return Unmanaged.passUnretained(event)
        }
        guard type == .keyDown else {
            return Unmanaged.passUnretained(event)
        }
        guard isEnabled else {
            diagnostic("key ignored: monitor paused")
            return Unmanaged.passUnretained(event)
        }
        let bundleIdentifier = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        guard BravePolicy.allows(bundleIdentifier: bundleIdentifier) else {
            diagnostic("key ignored: frontmost bundle=\(bundleIdentifier ?? "nil")")
            resetContext()
            return Unmanaged.passUnretained(event)
        }
        guard let field = AccessibilityInspector.focusedField() else {
            diagnostic("key ignored: no focused accessibility element")
            resetContext()
            return Unmanaged.passUnretained(event)
        }
        guard field.descriptor.allowsTextReplacement else {
            diagnostic("key ignored: \(fieldDescription(field.descriptor))")
            resetContext()
            return Unmanaged.passUnretained(event)
        }

        if let focusedElement, !CFEqual(focusedElement, field.element) {
            diagnostic("context reset: focused accessibility element changed")
            detector.reset()
        }
        focusedElement = field.element

        let input = textInput(for: event)
        guard case let .replace(shortcut, replacement) = detector.process(input) else {
            diagnostic("key accepted: input=\(inputKind(input)) replacement=no")
            return Unmanaged.passUnretained(event)
        }

        diagnostic("replacement requested: shortcutLength=\(shortcut.count)")
        let inserted = insert(replacement: replacement, deleting: shortcut.count, in: field.element)
        diagnostic("replacement completed: inserted=\(inserted)")
        return inserted ? nil : Unmanaged.passUnretained(event)
    }

    private func textInput(for event: CGEvent) -> TextInput {
        let flags = event.flags
        if flags.contains(.maskCommand) || flags.contains(.maskControl) {
            return .navigation
        }

        switch event.getIntegerValueField(.keyboardEventKeycode) {
        case 49:
            return .space
        case 51:
            return .backspace
        case 36, 48, 53, 115, 116, 117, 119, 121, 123, 124, 125, 126:
            return .navigation
        default:
            var length = 0
            var characters = [UniChar](repeating: 0, count: 8)
            event.keyboardGetUnicodeString(
                maxStringLength: characters.count,
                actualStringLength: &length,
                unicodeString: &characters
            )
            guard length > 0 else {
                return .navigation
            }
            return .character(String(utf16CodeUnits: characters, count: length))
        }
    }

    private func insert(
        replacement: String,
        deleting characterCount: Int,
        in expectedElement: AXUIElement
    ) -> Bool {
        guard BravePolicy.allows(bundleIdentifier: NSWorkspace.shared.frontmostApplication?.bundleIdentifier),
              let field = AccessibilityInspector.focusedField(),
              field.descriptor.allowsTextReplacement,
              CFEqual(field.element, expectedElement) else {
            resetContext()
            return false
        }

        guard pasteboardSession == nil else {
            return false
        }

        var events: [CGEvent] = []
        for _ in 0..<characterCount {
            guard let keyDown = makeKeyEvent(keyCode: 51, isDown: true),
                  let keyUp = makeKeyEvent(keyCode: 51, isDown: false) else {
                return false
            }
            events.append(keyDown)
            events.append(keyUp)
        }
        guard let pasteDown = makeKeyEvent(keyCode: 9, isDown: true, flags: .maskCommand),
              let pasteUp = makeKeyEvent(keyCode: 9, isDown: false, flags: .maskCommand) else {
            return false
        }
        events.append(pasteDown)
        events.append(pasteUp)

        let session = PasteboardReplacementSession()
        guard session.begin(replacement: replacement, on: .general) else {
            return false
        }
        // Reading promised clipboard data can delay us or display a permission prompt.
        guard BravePolicy.allows(bundleIdentifier: NSWorkspace.shared.frontmostApplication?.bundleIdentifier),
              let currentField = AccessibilityInspector.focusedField(),
              currentField.descriptor.allowsTextReplacement,
              CFEqual(currentField.element, expectedElement) else {
            session.restoreIfUnchanged()
            resetContext()
            return false
        }
        pasteboardSession = session

        for event in events {
            event.post(tap: .cghidEventTap)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(300)) { [weak self, session] in
            session.restoreIfUnchanged()
            if self?.pasteboardSession === session {
                self?.pasteboardSession = nil
            }
        }
        return true
    }

    private func makeKeyEvent(
        keyCode: CGKeyCode,
        isDown: Bool,
        flags: CGEventFlags = []
    ) -> CGEvent? {
        guard let event = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: isDown) else {
            return nil
        }
        event.flags = flags
        event.setIntegerValueField(.eventSourceUserData, value: syntheticEventMarker)
        return event
    }

    private func resetContext() {
        detector.reset()
        focusedElement = nil
    }

    private func diagnostic(_ message: String) {
        guard diagnosticsEnabled else {
            return
        }
        Self.logger.notice("\(message, privacy: .public)")
    }

    private func inputKind(_ input: TextInput) -> String {
        switch input {
        case .character:
            return "character"
        case .space:
            return "space"
        case .backspace:
            return "backspace"
        case .navigation:
            return "navigation"
        }
    }

    private func fieldDescription(_ field: EditableField) -> String {
        "field role=\(field.role ?? "nil") subrole=\(field.subrole ?? "nil") valueSettable=\(field.valueIsSettable) selectedTextSettable=\(field.selectedTextIsSettable) protected=\(field.isProtected)"
    }
}
