import Foundation
import IOKit

final class USBChanges {
    private let port: IONotificationPortRef
    private var iterators: [io_iterator_t] = []
    private let changed: () -> Void

    init?(changed: @escaping () -> Void) {
        guard let port = IONotificationPortCreate(kIOMainPortDefault) else { return nil }
        self.port = port
        self.changed = changed
        IONotificationPortSetDispatchQueue(port, .main)
        for event in [kIOFirstMatchNotification, kIOTerminatedNotification] {
            var iterator: io_iterator_t = 0
            let result = IOServiceAddMatchingNotification(port, event, IOServiceMatching("IOUSBHostDevice"),
                { context, iterator in
                    USBChanges.drain(iterator)
                    guard let context else { return }
                    Unmanaged<USBChanges>.fromOpaque(context).takeUnretainedValue().changed()
                }, Unmanaged.passUnretained(self).toOpaque(), &iterator)
            guard result == KERN_SUCCESS else { return nil }
            iterators.append(iterator)
            Self.drain(iterator)
        }
    }

    private static func drain(_ iterator: io_iterator_t) {
        while true {
            let entry = IOIteratorNext(iterator)
            if entry == 0 { return }
            IOObjectRelease(entry)
        }
    }

    deinit {
        for iterator in iterators { IOObjectRelease(iterator) }
        IONotificationPortDestroy(port)
    }
}
