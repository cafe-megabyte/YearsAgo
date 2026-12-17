import Foundation
import Photos

/// Photo and video counts per calendar day for the whole library, built in one pass.
///
/// Notifications need counts for many future days at once; one pass over the library
/// is much cheaper than one fetch per day and year.
public struct DayIndex: Sendable {
    public private(set) var counts: [CalendarDay: MediaCounts]

    public init(counts: [CalendarDay: MediaCounts] = [:]) {
        self.counts = counts
    }

    /// Builds the index from the photo library. Call it off the main thread.
    public static func build(calendar: DayCalendar, includeHidden: Bool) -> DayIndex {
        let start = calendar.startOfDay(CalendarDay(year: DayCalendar.earliestYear, month: 1, day: 1))
        let options = PhotoLibrary.fetchOptions(
            includeHidden: includeHidden,
            interval: DateInterval(start: start, end: .distantFuture)
        )
        var counts: [CalendarDay: MediaCounts] = [:]
        PHAsset.fetchAssets(with: options).enumerateObjects { asset, _, _ in
            guard let date = asset.creationDate else { return }
            let day = calendar.day(of: date)
            switch asset.mediaType {
            case .image: counts[day, default: .zero].photos += 1
            case .video: counts[day, default: .zero].videos += 1
            default: break
            }
        }
        return DayIndex(counts: counts)
    }

    /// Counts per earlier year for `reference`, the same rules as ``PhotoLibrary/countsByYear(matching:calendar:includeHidden:)``.
    public func countsByYear(matching reference: CalendarDay, calendar: DayCalendar) -> [Int: MediaCounts] {
        var result: [Int: MediaCounts] = [:]
        for year in calendar.candidateYears(before: reference.year) {
            let yearCounts = calendar.matchingDays(for: reference, in: year)
                .reduce(MediaCounts.zero) { $0 + (counts[$1] ?? .zero) }
            if !yearCounts.isEmpty {
                result[year] = yearCounts
            }
        }
        return result
    }
}
