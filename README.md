# Accessory Bar

A local Swift menu bar app for Magic Mouse, Magic Keyboard, Magic Trackpad, AirPods, and AirPods Max. macOS 14 or later and Xcode are required to build it.

```sh
make test
make build
open ".build/Accessory Bar.app"
```

A small bolt next to a percentage means macOS reports that accessory is charging. The AirPods case has a separate indicator in the menu. Click the percentages for details. AirPods show the lower reported earbud level. Click to see the left, right, and case readings that macOS supplies. The case reading may be the last value the earbuds reported. The bar shows one reading per accessory type. A live hardware reading takes priority over a duplicate Bluetooth report.

The app refreshes after audio device changes, on wake, and every 12 seconds. Use **Refresh Now** to update immediately. When no supported device reports a charge, the menu bar item disappears. Open the app again from Spotlight to reach its menu.

To run automatically, put the app in Applications and choose **Open at Login** from its menu. Quit any running copy before replacing the app.

## Three-finger middle-click

Choose **Three-Finger Middle Click** in the menu, then grant Accessory Bar permission in **System Settings → Privacy & Security → Accessibility**. The switch shows a dash until the feature is ready. The battery display works without this permission.

Point at a link and press the trackpad once with three fingers. The app changes that button press and release into a standard middle-click. Browsers decide whether a new tab opens in the foreground. Other apps receive their usual middle-click action. Turn off the menu option to stop the remapping. If macOS three-finger drag is enabled, its simulated clicks can conflict with this gesture.

The app uses the private macOS MultitouchSupport framework to count simultaneous contacts. It ignores their coordinates and keeps no input history. The system event filter handles only left and right mouse button presses, drags and releases. A macOS update could change the framework. A locally rebuilt app may need fresh Accessibility approval.

## Code

- `Battery.swift` identifies accessories, validates percentages and merges readings.
- `Devices.swift` supplies two implementations of `BatterySource`. One reads IOKit. The other parses only connected devices from the local Bluetooth report. Charging status comes from `pmset -g accps` and must match the connected accessory’s name and percentage.
- `Monitor.swift` coordinates reads off the main thread and delivers changes to the UI.
- `Views.swift` draws the menu bar label and device list.
- `TrackpadContacts.swift` counts contacts on each built-in or external trackpad.
- `MiddleClick.swift` handles permissions and maps button events.
- `App.swift` manages the status item and menu actions.

The app does not record keystrokes, capture audio, store Bluetooth reports, or use a network service.
