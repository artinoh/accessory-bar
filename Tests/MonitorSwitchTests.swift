import Foundation

private final class TestLink: InputLink {
    var live: Set<String> = []
    var requests: [String] = []
    var released: [String] = []
    var releasesSucceed = true

    func connected(_ address: String) -> Bool { live.contains(address) }
    func connect(_ address: String) -> Bool {
        requests.append(address)
        return true
    }
    func release(_ address: String) -> Bool {
        released.append(address)
        live.remove(address)
        return releasesSucceed
    }
    func cancel() {}
}

func testMonitorSwitch() {
    let hub = USBModel(vendor: 12, product: 34)
    let monitor = USBDevice(model: hub, hubs: [])
    let keys = USBDevice(model: USBModel(vendor: 0x05ac, product: 0x0322), hubs: [hub])
    let pad = USBDevice(model: USBModel(vendor: 0x05ac, product: 0x0324), hubs: [hub])
    let usb = [monitor, keys, pad]
    let report = """
    {"SPBluetoothDataType":[{
      "device_connected":[
        {"Test A":{"device_productID":"0x0322","device_vendorID":"0x004C","device_address":"02-00-00-00-00-01"}},
        {"Test C":{"device_productID":"0x0323","device_vendorID":"0x004C","device_address":"02-00-00-00-00-03"}}],
      "device_not_connected":[
        {"Test B":{"device_productID":"0x0324","device_vendorID":"0x004C","device_address":"02:00:00:00:00:02"}}]
    }]}
    """
    let data = Data(report.utf8)
    let desk = MonitorDesk.learn(usb: usb, bluetooth: data)!
    let addresses = ["02:00:00:00:00:01", "02:00:00:00:00:02"]
    precondition(desk.inputs.map(\.address) == addresses)
    precondition(MonitorDesk.learn(usb: [monitor, keys], bluetooth: data) == nil)
    precondition(MonitorDesk.learn(usb: usb + [pad], bluetooth: data) == nil)
    let ambiguous = report.replacingOccurrences(of: "0x0323", with: "0x0322")
    precondition(MonitorDesk.learn(usb: usb, bluetooth: Data(ambiguous.utf8)) == nil)
    precondition(MonitorDesk.learn(usb: usb, bluetooth: Data()) == nil)
    let saved = try! JSONEncoder().encode(desk)
    let restored = try! JSONDecoder().decode(MonitorDesk.self, from: saved)
    precondition(restored == desk)

    let link = TestLink()
    let session = DeskSession(desk: desk, link: link)
    session.update([], now: 0)
    precondition(link.requests.isEmpty && link.released.isEmpty)
    session.update(usb, now: 1)
    precondition(session.status == .ready && link.requests.isEmpty)
    session.update([monitor, keys], now: 2)
    precondition(link.requests == [desk.trackpad.address])
    link.live.insert(desk.trackpad.address)
    session.update([monitor], now: 3)
    precondition(link.requests.last == desk.keyboard.address)
    link.live.insert(desk.keyboard.address)
    session.update([monitor], now: 4)
    precondition(session.status == .ready)
    session.update([], now: 5)
    session.update([], now: 6)
    precondition(link.released == addresses && session.status == .waiting)
    session.update([monitor], now: 7)
    session.update([monitor], now: 9)
    precondition(link.requests.suffix(2) == addresses[...])
    session.update([monitor], now: 99)
    precondition(session.status == .failed)
    session.update([monitor], now: 100, retry: true)
    precondition(session.status == .connecting)
    link.releasesSucceed = false
    session.update([], now: 101)
    precondition(session.status == .releaseFailed && link.released == addresses + addresses)
    print("Passed desk enrollment, wired fallback, release, attach, timeout and retry checks.")
}
