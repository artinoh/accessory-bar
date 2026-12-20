# Accessory Bar

A local Swift menu bar app for Magic Mouse, Magic Keyboard, Magic Trackpad, AirPods, and AirPods Max. macOS 14 or later and Xcode are required to build it.

## Install and update

For the first install on a Mac, run these commands from the project directory.

```sh
make setup-signing
make test
make install
```

For updates, run `make test && make install`. The installer checks that the new build satisfies the installed app’s signing requirement before quitting and replacing it in Applications. If that check fails, the current app stays in place. Use `make build` to build without installing.

`make setup-signing` creates a local code-signing identity named **Accessory Bar Local Signing** in your default keychain. It reuses an existing certificate by that name. The private key is non-exportable. Keep the identity and the bundle ID so macOS can recognize updates. If you use your own signing identity, skip setup and pass the same `SIGNING_IDENTITY` to each build and install.

Switching from an old ad hoc build requires a one-time migration. Quit the old copy and move it out of Applications before the first signed install. Grant Accessibility access to the installed app. Changing the signing identity again or moving to another Mac may require fresh approval.

## Battery display

A small bolt next to a percentage means macOS reports that accessory is charging. The AirPods case has a separate indicator in the menu. Click the percentages for details. AirPods show the lower reported earbud level. Click to see the left, right, and case readings that macOS supplies. The case reading may be the last value the earbuds reported. The bar shows one reading per accessory type. A live hardware reading takes priority over a duplicate Bluetooth report.

The app refreshes after audio device changes, on wake, and every 12 seconds. Use **Refresh Now** to update immediately. When no supported device reports a charge, the menu bar item disappears. Open the app again from Spotlight to reach its menu.

To run automatically, choose **Open at Login** from the installed app’s menu.

## Monitor refresh rate

Open **Refresh Rate** in the menu to see the current rate of connected external monitors. Choose a rate under **Both Displays** to change two monitors together. Use **Left** or **Right** to change just one. For stacked monitors these are **Top** and **Bottom**. **Mixed** means the current rates differ.

The menu lists rates macOS offers at the current resolution and scaling. Shared choices are available on every listed display. Accessory Bar reads the choices each time the menu opens and asks macOS to save a rate only when you select it. Mirrored and built-in screens are left to System Settings.

## Scroll speed

Click the percentages in the menu bar and drag **Scroll Speed**. The slider adjusts vertical and horizontal scrolling for both trackpads and mice from 0.5× to 3.0× in 0.1× steps. Click the reset arrow to restore the normal 1.0× speed.

The setting takes effect immediately and is saved across launches. It applies only while Accessory Bar runs and leaves macOS settings unchanged. Command-scroll and Control-scroll pass through unchanged. Custom speed needs **System Settings → Privacy & Security → Accessibility → Accessory Bar**, independently of the three-finger click option.

**Natural Scrolling** changes the Mac’s scroll direction for both the trackpad and mouse. A checkmark means content moves in the same direction as your fingers. This is the macOS setting, so it persists when you quit Accessory Bar.

## Three-finger middle-click

Choose **Three-Finger Middle Click** in the menu, then grant Accessory Bar permission in **System Settings → Privacy & Security → Accessibility**. The switch shows a dash until the feature is ready. The battery display works without this permission.

Point at a link and press the trackpad once with three fingers. The app changes that button press and release into a standard middle-click. Browsers decide whether a new tab opens in the foreground. Other apps receive their usual middle-click action. Turn off the menu option to stop the remapping. If macOS three-finger drag is enabled, its simulated clicks can conflict with this gesture.

## Four-finger swipe for arrows

Choose **Four-Finger Swipe for Arrows** in the menu. Swipe left or right with four fingers to send one Left Arrow or Right Arrow keypress to the active app. Lift your fingers before swiping again. The direction follows your fingers regardless of Natural Scrolling. Three-finger swipes still switch desktops if enabled in macOS. Vertical gestures and the middle-click option work independently.

The app uses Accessibility and the private macOS MultitouchSupport framework. Middle-click only needs the contact count. With swipe arrows enabled, the app compares four finger positions in memory and filters the matching horizontal desktop gesture. Turning the option off restores the usual behavior without changing system settings. The app saves the toggle and keeps no input history. A macOS update could change these private interfaces.

## Code

- `Battery.swift` identifies accessories, validates percentages and merges readings.
- `Devices.swift` supplies two implementations of `BatterySource`. One reads IOKit. The other parses only connected devices from the local Bluetooth report. Charging status comes from `pmset -g accps` and must match the connected accessory’s name and percentage.
- `Monitor.swift` coordinates reads off the main thread and delivers changes to the UI.
- `Views.swift` draws the menu bar label and device list.
- `DisplayRates.swift` matches and applies monitor modes. `RefreshRateMenu.swift` builds the shared and individual rate menus.
- `TrackpadContacts.swift` reads contact counts and four-finger positions per trackpad.
- `SwipeArrows.swift` recognizes horizontal swipes, filters desktop gestures and sends arrow keys.
- `MiddleClick.swift` maps button events.
- `PointerService.swift` manages the event filter, preferences and Accessibility access.
- `ScrollSpeed.swift` scales scroll distances. `ScrollSpeedView.swift` provides the slider and reset control.
- `NaturalScrolling.swift` reads and updates the system scroll direction. It uses the private PreferencePanesSupport framework when available.
- `App.swift` manages the status item and menu actions.

The app does not record keystrokes, capture audio, store Bluetooth reports, or use a network service.
