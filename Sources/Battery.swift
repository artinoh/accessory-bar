import Foundation

enum Accessory: String, CaseIterable, Hashable {
    case mouse = "Magic Mouse"
    case keyboard = "Magic Keyboard"
    case trackpad = "Magic Trackpad"
    case airPods = "AirPods"
    case airPodsMax = "AirPods Max"

    static func identify(name: String, product: Int?, vendor: Int?, minor: String = "") -> Self? {
        let normalized = name.lowercased().filter { $0.isLetter || $0.isNumber }
        let subtype = minor.lowercased()
        let apple = vendor == 0x004c || vendor == 0x05ac
        if apple {
            switch product {
            case 0x202d, 0x200a, 0x201f: return .airPodsMax
            case 0x2027, 0x2002, 0x200f, 0x200e, 0x2013, 0x2014,
                 0x2024, 0x2019, 0x201b: return .airPods
            case 0x0322, 0x0267, 0x026c, 0x029c, 0x029a, 0x029f: return .keyboard
            case 0x0324, 0x0265, 0x030e: return .trackpad
            case 0x0323, 0x0269, 0x030d: return .mouse
            default: break
            }
        }
        if normalized.contains("airpodsmax") { return .airPodsMax }
        if normalized.contains("airpods") { return .airPods }
        if normalized.contains("magicmouse") || subtype.contains("magic mouse") { return .mouse }
        if normalized.contains("magictrackpad") || subtype.contains("magic trackpad") { return .trackpad }
        if normalized.contains("magickeyboard") { return .keyboard }
        if apple {
            if subtype.contains("keyboard") || normalized.contains("keyboard") { return .keyboard }
            if subtype.contains("trackpad") || normalized.contains("trackpad") { return .trackpad }
            if subtype.contains("mouse") || normalized.contains("mouse") { return .mouse }
        }
        return nil
    }
}

struct Reading: Equatable {
    let kind: Accessory
    let deviceName: String
    let level: Int
    let wired: Bool
    let left: Int?
    let right: Int?
    let caseLevel: Int?
    var isCharging = false
    var caseIsCharging = false
    var alternateLevel: Int?

    init?(_ kind: Accessory, main: Int?, wired: Bool = false, left: Int? = nil,
          right: Int? = nil, caseLevel: Int? = nil, deviceName: String? = nil) {
        func valid(_ n: Int?) -> Int? { n.flatMap { (0...100).contains($0) ? $0 : nil } }
        self.kind = kind
        self.deviceName = deviceName ?? kind.rawValue
        self.wired = wired
        self.left = kind == .airPods ? valid(left) : nil
        self.right = kind == .airPods ? valid(right) : nil
        self.caseLevel = kind == .airPods ? valid(caseLevel) : nil
        guard let value = [self.left, self.right].compactMap({ $0 }).min() ?? valid(main) else { return nil }
        self.level = value
    }
}

typealias Readings = [Accessory: Reading]

func visibleReadings(hid: Readings, bluetooth: Readings) -> [Reading] {
    Accessory.allCases.compactMap { hid[$0] ?? bluetooth[$0] }
}
