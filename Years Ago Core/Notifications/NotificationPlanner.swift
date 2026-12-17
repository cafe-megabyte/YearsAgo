import Foundation

/// What a daily notification says about one day.
public struct DailyDigest: Hashable, Sendable {
    /// The day the notification is delivered on.
    public var day: CalendarDay
    /// The distances to earlier years with hits, ascending.
    public var yearsAgo: [Int]
    /// The counts over all those years.
    public var counts: MediaCounts

    public init(day: CalendarDay, yearsAgo: [Int], counts: MediaCounts) {
        self.day = day
        self.yearsAgo = yearsAgo
        self.counts = counts
    }
}

/// Decides on which days a notification is due and what it says.
public enum NotificationPlanner {
    /// The most notifications kept scheduled. The system allows 64 per app.
    public static let maximumScheduled = 60

    /// The days from `firstDay` on that have hits, at most `limit` of them, looking `searchDays` ahead.
    public static func digests(
        from firstDay: CalendarDay,
        limit: Int = maximumScheduled,
        searchDays: Int = 366,
        index: DayIndex,
        calendar: DayCalendar
    ) -> [DailyDigest] {
        var digests: [DailyDigest] = []
        var day = firstDay
        for _ in 0..<searchDays {
            guard digests.count < limit else { break }
            let byYear = index.countsByYear(matching: day, calendar: calendar)
            if !byYear.isEmpty {
                digests.append(DailyDigest(
                    day: day,
                    yearsAgo: byYear.keys.map { day.year - $0 }.sorted(),
                    counts: byYear.values.reduce(.zero, +)
                ))
            }
            day = calendar.dayAfter(day)
        }
        return digests
    }

    /// The first day whose reminder time is still ahead of `now`.
    public static func firstDay(now: Date, reminderMinuteOfDay: Int, calendar: DayCalendar) -> CalendarDay {
        let today = calendar.day(of: now)
        let reminder = calendar.date(today, minuteOfDay: reminderMinuteOfDay)
        return reminder > now ? today : calendar.dayAfter(today)
    }

    /// The notification text, for example "17 December: 1, 3 and 14 years ago · 34 photos, 4 videos".
    public static func body(for digest: DailyDigest, calendar: DayCalendar, locale: Locale = .current) -> String {
        let date = calendar.startOfDay(digest.day)
        var format = Date.FormatStyle(date: .omitted, time: .omitted, locale: locale, calendar: calendar.calendar, timeZone: calendar.calendar.timeZone)
        format = format.day().month(.wide)
        let dayText = date.formatted(format)
        return "\(dayText): \(CountText.yearsAgo(list: digest.yearsAgo, locale: locale)) · \(CountText.summary(digest.counts))"
    }
}
