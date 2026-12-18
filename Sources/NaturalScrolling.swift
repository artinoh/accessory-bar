import Foundation

enum NaturalScrolling {
    private static let key = "com.apple.swipescrolldirection" as CFString
    private static let apply: (@convention(c) (Bool) -> Void)? = {
        let path = "/System/Library/PrivateFrameworks/PreferencePanesSupport.framework/PreferencePanesSupport"
        guard let library = dlopen(path, RTLD_LAZY | RTLD_LOCAL),
              let setter = dlsym(library, "setSwipeScrollDirection") else { return nil }
        return unsafeBitCast(setter, to: (@convention(c) (Bool) -> Void).self)
    }()

    static var enabled: Bool {
        CFPreferencesCopyValue(key, kCFPreferencesAnyApplication, kCFPreferencesCurrentUser,
                               kCFPreferencesAnyHost) as? Bool ?? true
    }

    static func setEnabled(_ value: Bool) -> Bool {
        CFPreferencesSetValue(key, value as CFBoolean, kCFPreferencesAnyApplication,
                              kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        guard CFPreferencesSynchronize(kCFPreferencesAnyApplication, kCFPreferencesCurrentUser,
                                       kCFPreferencesAnyHost) else { return false }
        if let apply {
            apply(value)
        } else {
            DistributedNotificationCenter.default().postNotificationName(
                Notification.Name("SwipeScrollDirectionDidChangeNotification"),
                object: nil, userInfo: nil, deliverImmediately: true)
        }
        return enabled == value
    }
}
