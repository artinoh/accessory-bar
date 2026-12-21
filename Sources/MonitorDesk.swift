import Foundation
import IOKit

struct USBModel: Codable, Equatable {
    let vendor: Int
    let product: Int
}

struct USBDevice {
    let model: USBModel
    let hubs: [USBModel]

    static func connected() -> [Self]? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOUSBHostDevice"),
                                          &iterator) == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(iterator) }
        var devices: [Self] = []
        while true {
            let entry = IOIteratorNext(iterator)
            guard entry != 0 else { return IOIteratorIsValid(iterator) != 0 ? devices : nil }
            defer { IOObjectRelease(entry) }
            guard let device = model(of: entry) else { continue }
            var hubs: [USBModel] = []
            var node = entry
            var parent: io_registry_entry_t = 0
            while IORegistryEntryGetParentEntry(node, "IOUSB", &parent) == KERN_SUCCESS {
                if node != entry { IOObjectRelease(node) }
                node = parent
                guard let hub = model(of: node) else { break }
                hubs.insert(hub, at: 0)
            }
            if node != entry { IOObjectRelease(node) }
            devices.append(Self(model: device, hubs: hubs))
        }
    }

    private static func model(of entry: io_registry_entry_t) -> USBModel? {
        func number(_ key: String) -> Int? {
            IORegistryEntryCreateCFProperty(entry, key as CFString, nil, 0)?.takeRetainedValue() as? Int
        }
        guard let vendor = number("idVendor"), let product = number("idProduct") else { return nil }
        return USBModel(vendor: vendor, product: product)
    }
}

struct MonitorDesk: Codable, Equatable {
    struct Input: Codable, Equatable {
        let model: USBModel
        let address: String
    }

    let hub: [USBModel]
    let keyboard: Input
    let trackpad: Input
    var inputs: [Input] { [keyboard, trackpad] }

    func present(in devices: [USBDevice]) -> Bool {
        devices.contains { $0.hubs + [$0.model] == hub }
    }

    static func learn(usb: [USBDevice], bluetooth: Data) -> Self? {
        guard let report = try? JSONSerialization.jsonObject(with: bluetooth) as? [String: Any],
              let sections = report["SPBluetoothDataType"] as? [[String: Any]] else { return nil }
        var addresses: [Int: Set<String>] = [:]
        for section in sections {
            for key in ["device_connected", "device_not_connected"] {
                let entries = section[key] as? [[String: [String: Any]]] ?? []
                for record in entries.flatMap(\.values) {
                    guard let vendor = BluetoothReport.identifier(record["device_vendorID"]),
                          vendor == 0x004c || vendor == 0x05ac,
                          let product = BluetoothReport.identifier(record["device_productID"]),
                          let value = record["device_address"] as? String else { continue }
                    let address = value.uppercased().replacingOccurrences(of: "-", with: ":")
                    guard address.wholeMatch(of: #/([0-9A-F]{2}:){5}[0-9A-F]{2}/#) != nil else { continue }
                    addresses[product, default: []].insert(address)
                }
            }
        }

        func input(_ kind: Accessory) -> (USBDevice, Input)? {
            let matches = usb.filter {
                $0.model.vendor == 0x05ac && Accessory.identify(name: "", product: $0.model.product,
                                                               vendor: $0.model.vendor) == kind
            }
            guard matches.count == 1, let device = matches.first,
                  let candidates = addresses[device.model.product], candidates.count == 1,
                  let address = candidates.first else { return nil }
            return (device, Input(model: device.model, address: address))
        }
        guard let (keys, keyboard) = input(.keyboard), let (pad, trackpad) = input(.trackpad),
              keyboard.address != trackpad.address else { return nil }
        let path = zip(keys.hubs, pad.hubs).prefix { $0 == $1 }.map { $0.0 }
        guard !path.isEmpty else { return nil }
        return Self(hub: path, keyboard: keyboard, trackpad: trackpad)
    }
}
