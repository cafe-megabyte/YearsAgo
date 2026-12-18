import Foundation
import UserNotifications

/// Keeps the daily reminders scheduled.
///
/// Reminders always use the real date, never the custom date. They are scheduled ahead
/// for the next days with hits and have to be refreshed regularly: on launch, when the app
/// comes to the foreground, when settings or the library change, and in the background.
@MainActor
public final class NotificationScheduler {
    public static let shared = NotificationScheduler()

    /// The reminder's own sound, `Resources/Reminder.caf` in the app bundle.
    /// If the file is missing, the system plays its default sound.
    private static let reminderSound = UNNotificationSound(named: UNNotificationSoundName("Reminder.caf"))

    private let settings: AppSettings
    private let center: UNUserNotificationCenter
    private var pendingWork: Task<Void, Never>?

    public init(settings: AppSettings = .shared, center: UNUserNotificationCenter = .current()) {
        self.settings = settings
        self.center = center
    }

    /// Asks for permission once, the first time photo access is available.
    public func requestPermissionIfNeeded() async {
        guard !settings.didRequestNotificationPermission else { return }
        settings.didRequestNotificationPermission = true
        _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
        await rescheduleNow()
    }

    /// Whether the system allows the app to post notifications.
    public func isAuthorized() async -> Bool {
        let status = await center.notificationSettings().authorizationStatus
        return status == .authorized || status == .provisional || status == .ephemeral
    }

    /// Whether the user turned notifications off for the app in system settings.
    public func isDenied() async -> Bool {
        await center.notificationSettings().authorizationStatus == .denied
    }

    /// Reschedules soon. Calls in quick succession are combined.
    public func reschedule() {
        pendingWork?.cancel()
        pendingWork = Task {
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            await rescheduleNow()
        }
    }

    /// Replaces all scheduled reminders.
    public func rescheduleNow() async {
        guard settings.reminderEnabled, PhotoLibrary.access.canRead, await isAuthorized() else {
            center.removeAllPendingNotificationRequests()
            return
        }

        let calendar = DayCalendar()
        let includeHidden = settings.showsHiddenAssets
        let minuteOfDay = settings.reminderMinuteOfDay
        let firstDay = NotificationPlanner.firstDay(now: .now, reminderMinuteOfDay: minuteOfDay, calendar: calendar)

        let digests = await Task.detached(priority: .utility) {
            let index = DayIndex.build(calendar: calendar, includeHidden: includeHidden)
            return NotificationPlanner.digests(from: firstDay, index: index, calendar: calendar)
        }.value
        guard !Task.isCancelled else { return }

        center.removeAllPendingNotificationRequests()
        for digest in digests {
            let content = UNMutableNotificationContent()
            content.body = NotificationPlanner.body(for: digest, calendar: calendar)
            content.sound = Self.reminderSound
            var components = DateComponents()
            components.year = digest.day.year
            components.month = digest.day.month
            components.day = digest.day.day
            components.hour = minuteOfDay / 60
            components.minute = minuteOfDay % 60
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(identifier: "day-\(digest.day)", content: content, trigger: trigger)
            try? await center.add(request)
        }
    }
}
