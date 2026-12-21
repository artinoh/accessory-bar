import SwiftUI
import ServiceManagement

@main
@MainActor
final class AccessoryBar: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var status: NSStatusItem?
    private var readings: [Reading] = []
    private lazy var monitor = BatteryMonitor { [weak self] values in self?.show(values) }
    private lazy var switching = MonitorSwitch { [weak self] in
        guard let self else { return }
        self.show(self.readings)
        self.monitor.refresh()
    }

    private lazy var pointer = PointerService { [weak self] in
        guard let self, let status = self.status else { return }
        status.menu = self.makeMenu()
    }

    static func main() {
        let app = NSApplication.shared
        let delegate = AccessoryBar()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        monitor.start()
        switching.start()
        if CommandLine.arguments.contains("--enable-monitor-switch") { switching.enroll() }
        if CommandLine.arguments.contains("--enable-middle-click") {
            pointer.setMiddleClick(true)
        } else if CommandLine.arguments.contains("--enable-swipe-arrows") {
            pointer.setSwipeArrows(true)
        } else {
            pointer.start()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if let button = status?.button {
            button.performClick(nil)
        } else {
            makeMenu().popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
        }
        return false
    }

    private func show(_ values: [Reading]) {
        readings = values
        guard !values.isEmpty || switching.needsAttention else {
            if let status { NSStatusBar.system.removeStatusItem(status) }
            status = nil
            return
        }

        if status == nil {
            status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        }
        status?.menu = makeMenu()
        let description = values.isEmpty ? switching.message : values.map(\.summary).joined(separator: "\n")
        let button = status?.button
        button?.image = values.isEmpty ? NSImage(systemSymbolName: "keyboard", accessibilityDescription: description)
                                       : BarLabel(readings: values).image()
        button?.toolTip = description
        button?.setAccessibilityLabel(description)
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu(title: "Accessory Bar")
        menu.delegate = self
        if readings.isEmpty {
            menu.addItem(withTitle: "No connected accessories", action: nil, keyEquivalent: "")
        } else {
            let list = NSHostingView(rootView: BatteryList(readings: readings))
            list.setFrameSize(list.fittingSize)
            let item = NSMenuItem()
            item.view = list
            menu.addItem(item)
        }
        menu.addItem(.separator())
        let handoff = menu.addItem(withTitle: "Switch with Monitor", action: #selector(toggleSwitch), keyEquivalent: "")
        handoff.target = self
        handoff.state = switching.enabled ? .on : .off
        if #available(macOS 14.4, *) { handoff.subtitle = switching.message }
        else if let message = switching.message { menu.addItem(withTitle: message, action: nil, keyEquivalent: "") }
        if switching.enabled && switching.needsAttention {
            menu.addItem(withTitle: "Retry Keyboard and Trackpad", action: #selector(retrySwitch),
                         keyEquivalent: "").target = self
        }
        menu.addItem(.separator())
        let speed = NSMenuItem()
        let width = max(254, menu.items.first?.view?.frame.width ?? 0)
        speed.view = ScrollSpeedView(speed: pointer.speed, width: width, changed: pointer.setSpeed)
        menu.addItem(speed)
        let natural = menu.addItem(withTitle: "Natural Scrolling", action: #selector(toggleNaturalScrolling),
                                   keyEquivalent: "")
        natural.target = self
        natural.state = NaturalScrolling.enabled ? .on : .off
        if pointer.needsAccess {
            menu.addItem(withTitle: "Allow Accessibility…", action: #selector(showAccess), keyEquivalent: "")
                .target = self
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Refresh Now", action: #selector(refresh), keyEquivalent: "r").target = self
        func gesture(_ name: String, _ action: Selector, enabled: Bool) {
            let item = menu.addItem(withTitle: name, action: action, keyEquivalent: "")
            item.target = self
            item.state = enabled ? (pointer.gesturesActive ? .on : .mixed) : .off
        }
        gesture("Three-Finger Middle Click", #selector(toggleMiddleClick), enabled: pointer.middleClickEnabled)
        gesture("Four-Finger Swipe for Arrows", #selector(toggleSwipeArrows), enabled: pointer.swipeArrowsEnabled)
        if pointer.gesturesEnabled && !pointer.gesturesActive && !pointer.needsAccess {
            menu.addItem(withTitle: "Waiting for a trackpad", action: nil, keyEquivalent: "")
        }
        let login = menu.addItem(withTitle: "Open at Login", action: #selector(toggleLogin), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Accessory Bar", action: #selector(NSApplication.terminate(_:)),
                     keyEquivalent: "q").target = NSApp
        return menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        let natural = menu.items.first { $0.action == #selector(toggleNaturalScrolling) }
        natural?.state = NaturalScrolling.enabled ? .on : .off
    }

    @objc private func toggleNaturalScrolling() {
        if !NaturalScrolling.setEnabled(!NaturalScrolling.enabled) {
            let alert = NSAlert()
            alert.messageText = "Couldn’t change Natural Scrolling"
            alert.informativeText = "macOS didn’t save your scrolling preference."
            alert.runModal()
        }
    }

    @objc private func refresh() {
        monitor.refresh()
    }

    @objc private func toggleSwitch() {
        if switching.enabled {
            switching.disable()
            return
        }
        guard !switching.learning else { return }
        let alert = NSAlert()
        alert.messageText = "Switch your keyboard and trackpad with this monitor?"
        alert.informativeText = """
        For setup, connect both devices to the monitor’s USB ports and turn on Bluetooth. Repeat this once on each Mac, then unplug the two accessory cables.

        Moving the monitor cable removes these two Bluetooth pairings on the old Mac so the new Mac can pair. Touch ID stays separate. Device addresses and the hub model stay on this Mac.
        """
        alert.addButton(withTitle: "Enable Switching")
        alert.addButton(withTitle: "Cancel")
        if alert.runModal() == .alertFirstButtonReturn { switching.enroll() }
    }

    @objc private func retrySwitch() {
        switching.check(retry: true)
    }

    @objc private func toggleMiddleClick() {
        pointer.setMiddleClick(!pointer.middleClickEnabled)
    }

    @objc private func toggleSwipeArrows() {
        pointer.setSwipeArrows(!pointer.swipeArrowsEnabled)
    }

    @objc private func showAccess() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func toggleLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled { try service.unregister() }
            else if service.status != .requiresApproval { try service.register() }
            if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
            status?.menu = makeMenu()
        } catch {
            NSAlert(error: error).runModal()
        }
    }
}
