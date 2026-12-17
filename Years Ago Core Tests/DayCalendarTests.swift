import Foundation
import Testing
@testable import YearsAgoCore

@Suite("Day calendar")
struct DayCalendarTests {
    let calendar = DayCalendar(timeZone: TimeZone(identifier: "Europe/Berlin")!)

    @Test func leapYears() {
        #expect(DayCalendar.isLeapYear(2024))
        #expect(DayCalendar.isLeapYear(2000))
        #expect(!DayCalendar.isLeapYear(1900))
        #expect(!DayCalendar.isLeapYear(2023))
    }

    @Test func ordinaryDayMatchesSameDay() {
        let reference = CalendarDay(year: 2026, month: 12, day: 17)
        #expect(calendar.matchingDays(for: reference, in: 2019) == [CalendarDay(year: 2019, month: 12, day: 17)])
    }

    @Test func february29MatchesFebruary28InCommonYears() {
        let reference = CalendarDay(year: 2024, month: 2, day: 29)
        #expect(calendar.matchingDays(for: reference, in: 2023) == [CalendarDay(year: 2023, month: 2, day: 28)])
        #expect(calendar.matchingDays(for: reference, in: 2020) == [CalendarDay(year: 2020, month: 2, day: 29)])
    }

    @Test func february28InCommonYearAlsoMatchesFebruary29() {
        let reference = CalendarDay(year: 2025, month: 2, day: 28)
        #expect(calendar.matchingDays(for: reference, in: 2024) == [
            CalendarDay(year: 2024, month: 2, day: 28),
            CalendarDay(year: 2024, month: 2, day: 29),
        ])
        #expect(calendar.matchingDays(for: reference, in: 2023) == [CalendarDay(year: 2023, month: 2, day: 28)])
    }

    @Test func february28InLeapYearMatchesOnlyFebruary28() {
        let reference = CalendarDay(year: 2028, month: 2, day: 28)
        #expect(calendar.matchingDays(for: reference, in: 2024) == [CalendarDay(year: 2024, month: 2, day: 28)])
    }

    @Test func intervalCoversWholeDays() {
        let reference = CalendarDay(year: 2025, month: 2, day: 28)
        let interval = calendar.interval(for: reference, in: 2024)
        #expect(calendar.day(of: interval.start) == CalendarDay(year: 2024, month: 2, day: 28))
        #expect(calendar.day(of: interval.end) == CalendarDay(year: 2024, month: 3, day: 1))
        #expect(interval.duration == 2 * 24 * 3600)
    }

    @Test func intervalOnDaylightSavingChangeIsShorter() {
        // Germany switched to summer time on 31 March 2024.
        let changeDay = calendar.interval(for: CalendarDay(year: 2026, month: 3, day: 31), in: 2024)
        #expect(changeDay.duration == 23 * 3600)
        let dayBefore = calendar.interval(for: CalendarDay(year: 2026, month: 3, day: 30), in: 2024)
        #expect(dayBefore.duration == 24 * 3600)
    }

    @Test func dayAfterCrossesYear() {
        #expect(calendar.dayAfter(CalendarDay(year: 2025, month: 12, day: 31)) == CalendarDay(year: 2026, month: 1, day: 1))
        #expect(calendar.dayAfter(CalendarDay(year: 2024, month: 2, day: 28)) == CalendarDay(year: 2024, month: 2, day: 29))
    }

    @Test func candidateYearsStopAt1980() {
        let years = calendar.candidateYears(before: 2026)
        #expect(years.first == 2025)
        #expect(years.last == 1980)
        #expect(calendar.candidateYears(before: 1980).isEmpty)
    }

    @Test func packedValueRoundTrips() {
        let day = CalendarDay(year: 2024, month: 2, day: 29)
        #expect(CalendarDay(packedValue: day.packedValue) == day)
        #expect(CalendarDay(packedValue: 0) == nil)
    }
}
