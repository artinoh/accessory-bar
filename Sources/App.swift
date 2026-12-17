import SwiftUI
import ServiceManagement

@main
@MainActor
final class AccessoryBar: NSObject, NSApplicationDelegate {
    private var status: NSStatusItem?
    private var readings: [Reading] = []
    private lazy var monitor = BatteryMonitor { [weak self] values in self?.show(values) }

    private lazy var middleClick = MiddleClickService { [weak self] in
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
        if CommandLine.arguments.contains("--enable-middle-click") {
            middleClick.setEnabled(true)
        } else {
            middleClick.start()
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
        let gesture = menu.addItem(withTitle: "Three-Finger Middle Click", action: #selector(toggleMiddleClick),
                                   keyEquivalent: "")
        gesture.target = self
        gesture.state = middleClick.active ? .on : (middleClick.enabled ? .mixed : .off)
        if middleClick.enabled && !middleClick.active {
            if AXIsProcessTrusted() {
                let title = middleClick.awaitingTrackpad ? "Waiting for a trackpad" : "Waiting for mouse access"
                menu.addItem(withTitle: title, action: nil, keyEquivalent: "")
            } else {
                menu.addItem(withTitle: "Allow Accessibility…", action: #selector(showAccess), keyEquivalent: "")
                    .target = self
            }
        }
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

    @objc private func toggleMiddleClick() {
        middleClick.setEnabled(!middleClick.enabled)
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
