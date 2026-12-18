import CoreGraphics

struct MiddleClick {
    private var press: CGEventType?

    mutating func remap(_ event: CGEvent, threeFingers: Bool) {
        let type: CGEventType
        switch event.type {
        case .leftMouseDown, .rightMouseDown:
            if press == event.type { press = nil }
            guard threeFingers, press == nil else { return }
            press = event.type
            type = .otherMouseDown
        case .leftMouseDragged where press == .leftMouseDown,
             .rightMouseDragged where press == .rightMouseDown:
            type = .otherMouseDragged
        case .leftMouseUp where press == .leftMouseDown,
             .rightMouseUp where press == .rightMouseDown:
            press = nil
            type = .otherMouseUp
        default:
            return
        }
        event.type = type
        event.setIntegerValueField(.mouseEventButtonNumber, value: Int64(CGMouseButton.center.rawValue))
        event.setIntegerValueField(.mouseEventClickState, value: 1)
    }
}
