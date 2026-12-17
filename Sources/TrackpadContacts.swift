import Foundation
import IOKit
import os

private typealias Pad = UnsafeRawPointer
private typealias Frame = @convention(c) (Pad, UnsafeRawPointer?, Int32, Double, Int32) -> Void
private typealias Register = @convention(c) (Pad, Frame) -> Void

private struct Multitouch {
    let list: @convention(c) () -> Unmanaged<CFArray>?
    let service: @convention(c) (Pad) -> io_service_t
    let register: Register
    let unregister: Register
    let start: @convention(c) (Pad, Int32) -> Int32
    let stop: @convention(c) (Pad) -> Void

    init?() {
        let path = "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport"
        guard let library = dlopen(path, RTLD_NOW | RTLD_LOCAL),
              let list = dlsym(library, "MTDeviceCreateList"),
              let service = dlsym(library, "MTDeviceGetService"),
              let register = dlsym(library, "MTRegisterContactFrameCallback"),
              let unregister = dlsym(library, "MTUnregisterContactFrameCallback"),
              let start = dlsym(library, "MTDeviceStart"),
              let stop = dlsym(library, "MTDeviceStop") else { return nil }
        self.list = unsafeBitCast(list, to: (@convention(c) () -> Unmanaged<CFArray>?).self)
        self.service = unsafeBitCast(service, to: (@convention(c) (Pad) -> io_service_t).self)
        self.register = unsafeBitCast(register, to: Register.self)
        self.unregister = unsafeBitCast(unregister, to: Register.self)
        self.start = unsafeBitCast(start, to: (@convention(c) (Pad, Int32) -> Int32).self)
        self.stop = unsafeBitCast(stop, to: (@convention(c) (Pad) -> Void).self)
    }
}

final class TrackpadContacts {
    private static let api = Multitouch()
    private static let frames = OSAllocatedUnfairLock(initialState: [UInt: TimeInterval]())
    private static let callback: Frame = { device, _, count, _, _ in
        let time = count == 3 ? ProcessInfo.processInfo.systemUptime : nil
        let key = UInt(bitPattern: device)
        frames.withLock { $0[key] = time }
    }
    private var devices: [io_service_t: AnyObject] = [:]

    var hasThreeFingers: Bool {
        let cutoff = ProcessInfo.processInfo.systemUptime - 0.2
        return Self.frames.withLock { $0.values.contains { $0 >= cutoff } }
    }

    var count: Int { devices.count }

    func refresh() {
        guard let api = Self.api, let list = api.list()?.takeRetainedValue() else { return }
        var present = Set<io_service_t>()
        for index in 0..<CFArrayGetCount(list) {
            guard let pad = CFArrayGetValueAtIndex(list, index) else { continue }
            let service = api.service(pad)
            present.insert(service)
            guard devices[service] == nil else { continue }
            let flags = IOOptionBits(kIORegistryIterateRecursively | kIORegistryIterateParents)
            let name = IORegistryEntrySearchCFProperty(service, kIOServicePlane, "Product" as CFString,
                                                       nil, flags) as? String
            guard name?.localizedCaseInsensitiveContains("trackpad") == true else { continue }
            api.register(pad, Self.callback)
            if api.start(pad, 0) == 0 {
                devices[service] = Unmanaged<AnyObject>.fromOpaque(pad).takeUnretainedValue()
            } else {
                api.unregister(pad, Self.callback)
            }
        }
        for id in devices.keys where !present.contains(id) { remove(id) }
    }

    private func remove(_ id: io_service_t) {
        guard let api = Self.api, let device = devices.removeValue(forKey: id) else { return }
        let pad = Unmanaged.passUnretained(device).toOpaque()
        api.unregister(pad, Self.callback)
        api.stop(pad)
        let key = UInt(bitPattern: pad)
        Self.frames.withLock { $0[key] = nil }
    }

    func stop() {
        for id in devices.keys { remove(id) }
    }

    deinit { stop() }
}
