import CoreGraphics

enum ArrowKey: CGKeyCode {
    case left = 123
    case right = 124

    func press(post: (CGEvent) -> Void = { $0.post(tap: .cghidEventTap) }) {
        guard let down = CGEvent(keyboardEventSource: nil, virtualKey: rawValue, keyDown: true),
              let up = CGEvent(keyboardEventSource: nil, virtualKey: rawValue, keyDown: false) else { return }
        down.flags = []
        up.flags = []
        post(down)
        post(up)
    }
}

struct FourFingerSwipe {
    private var origin: [SIMD2<Float>] = []
    private var blocked = false

    private mutating func cancel() {
        blocked = true
        origin.removeAll()
    }

    mutating func update(count: Int, positions: @autoclosure () -> [SIMD2<Float>]) -> ArrowKey? {
        if count == 0 { self = Self(); return nil }
        guard !blocked else { return nil }
        guard count == 4 else {
            if count > 4 || !origin.isEmpty { cancel() }
            return nil
        }
        let points = positions()
        guard points.count == 4 else { return nil }
        if origin.isEmpty { origin = points; return nil }

        let movement = zip(points, origin).map(-)
        let delta = movement.reduce(.zero, +) / 4
        guard max(abs(delta.x), abs(delta.y)) >= 0.075 else { return nil }
        cancel()
        guard abs(delta.x) > 1.25 * abs(delta.y),
              movement.allSatisfy({ $0.x * delta.x > 0 }) else { return nil }
        return delta.x < 0 ? .left : .right
    }
}

struct DesktopSwipeFilter {
    static let gesture = CGEventType(rawValue: 29)!
    static let dock = CGEventType(rawValue: 30)!
    private static let gestureKind = CGEventField(rawValue: 110)!
    private static let axis = CGEventField(rawValue: 123)!
    private static let phase = CGEventField(rawValue: 132)!
    private var lastIntercepted: CGEventTimestamp?

    mutating func suppress(_ type: CGEventType, _ event: CGEvent, fourFingers: Bool) -> Bool {
        if let previous = lastIntercepted, event.timestamp > previous + 500_000_000 {
            lastIntercepted = nil
        }
        if type == Self.gesture { return lastIntercepted != nil }
        guard type == Self.dock, event.getIntegerValueField(Self.gestureKind) == 23 else { return false }
        let phase = event.getIntegerValueField(Self.phase)
        if phase == 1 {
            lastIntercepted = nil
            guard fourFingers, event.getIntegerValueField(Self.axis) == 1 else { return false }
        } else if lastIntercepted == nil {
            return false
        }
        lastIntercepted = phase == 4 || phase == 8 ? nil : event.timestamp
        return true
    }
}
