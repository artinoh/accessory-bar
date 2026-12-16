import AppKit
import CoreAudio

final class BatteryMonitor {
    private let hid: BatterySource
    private let bluetooth: BatterySource
    private let charging: () -> ChargingReport
    private let changed: ([Reading]) -> Void
    private var current = [Reading]()
    private var timer: Timer?
    private var pending: DispatchWorkItem?
    private var polling = false
    private var again = false
    private let hardware = AudioObjectID(kAudioObjectSystemObject)
    private var devices = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDevices,
        mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    private lazy var audioChanged: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
        self?.scheduleRefresh()
    }

    init(hid: BatterySource = HIDSource(), bluetooth: BatterySource = BluetoothSource(),
         charging: @escaping () -> ChargingReport = ChargingReport.read,
         changed: @escaping ([Reading]) -> Void) {
        self.hid = hid
        self.bluetooth = bluetooth
        self.charging = charging
        self.changed = changed
    }

    func start() {
        AudioObjectAddPropertyListenerBlock(hardware, &devices, .main, audioChanged)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(scheduleRefresh),
            name: NSWorkspace.didWakeNotification, object: nil)
        let timer = Timer.scheduledTimer(withTimeInterval: 12, repeats: true) { [weak self] _ in self?.refresh() }
        timer.tolerance = 1
        self.timer = timer
        refresh()
    }

    deinit {
        timer?.invalidate()
        AudioObjectRemovePropertyListenerBlock(hardware, &devices, .main, audioChanged)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }

    @objc private func scheduleRefresh() {
        pending?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.refresh() }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: work)
    }

    func refresh() {
        guard !polling else { again = true; return }
        polling = true
        DispatchQueue.global(qos: .utility).async { [weak self, hid, bluetooth, charging] in
            let connected = visibleReadings(hid: hid.read(), bluetooth: bluetooth.read())
            let values = connected.isEmpty ? [] : connected.map(charging().applying)
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.polling = false
                if self.again {
                    self.again = false
                    self.refresh()
                } else if values != self.current {
                    self.current = values
                    self.changed(values)
                }
            }
        }
    }
}
