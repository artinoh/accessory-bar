import AppKit

@MainActor
final class RefreshRateMenu: NSObject {
    private struct Selection {
        let rate: Double
        let displays: [DisplayRates]
    }

    private let apply: (Double, [DisplayRates]) -> Bool

    init(apply: @escaping (Double, [DisplayRates]) -> Bool = DisplayModes.apply) {
        self.apply = apply
    }

    func update(_ item: NSMenuItem, displays: [DisplayRates]) {
        item.isHidden = displays.isEmpty
        item.submenu = nil
        guard let first = displays.first else { return }
        let current = displays.allSatisfy { $0.current == first.current } ? label(first.current) : "Mixed"
        item.title = "Refresh Rate · \(current)"
        let menu = NSMenu()
        item.submenu = menu
        let shared = DisplayRates.shared(by: displays)
        if !shared.isEmpty {
            let group = displays.count == 2 ? "Both Displays" : "All Displays"
            menu.addItem(.sectionHeader(title: displays.count == 1 ? first.name : group))
            addRates(shared, for: displays, to: menu)
        }
        if displays.count > 1 {
            if !shared.isEmpty { menu.addItem(.separator()) }
            for (name, display) in positioned(displays) {
                let title = "\(name) · \(label(display.current))"
                let row = menu.addItem(withTitle: title, action: nil, keyEquivalent: "")
                if #available(macOS 14.4, *), name != display.name { row.subtitle = display.name }
                let choices = NSMenu()
                addRates(display.available, for: [display], to: choices)
                if !choices.items.isEmpty { row.submenu = choices }
            }
        }
        if !menu.items.isEmpty { menu.addItem(.separator()) }
        menu.addItem(withTitle: "Display Settings…", action: #selector(openSettings), keyEquivalent: "").target = self
    }

    private func positioned(_ displays: [DisplayRates]) -> [(String, DisplayRates)] {
        guard displays.count == 2 else { return displays.map { ($0.name, $0) } }
        let a = displays[0].bounds, b = displays[1].bounds
        let horizontal = abs(a.midX - b.midX) >= abs(a.midY - b.midY)
        let ordered = displays.sorted {
            horizontal ? $0.bounds.midX < $1.bounds.midX : $0.bounds.midY < $1.bounds.midY
        }
        return [(horizontal ? "Left" : "Top", ordered[0]), (horizontal ? "Right" : "Bottom", ordered[1])]
    }

    private func label(_ rate: Double?) -> String {
        guard let rate else { return "System" }
        return rate.formatted(.number.precision(.fractionLength(0...2))) + " Hz"
    }

    private func addRates(_ rates: Set<Double>, for displays: [DisplayRates], to menu: NSMenu) {
        for rate in rates.sorted(by: >) {
            let item = menu.addItem(withTitle: label(rate), action: #selector(selectRate), keyEquivalent: "")
            item.target = self
            item.representedObject = Selection(rate: rate, displays: displays)
            item.state = displays.allSatisfy { $0.current == rate } ? .on : .off
        }
    }

    @objc private func selectRate(_ sender: NSMenuItem) {
        guard let selection = sender.representedObject as? Selection else { return }
        if !apply(selection.rate, selection.displays) {
            let alert = NSAlert()
            alert.messageText = "Couldn’t set \(label(selection.rate))"
            alert.informativeText = "Reopen the menu to check the available rates, or try changing the rate in Display Settings."
            alert.runModal()
        }
    }

    @objc private func openSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Displays-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }
}
