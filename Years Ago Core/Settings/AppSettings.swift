import Foundation

/// The user's settings, stored in `UserDefaults`.
///
/// Every change posts ``didChangeNotification``.
@MainActor
public final class AppSettings {
    public static let shared = AppSettings()

    public static let didChangeNotification = Notification.Name("AppSettingsDidChange")

    /// The default reminder time: 05:00.
    public static let defaultReminderMinuteOfDay = 5 * 60

    private enum Key {
        static let reminderEnabled = "reminderEnabled"
        static let reminderMinuteOfDay = "reminderMinuteOfDay"
        static let usesCustomDate = "usesCustomDate"
        static let customDay = "customDay"
        static let showsHiddenAssets = "showsHiddenAssets"
        static let didRequestNotificationPermission = "didRequestNotificationPermission"
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [
            Key.reminderEnabled: true,
            Key.reminderMinuteOfDay: Self.defaultReminderMinuteOfDay,
            Key.usesCustomDate: false,
            Key.showsHiddenAssets: true,
            Key.didRequestNotificationPermission: false,
        ])
    }

    /// Whether the daily reminder is on.
    public var reminderEnabled: Bool {
        get { defaults.bool(forKey: Key.reminderEnabled) }
        set { set(newValue, forKey: Key.reminderEnabled) }
    }

    /// The reminder time as minutes after midnight.
    public var reminderMinuteOfDay: Int {
        get { defaults.integer(forKey: Key.reminderMinuteOfDay) }
        set { set(min(max(newValue, 0), 24 * 60 - 1), forKey: Key.reminderMinuteOfDay) }
    }

    /// Whether the custom date replaces today as the reference day.
    public var usesCustomDate: Bool {
        get { defaults.bool(forKey: Key.usesCustomDate) }
        set { set(newValue, forKey: Key.usesCustomDate) }
    }

    /// The custom date. `nil` until one was chosen.
    public var customDay: CalendarDay? {
        get { CalendarDay(packedValue: defaults.integer(forKey: Key.customDay)) }
        set { set(newValue?.packedValue, forKey: Key.customDay) }
    }

    /// Whether assets from the Hidden album are included.
    public var showsHiddenAssets: Bool {
        get { defaults.bool(forKey: Key.showsHiddenAssets) }
        set { set(newValue, forKey: Key.showsHiddenAssets) }
    }

    /// Whether the app already asked for permission to send notifications.
    public var didRequestNotificationPermission: Bool {
        get { defaults.bool(forKey: Key.didRequestNotificationPermission) }
        set { defaults.set(newValue, forKey: Key.didRequestNotificationPermission) }
    }

    /// The custom day when it is in use.
    public var activeCustomDay: CalendarDay? {
        usesCustomDate ? customDay : nil
    }

    /// The day the app shows: the custom date if it is on, otherwise `today`.
    public func referenceDay(today: CalendarDay) -> CalendarDay {
        activeCustomDay ?? today
    }

    private func set(_ value: Any?, forKey key: String) {
        defaults.set(value, forKey: key)
        NotificationCenter.default.post(name: Self.didChangeNotification, object: self)
    }
}
