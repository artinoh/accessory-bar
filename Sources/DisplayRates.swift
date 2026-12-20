import AppKit
import IOKit.graphics

struct DisplayRates {
    let id: CGDirectDisplayID
    let name: String
    let bounds: CGRect
    let current: Double?
    let available: Set<Double>

    static func shared(by displays: [Self]) -> Set<Double> {
        displays.dropFirst().reduce(displays.first?.available ?? []) { $0.intersection($1.available) }
    }
}

enum DisplayModes {
    static func rate(_ value: Double) -> Double? {
        guard value.isFinite, value > 0 else { return nil }
        return (value * 100).rounded() / 100
    }

    static func options(for id: CGDirectDisplayID) -> (current: CGDisplayMode, choices: [Double: CGDisplayMode])? {
        guard CGDisplayIsActive(id) != 0, CGDisplayIsBuiltin(id) == 0, CGDisplayIsInMirrorSet(id) == 0,
              let current = CGDisplayCopyDisplayMode(id) else { return nil }
        let options = [kCGDisplayShowDuplicateLowResolutionModes as String: true] as CFDictionary
        let modes = CGDisplayCopyAllDisplayModes(id, options) as? [CGDisplayMode] ?? []
        var choices: [Double: CGDisplayMode] = [:]
        for mode in modes {
            guard mode.width == current.width, mode.height == current.height,
                  mode.pixelWidth == current.pixelWidth, mode.pixelHeight == current.pixelHeight,
                  mode.ioFlags & UInt32(kDisplayModeInterlacedFlag | kDisplayModeStretchedFlag) == 0,
                  mode.isUsableForDesktopGUI(), let hz = rate(mode.refreshRate) else { continue }
            if choices[hz] == nil { choices[hz] = mode }
        }
        if let hz = rate(current.refreshRate) { choices[hz] = current }
        return (current, choices)
    }

    @MainActor static func connected() -> [DisplayRates] {
        NSScreen.screens.compactMap { screen in
            let key = NSDeviceDescriptionKey("NSScreenNumber")
            guard let id = screen.deviceDescription[key] as? CGDirectDisplayID,
                  let modes = options(for: id) else { return nil }
            return DisplayRates(id: id, name: screen.localizedName, bounds: CGDisplayBounds(id),
                                current: rate(modes.current.refreshRate), available: Set(modes.choices.keys))
        }
    }

    static func apply(_ hz: Double, to displays: [DisplayRates]) -> Bool {
        guard !displays.isEmpty else { return false }
        var changes: [(CGDirectDisplayID, CGDisplayMode)] = []
        for display in displays {
            guard CGDisplayBounds(display.id) == display.bounds, let modes = options(for: display.id),
                  let mode = modes.choices[hz] else { return false }
            if rate(modes.current.refreshRate) != hz { changes.append((display.id, mode)) }
        }
        guard !changes.isEmpty else { return true }
        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success, let config else { return false }
        for (id, mode) in changes {
            guard CGConfigureDisplayWithDisplayMode(config, id, mode, nil) == .success else {
                CGCancelDisplayConfiguration(config)
                return false
            }
        }
        return CGCompleteDisplayConfiguration(config, .permanently) == .success
    }
}
