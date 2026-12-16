import Foundation
import IOKit

protocol BatterySource {
    func read() -> Readings
}

struct HIDSource: BatterySource {
    func read() -> Readings {
        var readings = Readings()
        let match = IOServiceMatching("AppleDeviceManagementHIDEventService")
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, match, &iterator) == KERN_SUCCESS
            else { return [:] }
        defer { IOObjectRelease(iterator) }

        while true {
            let device = IOIteratorNext(iterator)
            if device == 0 { return readings }
            defer { IOObjectRelease(device) }
            if let value = reading(for: device), readings[value.kind]?.wired != true {
                readings[value.kind] = value
            }
        }
    }

    private func reading(for device: io_registry_entry_t) -> Reading? {
        func property(_ key: String) -> Any? {
            IORegistryEntryCreateCFProperty(device, key as CFString, kCFAllocatorDefault, 0)?
                .takeRetainedValue()
        }
        guard property("Built-In") as? Bool != true,
              let level = property("BatteryPercent") as? Int,
              let name = property("Product") as? String,
              let kind = Accessory.identify(name: name, product: property("ProductID") as? Int,
                                            vendor: property("VendorID") as? Int) else { return nil }
        return Reading(kind, main: level, wired: property("Transport") as? String == "USB", deviceName: name)
    }
}

private func systemReport(_ path: String, _ arguments: [String]) -> Data {
    let task = Process()
    let pipe = Pipe()
    task.executableURL = URL(fileURLWithPath: path)
    task.arguments = arguments
    task.standardOutput = pipe
    task.standardError = FileHandle.nullDevice
    do { try task.run() } catch { return Data() }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    task.waitUntilExit()
    return task.terminationStatus == 0 ? data : Data()
}

struct ChargingReport {
    private var states: [String: [Int: Bool]] = [:]

    static func read() -> Self {
        let data = systemReport("/usr/bin/pmset", ["-g", "accps"])
        return Self(String(data: data, encoding: .utf8) ?? String(data: data, encoding: .macOSRoman) ?? "")
    }

    init(_ text: String) {
        for line in text.split(whereSeparator: \.isNewline) {
            guard let match = line.firstMatch(of: #/^\s*-(.+) \(id=\d+\)\s+(\d+)%;\s+(.+)/#),
                  let level = Int(match.2) else { continue }
            states[String(match.1), default: [:]][level] = match.3.hasPrefix("charging")
        }
    }

    func applying(to reading: Reading) -> Reading {
        var result = reading
        let levels = states[reading.deviceName] ?? [:]
        result.isCharging = levels[reading.level] == true
        if reading.wired, levels.count == 2, levels[reading.level] != nil {
            result.alternateLevel = levels.keys.first { $0 != reading.level }
        }
        if let level = reading.caseLevel {
            result.caseIsCharging = states[reading.deviceName + " Case"]?[level] == true
        }
        return result
    }
}

struct BluetoothSource: BatterySource {
    func read() -> Readings {
        let data = systemReport("/usr/sbin/system_profiler", ["SPBluetoothDataType", "-json", "-timeout", "6"])
        return BluetoothReport.parse(data) ?? [:]
    }
}

enum BluetoothReport {
    private static func identifier(_ value: Any?) -> Int? {
        if let n = value as? Int { return n }
        guard let text = value as? String else { return nil }
        return text.lowercased().hasPrefix("0x") ? Int(text.dropFirst(2), radix: 16) : Int(text)
    }

    private static func reading(name: String, record: [String: Any]) -> Reading? {
        guard let kind = Accessory.identify(name: name, product: identifier(record["device_productID"]),
                vendor: identifier(record["device_vendorID"]), minor: record["device_minorType"] as? String ?? "")
            else { return nil }

        func level(_ key: String) -> Int? {
            guard let raw = record["device_batteryLevel" + key] else { return nil }
            let text = String(describing: raw).trimmingCharacters(in: .whitespacesAndNewlines)
            let digits = text.hasSuffix("%") ? String(text.dropLast()) : text
            return Int(digits.trimmingCharacters(in: .whitespacesAndNewlines))
        }

        let main = level("Main") ?? level("Single") ?? level("Combined") ?? level("")
        return Reading(kind, main: main, left: level("Left"), right: level("Right"),
                       caseLevel: level("Case"), deviceName: name)
    }

    static func parse(_ data: Data) -> Readings? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let sections = root["SPBluetoothDataType"] as? [[String: Any]] else { return nil }
        var readings = Readings()
        for section in sections {
            let devices = section["device_connected"] as? [[String: [String: Any]]] ?? []
            for entry in devices {
                for (name, record) in entry {
                    if let value = reading(name: name, record: record) { readings[value.kind] = value }
                }
            }
        }
        return readings
    }
}
