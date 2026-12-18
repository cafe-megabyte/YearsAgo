import Foundation
import YearsAgoCore

/// Date texts of the iOS app.
enum DateText {
    /// "Thursday, 17 December" (German: "Donnerstag, den 17. Dezember"), with the year when `includesYear` is set.
    /// Weekday and date are formatted separately, so the catalog can put words between them.
    static func referenceDay(_ day: CalendarDay, calendar: DayCalendar, includesYear: Bool) -> String {
        let date = calendar.startOfDay(day)
        let base = Date.FormatStyle(date: .omitted, time: .omitted, calendar: calendar.calendar, timeZone: calendar.calendar.timeZone)
        let weekday = date.formatted(base.weekday(.wide))
        var dayStyle = base.day().month(.wide)
        if includesYear {
            dayStyle = dayStyle.year()
        }
        let dayText = date.formatted(dayStyle)
        return String(localized: "\(weekday), \(dayText)", comment: "Weekday and date, for example: Thursday, 17 December")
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
