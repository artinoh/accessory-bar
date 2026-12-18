import AppKit

func testScrollSpeed() {
    func wheel(_ y: Int32, _ x: Int32 = 0, unit: CGScrollEventUnit = .pixel) -> CGEvent {
        let event = CGEvent(scrollWheelEvent2Source: nil, units: unit, wheelCount: 2,
                            wheel1: y, wheel2: x, wheel3: 0)!
        event.flags = []
        return event
    }

    precondition(ScrollSpeed().multiplier == 1)
    precondition(ScrollSpeed(0).multiplier == 0.5 && ScrollSpeed(20).multiplier == 3)
    precondition(ScrollSpeed(.nan).multiplier == 1 && ScrollSpeed(1.48).multiplier == 1.5)

    var normal = ScrollSpeed()
    let original = wheel(13, -4)
    normal.apply(to: original)
    precondition(NSEvent(cgEvent: original)?.scrollingDeltaY == 13)
    precondition(NSEvent(cgEvent: original)?.scrollingDeltaX == -4)

    var fast = ScrollSpeed(2)
    let both = wheel(-13, 4)
    both.setIntegerValueField(.scrollWheelEventMomentumPhase, value: 2)
    fast.apply(to: both)
    let result = NSEvent(cgEvent: both)!
    precondition(result.scrollingDeltaY == -26 && result.scrollingDeltaX == 8)
    precondition(result.hasPreciseScrollingDeltas && abs(result.deltaY + 2.6) < 0.001)
    precondition(both.getIntegerValueField(.scrollWheelEventMomentumPhase) == 2)

    var slow = ScrollSpeed(0.5)
    let line = wheel(3, -1, unit: .line)
    slow.apply(to: line)
    precondition(NSEvent(cgEvent: line)?.scrollingDeltaY == 1.5)
    precondition(NSEvent(cgEvent: line)?.scrollingDeltaX == -0.5)

    var total: CGFloat = 0
    for _ in 0..<10 {
        let tiny = wheel(-1)
        slow.apply(to: tiny)
        total += NSEvent(cgEvent: tiny)!.scrollingDeltaY
    }
    precondition(total == -5)
    for modifier in [CGEventFlags.maskCommand, .maskControl] {
        let zoom = wheel(10)
        zoom.flags = modifier
        fast.apply(to: zoom)
        precondition(NSEvent(cgEvent: zoom)?.scrollingDeltaY == 10)
    }

    let click = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown,
                        mouseCursorPosition: .zero, mouseButton: .left)!
    fast.apply(to: click)
    precondition(click.type == .leftMouseDown)
    print("Passed scroll speed, momentum, fractional movement and zoom checks.")
}
