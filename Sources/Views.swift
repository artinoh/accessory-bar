import SwiftUI

private extension Accessory {
    var symbol: String {
        switch self {
        case .mouse: return "magicmouse"
        case .keyboard: return "keyboard"
        case .trackpad: return "rectangle"
        case .airPods: return "airpodspro"
        case .airPodsMax: return "airpodsmax"
        }
    }
}

extension Reading {
    var detail: String {
        if let alternateLevel { return "USB · macOS also reports \(alternateLevel)%" }
        let values = [left.map { "Left \($0)%" }, right.map { "Right \($0)%" },
                      caseLevel.map { "Case \($0)%" }].compactMap { $0 }
        return values.isEmpty ? (wired ? "USB" : "Bluetooth") : values.joined(separator: "   ")
    }

    var summary: String {
        let state = isCharging ? ", charging" : ""
        let caseState = caseIsCharging ? ", case charging" : ""
        return "\(kind.rawValue) \(level)%\(state), \(detail)\(caseState)"
    }
}

private struct ChargingBolt: View {
    var body: some View {
        Image(systemName: "bolt.fill")
            .font(.system(size: 10, weight: .medium))
            .accessibilityLabel("Charging")
    }
}

private struct Percentage: View {
    let reading: Reading

    var body: some View {
        HStack(spacing: 1) {
            Text("\(reading.level)%").monospacedDigit()
            if reading.isCharging { ChargingBolt() }
        }
    }
}

struct BarLabel: View {
    let readings: [Reading]

    var body: some View {
        HStack(spacing: readings.count > 3 ? 7 : 11) {
            ForEach(readings, id: \.kind) { item in
                HStack(spacing: 3) {
                    Image(systemName: item.kind.symbol)
                        .font(.system(size: 13, weight: .medium))
                    Percentage(reading: item)
                        .font(.system(size: 12, weight: .medium))
                }
            }
        }
        .foregroundStyle(.black)
        .fixedSize()
        .frame(height: 20)
    }

    @MainActor func image() -> NSImage? {
        let renderer = ImageRenderer(content: self)
        renderer.scale = 2
        let image = renderer.nsImage
        image?.isTemplate = true
        return image
    }
}

struct BatteryList: View {
    let readings: [Reading]

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            ForEach(readings, id: \.kind) { item in
                HStack(spacing: 10) {
                    Image(systemName: item.kind.symbol)
                        .font(.system(size: 18))
                        .frame(width: 26)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.kind.rawValue).fontWeight(.medium)
                        HStack(spacing: 1) {
                            Text(item.detail)
                            if item.caseIsCharging { ChargingBolt() }
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 12)
                    Percentage(reading: item)
                        .foregroundStyle(item.level <= 15 ? Color.red : Color.primary)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(minWidth: 254)
        .fixedSize()
    }
}
