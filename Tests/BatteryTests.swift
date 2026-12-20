import Foundation

private struct StubSource: BatterySource {
    let readings: Readings
    func read() -> Readings { readings }
}

@main
struct BatteryTests {
    @MainActor static func main() {
        testDisplayRates()
        testMiddleClick()
        testSwipeArrows()
        testScrollSpeed()
        let data = Data("""
        {
          "SPBluetoothDataType": [{
            "device_connected": [
              {"Studio": {"device_productID":"0x202D", "device_vendorID":"0x004C", "device_batteryLevelMain":"78%"}},
              {"Buds": {"device_productID":"0x2027", "device_vendorID":"0x004C", "device_batteryLevelLeft":"81%", "device_batteryLevelRight":"66%", "device_batteryLevelCase":"30%"}},
              {"Magic Mouse": {"device_batteryLevelMain":"0%"}},
              {"Magic Trackpad": {"device_batteryLevelMain":"44 %"}},
              {"Other headset": {"device_batteryLevelMain":"40%"}}
            ],
            "device_not_connected": [
              {"Magic Keyboard": {"device_batteryLevelMain":"98%"}},
              {"AirPods Pro": {"device_batteryLevelLeft":"100%"}}
            ]
          }]
        }
        """.utf8)
        let bluetooth = BluetoothReport.parse(data)!
        precondition(bluetooth.count == 4 && bluetooth[.keyboard] == nil)
        precondition(bluetooth[.airPodsMax]?.level == 78)
        precondition(bluetooth[.airPods]?.level == 66 && bluetooth[.airPods]?.caseLevel == 30)
        precondition(bluetooth[.mouse]?.level == 0 && bluetooth[.trackpad]?.level == 44)
        precondition(Reading(.airPods, main: nil, caseLevel: 12) == nil)
        precondition(Reading(.airPods, main: nil, right: 100)?.level == 100)
        precondition(Reading(.airPods, main: nil, left: 255, right: 10)?.level == 10)
        precondition(Reading(.mouse, main: -1) == nil && Reading(.keyboard, main: 101) == nil)
        precondition(BluetoothReport.parse(Data("invalid".utf8)) == nil)
        let offline = Data("""
        {"SPBluetoothDataType":[{"device_not_connected":[{"AirPods Max":{"device_batteryLevelMain":"82%"}}]}]}
        """.utf8)
        precondition(BluetoothReport.parse(offline)?.isEmpty == true)
        precondition(visibleReadings(hid: [:], bluetooth: [:]).isEmpty)

        let wired: Readings = [.keyboard: Reading(.keyboard, main: 50, wired: true)!,
                               .trackpad: Reading(.trackpad, main: 71, wired: true)!]
        let power = ChargingReport("""
         -Magic Mouse (id=1)    0%; discharging present: true
         -Magic Keyboard (id=2)    50%; charging present: true
         -Magic Trackpad (id=3)    71%; AC attached; not charging present: true
         -Magic Trackpad (id=4)    18%; charging present: true
         -Studio (id=5)    78%; charging; 0:11 remaining present: true
         -Buds Case (id=6)    30%; charging present: true
         -Offline Mouse (id=7)    0%; charging present: true
        """)
        let full = Reading(.trackpad, main: 100, wired: true)!
        let fullStatus = ChargingReport("""
         -Magic Trackpad (id=999)\t100%; charging present: true
         -Magic Trackpad (id=888)\t93%; AC attached; not charging present: true
        """)
        let charging = fullStatus.applying(to: full)
        precondition(charging.isCharging && charging.level == 100)
        precondition(charging.detail == "USB" && !charging.summary.contains("93%"))
        let wireless = fullStatus.applying(to: Reading(.trackpad, main: 93)!)
        precondition(!wireless.isCharging && wireless.level == 93 && wireless.detail == "Bluetooth")
        precondition(!ChargingReport("").applying(to: full).isCharging)
        var received: [Reading] = []
        let monitor = BatteryMonitor(hid: StubSource(readings: wired),
                                     bluetooth: StubSource(readings: bluetooth), charging: { power }) {
            received = $0
        }
        monitor.refresh()
        let limit = Date().addingTimeInterval(3)
        while received.isEmpty && Date() < limit {
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
        precondition(received.map(\.kind) == Accessory.allCases)
        precondition(received.map(\.level) == [0, 50, 71, 66, 78])
        precondition(received.map(\.isCharging) == [false, true, false, false, true])
        precondition(received.filter(\.caseIsCharging).map(\.kind) == [.airPods])
        print("Passed parsing, connection filtering, earbud selection, source merging and charging checks.")
    }
}
