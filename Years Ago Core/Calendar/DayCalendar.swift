import Foundation

/// Calendar rules of the app: which days in earlier years match a reference day,
/// and how calendar days map to points in time.
///
/// The app always counts years in the Gregorian calendar, in the device's current time zone.
public struct DayCalendar: Sendable {
    /// Nothing taken before this year is ever shown.
    public static let earliestYear = 1980

    public let calendar: Calendar

    public init(timeZone: TimeZone = .current) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        self.calendar = calendar
    }

    // MARK: Conversions

    /// The calendar day that contains `date`.
    public func day(of date: Date) -> CalendarDay {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return CalendarDay(year: components.year!, month: components.month!, day: components.day!)
    }

    /// The first moment of `day`.
    public func startOfDay(_ day: CalendarDay) -> Date {
        // Noon always exists, even on days whose midnight is skipped by a time change.
        let noon = calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: 12))!
        return calendar.startOfDay(for: noon)
    }

    /// The day after `day`.
    public func dayAfter(_ day: CalendarDay) -> CalendarDay {
        let next = calendar.date(byAdding: .day, value: 1, to: startOfDay(day).addingTimeInterval(12 * 3600))!
        return self.day(of: next)
    }

    /// A date at the given minute of `day`, in this calendar's time zone.
    public func date(_ day: CalendarDay, minuteOfDay: Int) -> Date {
        calendar.date(from: DateComponents(
            year: day.year, month: day.month, day: day.day,
            hour: minuteOfDay / 60, minute: minuteOfDay % 60
        ))!
    }

    // MARK: Rules

    public static func isLeapYear(_ year: Int) -> Bool {
        (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
    }

    /// The days in `year` that match `reference`, in ascending order.
    ///
    /// - February 29 as reference matches February 28 in years without one.
    /// - February 28 as reference in a non-leap reference year also matches February 29 in leap years.
    public func matchingDays(for reference: CalendarDay, in year: Int) -> [CalendarDay] {
        let isLeap = Self.isLeapYear(year)
        switch (reference.month, reference.day) {
        case (2, 29):
            return [CalendarDay(year: year, month: 2, day: isLeap ? 29 : 28)]
        case (2, 28) where !Self.isLeapYear(reference.year) && isLeap:
            return [CalendarDay(year: year, month: 2, day: 28), CalendarDay(year: year, month: 2, day: 29)]
        default:
            return [CalendarDay(year: year, month: reference.month, day: reference.day)]
        }
    }

    /// The time span in `year` that matches `reference`: from the start of the first
    /// matching day to the start of the day after the last one.
    public func interval(for reference: CalendarDay, in year: Int) -> DateInterval {
        let days = matchingDays(for: reference, in: year)
        let start = startOfDay(days.first!)
        let end = startOfDay(dayAfter(days.last!))
        return DateInterval(start: start, end: end)
    }

    /// The years before the reference year that can be listed, newest first.
    public func candidateYears(before referenceYear: Int) -> [Int] {
        guard referenceYear - 1 >= Self.earliestYear else { return [] }
        return Array((Self.earliestYear...(referenceYear - 1)).reversed())
    }
}
