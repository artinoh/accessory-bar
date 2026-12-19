import AppKit
import ApplicationServices

final class PointerService {
    private let contacts = TrackpadContacts()
    private var click = MiddleClick()
    private var desktopSwipe = DesktopSwipeFilter()
    private var tap: CFMachPort?
    private var timer: Timer?
    private let changed: () -> Void
    private let defaults: UserDefaults
    private var scroll: ScrollSpeed
    private var eventMask: CGEventMask = 0

    init(defaults: UserDefaults = .standard, changed: @escaping () -> Void) {
        self.defaults = defaults
        self.changed = changed
        scroll = ScrollSpeed(defaults.object(forKey: "scrollSpeed") as? Double ?? 1)
    }

    var speed: Double { scroll.multiplier }
    var middleClickEnabled: Bool { defaults.bool(forKey: "threeFingerMiddleClick") }
    var swipeArrowsEnabled: Bool { defaults.bool(forKey: "fourFingerSwipeArrows") }
    var gesturesEnabled: Bool { middleClickEnabled || swipeArrowsEnabled }
    var gesturesActive: Bool { tap != nil && contacts.count > 0 }
    private(set) var needsAccess = false

    func setSpeed(_ value: Double) {
        let next = ScrollSpeed(value)
        guard speed != next.multiplier else { return }
        let toggle = (speed == 1) != (next.multiplier == 1)
        scroll = next
        defaults.set(speed, forKey: "scrollSpeed")
        if toggle { start(prompt: true) }
    }

    func setMiddleClick(_ value: Bool) {
        defaults.set(value, forKey: "threeFingerMiddleClick")
        start(prompt: value)
        changed()
    }

    func setSwipeArrows(_ value: Bool) {
        defaults.set(value, forKey: "fourFingerSwipeArrows")
        start(prompt: value)
        changed()
    }

    func start(prompt: Bool = false) {
        timer?.invalidate()
        guard gesturesEnabled || speed != 1 else {
            stop()
            if needsAccess {
                needsAccess = false
                changed()
            }
            return
        }
        sync()
        if prompt && needsAccess {
            let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
            _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
        }
        timer = Timer.scheduledTimer(withTimeInterval: 4, repeats: true) { [weak self] _ in self?.sync() }
        timer?.tolerance = 0.5
    }

    private func sync() {
        let previous = (gesturesActive, needsAccess)
        defer { if (gesturesActive, needsAccess) != previous { changed() } }
        needsAccess = !AXIsProcessTrusted()
        guard !needsAccess else { stop(); return }
        if gesturesEnabled {
            let send: (ArrowKey) -> Void = { [weak self] key in
                guard let self, self.gesturesActive, self.swipeArrowsEnabled else { return }
                key.press()
            }
            contacts.refresh(onSwipe: swipeArrowsEnabled ? send : nil)
        } else {
            contacts.stop()
        }
        var events: [CGEventType] = []
        if contacts.count > 0 {
            if middleClickEnabled {
                events = [.leftMouseDown, .leftMouseDragged, .leftMouseUp,
                          .rightMouseDown, .rightMouseDragged, .rightMouseUp]
            }
            if swipeArrowsEnabled { events += [DesktopSwipeFilter.gesture, DesktopSwipeFilter.dock] }
        }
        if speed != 1 { events.append(.scrollWheel) }
        let mask = events.reduce(CGEventMask(0)) { $0 | 1 << $1.rawValue }
        guard mask != eventMask else { return }
        removeTap()
        if mask != 0 { installTap(mask) }
    }

    private func installTap(_ mask: CGEventMask) {
        let context = Unmanaged.passUnretained(self).toOpaque()
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
            options: .defaultTap, eventsOfInterest: mask, callback: { _, type, event, context in
                if let context {
                    let service = Unmanaged<PointerService>.fromOpaque(context).takeUnretainedValue()
                    if service.suppress(type, event) { return nil }
                }
                return Unmanaged.passUnretained(event)
            }, userInfo: context) else { return }
        eventMask = mask
        tap = port
        let source = CFMachPortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
    }

    private func suppress(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            click = MiddleClick()
            desktopSwipe = DesktopSwipeFilter()
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
        } else if type == .scrollWheel {
            scroll.apply(to: event)
        } else if type == DesktopSwipeFilter.gesture || type == DesktopSwipeFilter.dock {
            return desktopSwipe.suppress(type, event, fourFingers: contacts.hasFingers(4))
        } else {
            click.remap(event, threeFingers: contacts.hasFingers(3))
        }
        return false
    }

    private func removeTap() {
        eventMask = 0
        if let tap { CFMachPortInvalidate(tap) }
        tap = nil
        click = MiddleClick()
        desktopSwipe = DesktopSwipeFilter()
    }

    private func stop() {
        removeTap()
        contacts.stop()
    }

    deinit {
        timer?.invalidate()
        stop()
    }
}
