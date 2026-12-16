# Accessory Bar

A local Swift menu bar app for Magic Mouse, Magic Keyboard, Magic Trackpad, AirPods, and AirPods Max. macOS 14 or later and Xcode are required to build it.

```sh
make test
make build
open ".build/Accessory Bar.app"
```

A small bolt next to a percentage means macOS reports that accessory is charging. The AirPods case has a separate indicator in the menu. Click the percentages for details. AirPods show the lower reported earbud level. Click to see the left, right, and case readings that macOS supplies. The case reading may be the last value the earbuds reported. The bar shows one reading per accessory type. A live hardware reading takes priority over a duplicate Bluetooth report. If macOS lists two percentages for the same wired accessory, the menu shows the second reading alongside the USB source.

The app refreshes after audio device changes, on wake, and every 12 seconds. Use **Refresh Now** to update immediately. When no supported device reports a charge, the menu bar item disappears. Open the app again from Spotlight to reach its menu.

To run automatically, put the app in Applications and choose **Open at Login** from its menu. Quit any running copy before replacing the app.

## Code

- `Battery.swift` identifies accessories, validates percentages and merges readings.
- `Devices.swift` supplies two implementations of `BatterySource`. One reads IOKit. The other parses only connected devices from the local Bluetooth report. Charging status comes from `pmset -g accps` and must match the connected accessory’s name and percentage.
- `Monitor.swift` coordinates reads off the main thread and delivers changes to the UI.
- `Views.swift` draws the menu bar label and device list.
- `App.swift` manages the status item and menu actions.

The app does not record keystrokes, capture audio, store Bluetooth reports, or use a network service.
