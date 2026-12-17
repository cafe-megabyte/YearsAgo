import Foundation
import YearsAgoCore

/// Date texts of the iOS app.
enum DateText {
    /// "Thursday, 17 December", with the year when `includesYear` is set.
    static func referenceDay(_ day: CalendarDay, calendar: DayCalendar, includesYear: Bool) -> String {
        var style = Date.FormatStyle(date: .omitted, time: .omitted, calendar: calendar.calendar, timeZone: calendar.calendar.timeZone)
            .weekday(.wide).day().month(.wide)
        if includesYear {
            style = style.year()
        }
        return calendar.startOfDay(day).formatted(style)
    }

    /// "17 Dec 2023"
    static func assetDay(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated).year())
    }

    /// "14:32"
    static func assetTime(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }

    /// "0:12" for a video duration.
    static func duration(_ seconds: TimeInterval) -> String {
        Duration.seconds(seconds.rounded()).formatted(.time(pattern: seconds >= 3600 ? .hourMinuteSecond : .minuteSecond))
    }
}
