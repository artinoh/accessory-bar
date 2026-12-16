import SwiftUI
import ServiceManagement

@main
@MainActor
final class AccessoryBar: NSObject, NSApplicationDelegate {
    private var status: NSStatusItem?
    private var readings: [Reading] = []
    private lazy var monitor = BatteryMonitor { [weak self] values in self?.show(values) }

    static func main() {
        let app = NSApplication.shared
        let delegate = AccessoryBar()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        monitor.start()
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
        guard !values.isEmpty else {
            if let status { NSStatusBar.system.removeStatusItem(status) }
            status = nil
            return
        }

        if status == nil {
            status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        }
        status?.menu = makeMenu()
        let description = values.map(\.summary).joined(separator: "\n")
        let button = status?.button
        button?.image = BarLabel(readings: values).image()
        button?.toolTip = description
        button?.setAccessibilityLabel(description)
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu(title: "Accessory Bar")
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
        menu.addItem(withTitle: "Refresh Now", action: #selector(refresh), keyEquivalent: "r").target = self
        let login = menu.addItem(withTitle: "Open at Login", action: #selector(toggleLogin), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Accessory Bar", action: #selector(NSApplication.terminate(_:)),
                     keyEquivalent: "q").target = NSApp
        return menu
    }

    @objc private func refresh() {
        monitor.refresh()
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
