import Foundation

/// A row of the year list.
public enum YearRow: Hashable, Sendable {
    /// A year with photos or videos on the matching day.
    case hit(YearSummary)
    /// A year without any.
    case empty(year: Int)

    public var year: Int {
        switch self {
        case .hit(let summary): summary.year
        case .empty(let year): year
        }
    }
}

/// Decides which years the list shows.
public enum YearListLayout {
    /// The rows of the year list, newest year first.
    ///
    /// Every year from `referenceYear − 1` down to the oldest year with a hit is listed.
    /// Below that, empty years fill `availableHeight`, but only as many as fit without
    /// making the list taller than `availableHeight`. No year before
    /// ``DayCalendar/earliestYear`` is listed.
    ///
    /// - Parameters:
    ///   - referenceYear: The year of the reference day. It is never listed itself.
    ///   - counts: Counts per year. Years that are missing or empty count as empty years.
    ///   - availableHeight: The height the list may fill without scrolling. Zero or less adds no filler.
    ///   - hitRowHeight: The height of a row for a year with hits.
    ///   - emptyRowHeight: The height of a row for an empty year.
    public static func rows(
        referenceYear: Int,
        counts: [Int: MediaCounts],
        availableHeight: Double,
        hitRowHeight: Double,
        emptyRowHeight: Double,
        earliestYear: Int = DayCalendar.earliestYear
    ) -> [YearRow] {
        let newestYear = referenceYear - 1
        guard newestYear >= earliestYear else { return [] }

        let hitYears = counts.filter { $0.key >= earliestYear && $0.key <= newestYear && !$0.value.isEmpty }.keys
        let oldestHitYear = hitYears.min()

        var rows: [YearRow] = []
        var usedHeight = 0.0
        var year = newestYear

        // Every year down to the oldest hit.
        if let oldestHitYear {
            while year >= oldestHitYear {
                if let yearCounts = counts[year], !yearCounts.isEmpty {
                    rows.append(.hit(YearSummary(year: year, counts: yearCounts, yearsAgo: referenceYear - year)))
                    usedHeight += hitRowHeight
                } else {
                    rows.append(.empty(year: year))
                    usedHeight += emptyRowHeight
                }
                year -= 1
            }
        }

        // Empty years fill the rest of the visible height.
        if emptyRowHeight > 0 {
            while year >= earliestYear, usedHeight + emptyRowHeight <= availableHeight {
                rows.append(.empty(year: year))
                usedHeight += emptyRowHeight
                year -= 1
            }
        }
        return rows
    }
}
