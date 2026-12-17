import Foundation
import Testing
@testable import YearsAgoCore

@Suite("Notification planner")
struct NotificationPlannerTests {
    let calendar = DayCalendar(timeZone: TimeZone(identifier: "Europe/Berlin")!)

    @Test func indexCountsMatchingDaysPerYear() {
        let index = DayIndex(counts: [
            CalendarDay(year: 2024, month: 2, day: 28): MediaCounts(photos: 1),
            CalendarDay(year: 2024, month: 2, day: 29): MediaCounts(photos: 2, videos: 1),
            CalendarDay(year: 2023, month: 2, day: 28): MediaCounts(videos: 1),
        ])
        let counts = index.countsByYear(matching: CalendarDay(year: 2025, month: 2, day: 28), calendar: calendar)
        #expect(counts == [2024: MediaCounts(photos: 3, videos: 1), 2023: MediaCounts(videos: 1)])
    }

    @Test func digestsOnlyForDaysWithHits() {
        let index = DayIndex(counts: [
            CalendarDay(year: 2023, month: 12, day: 18): MediaCounts(photos: 4),
            CalendarDay(year: 2010, month: 12, day: 18): MediaCounts(videos: 1),
            CalendarDay(year: 2025, month: 12, day: 20): MediaCounts(photos: 1),
        ])
        let digests = NotificationPlanner.digests(
            from: CalendarDay(year: 2026, month: 12, day: 17), searchDays: 10, index: index, calendar: calendar
        )
        #expect(digests == [
            DailyDigest(day: CalendarDay(year: 2026, month: 12, day: 18), yearsAgo: [3, 16], counts: MediaCounts(photos: 4, videos: 1)),
            DailyDigest(day: CalendarDay(year: 2026, month: 12, day: 20), yearsAgo: [1], counts: MediaCounts(photos: 1)),
        ])
    }

    @Test func digestsRespectLimit() {
        var counts: [CalendarDay: MediaCounts] = [:]
        var day = CalendarDay(year: 2020, month: 1, day: 1)
        for _ in 0..<366 {
            counts[day] = MediaCounts(photos: 1)
            day = calendar.dayAfter(day)
        }
        let digests = NotificationPlanner.digests(
            from: CalendarDay(year: 2026, month: 1, day: 1), index: DayIndex(counts: counts), calendar: calendar
        )
        #expect(digests.count == NotificationPlanner.maximumScheduled)
    }

    @Test func firstDayIsTodayBeforeReminderTime() {
        let now = calendar.date(CalendarDay(year: 2026, month: 12, day: 17), minuteOfDay: 5 * 60 + 59)
        #expect(NotificationPlanner.firstDay(now: now, reminderMinuteOfDay: 360, calendar: calendar) == CalendarDay(year: 2026, month: 12, day: 17))
    }

    @Test func firstDayIsTomorrowAfterReminderTime() {
        let now = calendar.date(CalendarDay(year: 2026, month: 12, day: 17), minuteOfDay: 6 * 60)
        #expect(NotificationPlanner.firstDay(now: now, reminderMinuteOfDay: 360, calendar: calendar) == CalendarDay(year: 2026, month: 12, day: 18))
    }

    @Test func bodyNamesDayYearsAndCounts() {
        let digest = DailyDigest(day: CalendarDay(year: 2026, month: 12, day: 17), yearsAgo: [1, 3, 14], counts: MediaCounts(photos: 34, videos: 4))
        let body = NotificationPlanner.body(for: digest, calendar: calendar, locale: Locale(identifier: "en_GB"))
        #expect(body == "17 December: 1, 3 and 14 years ago · 34 photos, 4 videos")
    }

    @Test func bodyForSingleYear() {
        let digest = DailyDigest(day: CalendarDay(year: 2026, month: 12, day: 17), yearsAgo: [1], counts: MediaCounts(photos: 1))
        let body = NotificationPlanner.body(for: digest, calendar: calendar, locale: Locale(identifier: "en_GB"))
        #expect(body == "17 December: 1 year ago · 1 photo")
    }
}
