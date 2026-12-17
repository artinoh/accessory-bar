import AppKit
import ApplicationServices

struct MiddleClick {
    private var press: CGEventType?

    mutating func remap(_ event: CGEvent, threeFingers: Bool) {
        let type: CGEventType
        switch event.type {
        case .leftMouseDown, .rightMouseDown:
            if press == event.type { press = nil }
            guard threeFingers, press == nil else { return }
            press = event.type
            type = .otherMouseDown
        case .leftMouseDragged where press == .leftMouseDown,
             .rightMouseDragged where press == .rightMouseDown:
            type = .otherMouseDragged
        case .leftMouseUp where press == .leftMouseDown,
             .rightMouseUp where press == .rightMouseDown:
            press = nil
            type = .otherMouseUp
        default:
            return
        }
        event.type = type
        event.setIntegerValueField(.mouseEventButtonNumber, value: Int64(CGMouseButton.center.rawValue))
        event.setIntegerValueField(.mouseEventClickState, value: 1)
    }
}

final class MiddleClickService {
    private let contacts = TrackpadContacts()
    private var click = MiddleClick()
    private var tap: CFMachPort?
    private var timer: Timer?
    private let changed: () -> Void

    init(changed: @escaping () -> Void) {
        self.changed = changed
    }

    var enabled: Bool { UserDefaults.standard.bool(forKey: "threeFingerMiddleClick") }
    var active: Bool { tap != nil && contacts.count > 0 }
    var awaitingTrackpad: Bool { contacts.count == 0 }

    func setEnabled(_ value: Bool) {
        UserDefaults.standard.set(value, forKey: "threeFingerMiddleClick")
        if value && !AXIsProcessTrusted() {
            let prompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
            _ = AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary)
        }
        start()
        changed()
    }

    func start() {
        timer?.invalidate()
        guard enabled else { stop(); return }
        sync()
        timer = Timer.scheduledTimer(withTimeInterval: 4, repeats: true) { [weak self] _ in self?.sync() }
        timer?.tolerance = 0.5
    }

    private func sync() {
        let previous = active
        defer { if active != previous { changed() } }
        guard AXIsProcessTrusted() else { stop(); return }
        contacts.refresh()
        if tap == nil && contacts.count > 0 { installTap() }
    }

    private func installTap() {
        let events: [CGEventType] = [.leftMouseDown, .leftMouseDragged, .leftMouseUp,
                                     .rightMouseDown, .rightMouseDragged, .rightMouseUp]
        let mask = events.reduce(CGEventMask(0)) { $0 | 1 << $1.rawValue }
        let context = Unmanaged.passUnretained(self).toOpaque()
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
            options: .defaultTap, eventsOfInterest: mask, callback: { _, type, event, context in
                if let context {
                    let service = Unmanaged<MiddleClickService>.fromOpaque(context).takeUnretainedValue()
                    service.handle(type, event)
                }
                return Unmanaged.passUnretained(event)
            }, userInfo: context) else { return }
        tap = port
        let source = CFMachPortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
    }

    private func handle(_ type: CGEventType, _ event: CGEvent) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            click = MiddleClick()
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
        } else {
            click.remap(event, threeFingers: contacts.hasThreeFingers)
        }
    }

    private func stop() {
        if let tap { CFMachPortInvalidate(tap) }
        tap = nil
        click = MiddleClick()
        contacts.stop()
    }

    deinit {
        timer?.invalidate()
        stop()
    }
}
