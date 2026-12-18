import AppKit

final class ScrollSpeedView: NSView {
    private let slider = NSSlider()
    private let value = NSTextField(labelWithString: "")
    private let reset = NSButton()
    private let changed: (Double) -> Void

    init(speed: Double, width: CGFloat, changed: @escaping (Double) -> Void) {
        self.changed = changed
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: 64))
        autoresizingMask = .width

        let title = NSTextField(labelWithString: "Scroll Speed")
        title.font = .systemFont(ofSize: 13, weight: .medium)
        title.frame = NSRect(x: 16, y: 36, width: 128, height: 18)
        value.frame = NSRect(x: width - 98, y: 36, width: 56, height: 18)
        value.autoresizingMask = .minXMargin
        value.alignment = .right
        value.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        value.textColor = .secondaryLabelColor

        reset.frame = NSRect(x: width - 37, y: 35, width: 22, height: 22)
        reset.autoresizingMask = .minXMargin
        reset.isBordered = false
        reset.title = ""
        reset.image = NSImage(systemSymbolName: "arrow.counterclockwise", accessibilityDescription: "Reset speed")
        reset.toolTip = "Reset scroll speed to 1×"
        reset.target = self
        reset.action = #selector(restoreDefault)

        slider.frame = NSRect(x: 14, y: 7, width: width - 28, height: 24)
        slider.autoresizingMask = .width
        slider.minValue = ScrollSpeed.range.lowerBound
        slider.maxValue = ScrollSpeed.range.upperBound
        slider.altIncrementValue = 0.1
        slider.isContinuous = true
        slider.target = self
        slider.action = #selector(adjust)
        slider.setAccessibilityLabel("Scroll speed")
        for item in [title, value, reset, slider] { addSubview(item) }
        displaySpeed(speed)
    }

    required init?(coder: NSCoder) { nil }

    private func displaySpeed(_ speed: Double) {
        slider.doubleValue = speed
        value.stringValue = String(format: "%.1f×", speed)
        slider.setAccessibilityValueDescription(value.stringValue)
        reset.isEnabled = speed != 1
    }

    @objc private func adjust() {
        let speed = ScrollSpeed(slider.doubleValue).multiplier
        displaySpeed(speed)
        changed(speed)
    }

    @objc private func restoreDefault() {
        displaySpeed(1)
        changed(1)
    }
}
