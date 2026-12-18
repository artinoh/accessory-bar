import CoreGraphics
import Foundation

struct ScrollSpeed {
    static let range = 0.5...3.0
    let multiplier: Double
    private var remainder: [CGEventField: Double] = [:]

    init(_ value: Double = 1) {
        let bounded = min(Self.range.upperBound, max(Self.range.lowerBound, value))
        multiplier = value.isFinite ? (bounded * 10).rounded() / 10 : 1
    }

    mutating func apply(to event: CGEvent) {
        guard multiplier != 1, event.type == .scrollWheel,
              event.flags.isDisjoint(with: [.maskCommand, .maskControl]) else { return }
        if event.getIntegerValueField(.scrollWheelEventScrollPhase) & 1 != 0 {
            remainder.removeAll(keepingCapacity: true)
        }
        scale(event, .scrollWheelEventDeltaAxis1, .scrollWheelEventFixedPtDeltaAxis1,
              .scrollWheelEventPointDeltaAxis1)
        scale(event, .scrollWheelEventDeltaAxis2, .scrollWheelEventFixedPtDeltaAxis2,
              .scrollWheelEventPointDeltaAxis2)
    }

    private mutating func scale(_ event: CGEvent, _ line: CGEventField,
                                _ fixed: CGEventField, _ point: CGEventField) {
        let lines = scaled(event, line)
        let fraction = event.getDoubleValueField(fixed) * multiplier
        let pixels = scaled(event, point)
        event.setIntegerValueField(line, value: lines)
        event.setDoubleValueField(fixed, value: fraction)
        event.setIntegerValueField(point, value: pixels)
    }

    private mutating func scaled(_ event: CGEvent, _ field: CGEventField) -> Int64 {
        let delta = event.getIntegerValueField(field)
        guard delta != 0 else { return 0 }
        let value = Double(delta) * multiplier + remainder[field, default: 0]
        let rounded = value.rounded()
        remainder[field] = value - rounded
        return Int64(rounded)
    }
}
