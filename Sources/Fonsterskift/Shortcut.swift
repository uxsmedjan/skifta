import AppKit
import Carbon.HIToolbox

/// Intercept only the selected chord. Never change macOS's saved shortcuts.
final class Shortcut {
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var sequence = KeySequence()
    var onAction: (KeySequence.Response) -> Void = { _ in }
    var running: Bool { tap.map { CGEvent.tapIsEnabled(tap: $0) } ?? false }

    @discardableResult
    func start() -> Bool {
        if running { return true }
        stop()
        let types: [CGEventType] = [.keyDown, .keyUp, .flagsChanged]
        let mask = types.reduce(CGEventMask(0)) { $0 | 1 << $1.rawValue }
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: mask, callback: { _, type, event, context in
                guard let context else { return Unmanaged.passUnretained(event) }
                let receiver = Unmanaged<Shortcut>.fromOpaque(context).takeUnretainedValue()
                return receiver.filter(type, event) ? nil : Unmanaged.passUnretained(event)
            }, userInfo: Unmanaged.passUnretained(self).toOpaque()
        ), let source = CFMachPortCreateRunLoopSource(nil, port, 0) else { return false }
        tap = port
        self.source = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        return running
    }

    func stop() {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let tap { CFMachPortInvalidate(tap) }
        tap = nil
        source = nil
        sequence = KeySequence()
    }

    private func filter(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            sequence = KeySequence()
            DispatchQueue.main.async { self.onAction(.abort) }
            return false
        }
        let key: KeySequence.Key
        if type == .flagsChanged {
            key = .modifier
        } else {
            switch Int(event.getIntegerValueField(.keyboardEventKeycode)) {
            case kVK_Tab: key = .tab
            case kVK_Escape: key = .escape
            default:
                guard sequence.cycling else { return false }
                key = .other
            }
        }
        let flags = event.flags
        let result = sequence.handle(key, down: type == .keyDown, command: flags.contains(.maskCommand),
                                     shift: flags.contains(.maskShift),
                                     extraModifier: !flags.intersection([.maskAlternate, .maskControl]).isEmpty)
        switch result {
        case .pass: return false
        case .swallow: return true
        default:
            DispatchQueue.main.async { self.onAction(result) }
            return result == .cancel || key == .tab && result != .abort
        }
    }

    deinit { stop() }
}
