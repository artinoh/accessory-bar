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

private struct TrackpadFrame {
    var fingers = 0
    var timestamp: TimeInterval = 0
    var swipe = FourFingerSwipe()
    var onSwipe: ((ArrowKey) -> Void)?

    mutating func update(_ data: UnsafeRawPointer?, count: Int) {
        fingers = count
        timestamp = ProcessInfo.processInfo.systemUptime
        guard let onSwipe, let key = swipe.update(count: count, positions: Self.positions(data)) else { return }
        DispatchQueue.main.async { onSwipe(key) }
    }

    private static func positions(_ data: UnsafeRawPointer?) -> [SIMD2<Float>] {
        guard let data else { return [] }
        let stride = 96
        var points: [(id: Int32, position: SIMD2<Float>)] = []
        for index in 0..<4 {
            let touch = data.advanced(by: index * stride)
            let state = touch.load(fromByteOffset: 20, as: Int32.self)
            guard state == 3 || state == 4 else { return [] }
            let id = touch.load(fromByteOffset: 16, as: Int32.self)
            let point = touch.loadUnaligned(fromByteOffset: 32, as: SIMD2<Float>.self)
            guard (0...1).contains(point.x), (0...1).contains(point.y) else { return [] }
            points.append((id, point))
        }
        return points.sorted { $0.id < $1.id }.map(\.position)
    }
}

final class TrackpadContacts {
    private static let api = Multitouch()
    private static let frames = OSAllocatedUnfairLock(initialState: [UInt: TrackpadFrame]())
    private static let callback: Frame = { device, data, count, _, _ in
        let key = UInt(bitPattern: device)
        frames.withLockUnchecked { $0[key]?.update(data, count: Int(count)) }
    }
    private var devices: [io_service_t: AnyObject] = [:]

    func hasFingers(_ count: Int) -> Bool {
        let cutoff = ProcessInfo.processInfo.systemUptime - 0.2
        return Self.frames.withLock {
            $0.values.contains { $0.fingers == count && $0.timestamp >= cutoff }
        }
    }

    var count: Int { devices.count }

    func refresh(onSwipe: ((ArrowKey) -> Void)? = nil) {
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
        for device in devices.values {
            let key = UInt(bitPattern: Unmanaged.passUnretained(device).toOpaque())
            Self.frames.withLock { frames in
                if frames[key] == nil || (frames[key]?.onSwipe == nil) != (onSwipe == nil) {
                    frames[key] = TrackpadFrame(onSwipe: onSwipe)
                }
            }
        }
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
