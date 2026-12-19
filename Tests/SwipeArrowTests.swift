import CoreGraphics

func testSwipeArrows() {
    var swipe = FourFingerSwipe()
    func move(_ x: Float, _ y: Float = 0, count: Int = 4) -> ArrowKey? {
        swipe.update(count: count, positions: Array(repeating: SIMD2(x, y), count: count))
    }

    for count in 1...3 {
        precondition(move(0.1, count: count) == nil && move(0.7, count: count) == nil)
    }
    precondition(move(0.5) == nil && move(0.48) == nil)
    precondition(move(0.36) == .left && move(0.2) == nil && move(0.7) == nil)
    precondition(move(0.7, count: 3) == nil && move(0.8) == nil)
    precondition(move(0, count: 0) == nil)
    precondition(move(0.1) == nil && move(0.22, 0.02) == .right)
    precondition(move(0.4) == nil && move(0, count: 0) == nil)
    for point: SIMD2<Float> in [[0, 0.2], [0.15, 0.15]] {
        precondition(move(0) == nil && move(point.x, point.y) == nil)
        precondition(move(0.5) == nil && move(0, count: 0) == nil)
    }
    precondition(move(0, count: 5) == nil && move(0.2) == nil && move(0.4) == nil)
    precondition(move(0, count: 0) == nil && move(0.2) == nil)
    precondition(swipe.update(count: 4, positions: [[0.1, 0], [0.3, 0], [0.4, 0], [0.5, 0]]) == nil)

    for (key, code) in [(ArrowKey.left, 123), (.right, 124)] {
        var events: [CGEvent] = []
        key.press { events.append($0) }
        precondition(events.map(\.type) == [.keyDown, .keyUp])
        precondition(events.allSatisfy {
            $0.getIntegerValueField(.keyboardEventKeycode) == code && $0.flags.isEmpty
        })
    }

    var filter = DesktopSwipeFilter()
    let event = CGEvent(source: nil)!
    event.type = DesktopSwipeFilter.dock
    event.setIntegerValueField(CGEventField(rawValue: 110)!, value: 23)
    func suppress(_ phase: Int64, fingers: Int, axis: Int64 = 1) -> Bool {
        event.setIntegerValueField(CGEventField(rawValue: 123)!, value: axis)
        event.setIntegerValueField(CGEventField(rawValue: 132)!, value: phase)
        return filter.suppress(DesktopSwipeFilter.dock, event, fourFingers: fingers == 4)
    }
    precondition(!suppress(1, fingers: 3) && !suppress(2, fingers: 3) && !suppress(4, fingers: 0))
    precondition(!suppress(1, fingers: 4, axis: 2) && !suppress(4, fingers: 0, axis: 2))
    for end: Int64 in [4, 8] {
        precondition(suppress(1, fingers: 4) && suppress(2, fingers: 4))
        precondition(filter.suppress(DesktopSwipeFilter.gesture, event, fourFingers: false))
        precondition(suppress(end, fingers: 0))
        precondition(!filter.suppress(DesktopSwipeFilter.gesture, event, fourFingers: false))
    }
    precondition(suppress(1, fingers: 4))
    event.timestamp += 1_000_000_000
    precondition(!filter.suppress(DesktopSwipeFilter.gesture, event, fourFingers: false))
    precondition(!suppress(1, fingers: 3))
    print("Passed four-finger arrow, single press, desktop swipe and vertical gesture checks.")
}
