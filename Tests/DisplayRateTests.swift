import AppKit

@MainActor
func testDisplayRates() {
    precondition(DisplayModes.rate(59.93999) == 59.94 && DisplayModes.rate(60) == 60)
    precondition(DisplayModes.rate(0) == nil && DisplayModes.rate(.nan) == nil)
    precondition(DisplayModes.rate(.infinity) == nil && DisplayModes.rate(-1) == nil)

    let left = DisplayRates(id: 5, name: "Panel", bounds: CGRect(x: -100, y: 0, width: 100, height: 80),
                            current: 60, available: [60, 120, 144])
    let right = DisplayRates(id: 3, name: "Panel", bounds: CGRect(x: 0, y: 0, width: 100, height: 80),
                             current: 120, available: [50, 60, 120])
    let top = DisplayRates(id: 1, name: "Panel", bounds: CGRect(x: 0, y: -80, width: 100, height: 80),
                           current: 120, available: [120])
    precondition(DisplayRates.shared(by: []) == [])
    precondition(DisplayRates.shared(by: [left, right]) == [60, 120])
    precondition(DisplayRates.shared(by: [left, right, top]) == [120])

    let control = RefreshRateMenu { _, _ in fatalError("Opening the menu must not change a display") }
    let item = NSMenuItem()
    control.update(item, displays: [])
    precondition(item.isHidden && item.submenu == nil)
    control.update(item, displays: [right, left])
    let choices = item.submenu!
    precondition(!item.isHidden && item.title.contains("Mixed"))
    precondition(choices.items.filter { $0.title.hasSuffix(" Hz") && $0.submenu == nil }.map(\.title) ==
                 ["120 Hz", "60 Hz"])
    precondition(choices.items.allSatisfy { $0.state != .on })
    let rows = choices.items.filter { $0.submenu != nil }
    precondition(rows.map(\.title) == ["Left · 60 Hz", "Right · 120 Hz"])
    precondition(rows[0].submenu?.item(withTitle: "60 Hz")?.state == .on)
    precondition(rows[0].submenu?.item(withTitle: "144 Hz") != nil)
    precondition(rows[1].submenu?.item(withTitle: "144 Hz") == nil)
    control.update(item, displays: [right, top])
    precondition(item.title.contains("120 Hz"))
    precondition(item.submenu?.item(withTitle: "Top · 120 Hz") != nil)
    precondition(item.submenu?.item(withTitle: "Bottom · 120 Hz") != nil)
    control.update(item, displays: [left])
    precondition(item.submenu?.item(withTitle: "60 Hz")?.state == .on)
    precondition(item.submenu?.items.allSatisfy { $0.submenu == nil } == true)
    control.update(item, displays: [])
    precondition(item.isHidden && item.submenu == nil)
    print("Passed refresh rate filtering, mixed displays, positions, checkmarks and disconnect checks.")
}
