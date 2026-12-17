import CoreGraphics

func testMiddleClick() {
    var mapper = MiddleClick()
    let location = CGPoint(x: 120, y: 75)

    func send(_ type: CGEventType, _ button: CGMouseButton, three: Bool, expect: CGEventType) {
        let event = CGEvent(mouseEventSource: nil, mouseType: type,
                            mouseCursorPosition: location, mouseButton: button)!
        event.flags = [.maskShift]
        event.setIntegerValueField(.mouseEventClickState, value: 3)
        mapper.remap(event, threeFingers: three)
        let expectedButton = type == expect ? button : .center
        precondition(event.type == expect && event.location == location && event.flags == [.maskShift])
        precondition(event.getIntegerValueField(.mouseEventButtonNumber) == expectedButton.rawValue)
        precondition(event.getIntegerValueField(.mouseEventClickState) == (type == expect ? 3 : 1))
    }

    send(.leftMouseDown, .left, three: false, expect: .leftMouseDown)
    send(.leftMouseDragged, .left, three: true, expect: .leftMouseDragged)
    send(.leftMouseUp, .left, three: true, expect: .leftMouseUp)
    send(.rightMouseDown, .right, three: false, expect: .rightMouseDown)
    send(.rightMouseUp, .right, three: false, expect: .rightMouseUp)
    send(.leftMouseDown, .left, three: true, expect: .otherMouseDown)
    send(.rightMouseUp, .right, three: true, expect: .rightMouseUp)
    send(.leftMouseDragged, .left, three: false, expect: .otherMouseDragged)
    send(.leftMouseUp, .left, three: false, expect: .otherMouseUp)
    send(.leftMouseUp, .left, three: false, expect: .leftMouseUp)
    send(.rightMouseDown, .right, three: true, expect: .otherMouseDown)
    send(.rightMouseUp, .right, three: false, expect: .otherMouseUp)
    send(.otherMouseDown, .center, three: true, expect: .otherMouseDown)
    send(.otherMouseUp, .center, three: true, expect: .otherMouseUp)
    print("Passed middle-click routing, drag, release and ordinary click checks.")
}
