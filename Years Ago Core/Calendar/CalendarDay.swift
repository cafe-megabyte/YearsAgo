import Foundation

/// A day in the Gregorian calendar, independent of any time zone.
public struct CalendarDay: Hashable, Comparable, Sendable, Codable, CustomStringConvertible {
    public var year: Int
    public var month: Int
    public var day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// The day encoded as `yyyymmdd`, for compact storage.
    public var packedValue: Int { year * 10_000 + month * 100 + day }

    public init?(packedValue: Int) {
        let year = packedValue / 10_000
        let month = (packedValue / 100) % 100
        let day = packedValue % 100
        guard (1...12).contains(month), (1...31).contains(day) else { return nil }
        self.init(year: year, month: month, day: day)
    }

    public static func < (lhs: CalendarDay, rhs: CalendarDay) -> Bool {
        lhs.packedValue < rhs.packedValue
    }

    public var description: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }
}
