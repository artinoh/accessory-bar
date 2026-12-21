import AppKit

final class DeskSession {
    enum Status: String {
        case waiting = "Waiting for the monitor"
        case ready = "Keyboard and trackpad connected"
        case connecting = "Connecting keyboard and trackpad…"
        case failed = "Check Bluetooth and power on both devices"
        case releaseFailed = "Couldn’t release both devices"
    }

    private let desk: MonitorDesk
    private let link: InputLink
    private var attached = false
    private var deadline: TimeInterval = 0
    private var attempt = 0
    private(set) var status = Status.waiting

    init(desk: MonitorDesk, link: InputLink) {
        self.desk = desk
        self.link = link
    }

    func update(_ usb: [USBDevice], now: TimeInterval, retry: Bool = false) {
        guard desk.present(in: usb) else {
            guard attached else { return }
            attached = false
            link.cancel()
            status = .waiting
            for input in desk.inputs where !link.release(input.address) { status = .releaseFailed }
            return
        }
        let missing = desk.inputs.filter { input in
            !link.connected(input.address) && !usb.contains { $0.model == input.model }
        }
        if !attached || retry || status == .ready {
            deadline = now + 90
            attempt = 0
        }
        attached = true
        if missing.isEmpty {
            status = .ready
        } else if now >= deadline {
            link.cancel()
            status = .failed
        } else {
            status = .connecting
            if link.connect(missing[attempt % missing.count].address) { attempt += 1 }
        }
    }

    func stop() { link.cancel() }
}

final class MonitorSwitch: NSObject {
    private let key = "monitorDesk"
    private let changed: () -> Void
    private var session: DeskSession?
    private var watcher: USBChanges?
    private var pending: DispatchWorkItem?
    private var sleeping = false
    private(set) var learning = false
    private(set) var message: String?
    var enabled: Bool { session != nil }
    var needsAttention: Bool { learning || session?.status == .failed || session?.status == .connecting }

    init(changed: @escaping () -> Void) {
        self.changed = changed
        super.init()
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(willSleep), name: NSWorkspace.willSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(didWake), name: NSWorkspace.didWakeNotification, object: nil)
    }

    func start() {
        guard let data = UserDefaults.standard.data(forKey: key),
              let desk = try? JSONDecoder().decode(MonitorDesk.self, from: data) else { return }
        watch(desk)
    }

    func enroll() {
        guard !learning, !enabled else { return }
        learning = true
        message = "Looking for wired accessories…"
        changed()
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let report = BluetoothSource.report()
            let desk = USBDevice.connected().flatMap { MonitorDesk.learn(usb: $0, bluetooth: report) }
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.learning = false
                guard let desk, let data = try? JSONEncoder().encode(desk) else {
                    self.message = "Connect both devices to the monitor"
                    self.changed()
                    let alert = NSAlert()
                    alert.messageText = "Couldn’t identify a keyboard and trackpad"
                    alert.informativeText = "Turn on Bluetooth and connect both accessories to the same monitor with data cables. Wait for them to pair, then try again. Each model must match just one saved Bluetooth device."
                    alert.runModal()
                    return
                }
                UserDefaults.standard.set(data, forKey: self.key)
                self.watch(desk)
            }
        }
    }

    private func watch(_ desk: MonitorDesk) {
        guard let watcher = USBChanges(changed: { [weak self] in self?.schedule() }) else {
            message = "Couldn’t watch the USB hub"
            changed()
            return
        }
        self.watcher = watcher
        session = DeskSession(desk: desk, link: BluetoothLink())
        check()
    }

    func disable() {
        pending?.cancel()
        watcher = nil
        session?.stop()
        session = nil
        UserDefaults.standard.removeObject(forKey: key)
        message = nil
        changed()
    }

    private func schedule(after delay: TimeInterval = 1, retry: Bool = false) {
        pending?.cancel()
        guard session != nil, !sleeping else { return }
        let work = DispatchWorkItem { [weak self] in self?.check(retry: retry) }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    func check(retry: Bool = false) {
        pending?.cancel()
        guard let session, !sleeping else { return }
        guard let usb = USBDevice.connected() else { schedule(after: 2); return }
        session.update(usb, now: ProcessInfo.processInfo.systemUptime, retry: retry)
        if session.status == .connecting { schedule(after: 2) }
        if message != session.status.rawValue {
            message = session.status.rawValue
            changed()
        }
    }

    @objc private func willSleep() {
        check()
        sleeping = true
        pending?.cancel()
    }

    @objc private func didWake() {
        sleeping = false
        schedule(after: 2, retry: true)
    }
}
