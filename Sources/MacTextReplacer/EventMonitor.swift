import AppKit
import ApplicationServices
import MacTextReplacerCore

private let syntheticEventMarker: Int64 = 0x4D_54_52_01

private let eventTapCallback: CGEventTapCallBack = { _, type, event, userInfo in
    guard let userInfo else {
        return Unmanaged.passUnretained(event)
    }
    let monitor = Unmanaged<EventMonitor>.fromOpaque(userInfo).takeUnretainedValue()
    return monitor.handle(type: type, event: event)
}

final class EventMonitor: @unchecked Sendable {
    private var detector: ShortcutDetector
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var focusedElement: AXUIElement?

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
            return false
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        eventTap = tap
        runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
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
    }

    fileprivate func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let eventTap {
                CGEvent.tapEnable(tap: eventTap, enable: true)
            }
            return Unmanaged.passUnretained(event)
        }

        guard event.getIntegerValueField(.eventSourceUserData) != syntheticEventMarker else {
            return Unmanaged.passUnretained(event)
        }
        if type == .leftMouseDown || type == .rightMouseDown || type == .otherMouseDown {
            resetContext()
            return Unmanaged.passUnretained(event)
        }
        guard type == .keyDown, isEnabled else {
            return Unmanaged.passUnretained(event)
        }
        guard BravePolicy.allows(bundleIdentifier: NSWorkspace.shared.frontmostApplication?.bundleIdentifier) else {
            resetContext()
            return Unmanaged.passUnretained(event)
        }
        guard let field = AccessibilityInspector.focusedField(),
              field.descriptor.allowsTextReplacement else {
            resetContext()
            return Unmanaged.passUnretained(event)
        }

        if let focusedElement, !CFEqual(focusedElement, field.element) {
            detector.reset()
        }
        focusedElement = field.element

        let input = textInput(for: event)
        guard case let .replace(shortcut, replacement) = detector.process(input) else {
            return Unmanaged.passUnretained(event)
        }

        let inserted = insert(replacement: replacement, deleting: shortcut.count, in: field.element)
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

        var events: [CGEvent] = []
        for _ in 0..<characterCount {
            guard let keyDown = makeKeyEvent(keyCode: 51, isDown: true),
                  let keyUp = makeKeyEvent(keyCode: 51, isDown: false) else {
                return false
            }
            events.append(keyDown)
            events.append(keyUp)
        }
        guard let textEvents = makeTextEvents(replacement + " ") else {
            return false
        }
        events.append(contentsOf: textEvents)

        for event in events {
            event.post(tap: .cghidEventTap)
        }
        return true
    }

    private func makeKeyEvent(keyCode: CGKeyCode, isDown: Bool) -> CGEvent? {
        guard let event = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: isDown) else {
            return nil
        }
        event.setIntegerValueField(.eventSourceUserData, value: syntheticEventMarker)
        return event
    }

    private func makeTextEvents(_ text: String) -> [CGEvent]? {
        var events: [CGEvent] = []
        var chunk = ""
        var unitCount = 0

        for scalar in text.unicodeScalars {
            let scalarText = String(scalar)
            let scalarUnitCount = scalarText.utf16.count
            if unitCount > 0, unitCount + scalarUnitCount > 16 {
                guard let chunkEvents = makeTextChunkEvents(chunk) else {
                    return nil
                }
                events.append(contentsOf: chunkEvents)
                chunk.removeAll(keepingCapacity: true)
                unitCount = 0
            }
            chunk.append(contentsOf: scalarText)
            unitCount += scalarUnitCount
        }

        if !chunk.isEmpty {
            guard let chunkEvents = makeTextChunkEvents(chunk) else {
                return nil
            }
            events.append(contentsOf: chunkEvents)
        }
        return events
    }

    private func makeTextChunkEvents(_ text: String) -> [CGEvent]? {
        let units = Array(text.utf16)
        var events: [CGEvent] = []
        for isDown in [true, false] {
            guard let event = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: isDown) else {
                return nil
            }
            event.setIntegerValueField(.eventSourceUserData, value: syntheticEventMarker)
            units.withUnsafeBufferPointer { buffer in
                event.keyboardSetUnicodeString(stringLength: buffer.count, unicodeString: buffer.baseAddress)
            }
            events.append(event)
        }
        return events
    }

    private func resetContext() {
        detector.reset()
        focusedElement = nil
    }
}
