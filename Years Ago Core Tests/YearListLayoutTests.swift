import Testing
@testable import YearsAgoCore

@Suite("Year list layout")
struct YearListLayoutTests {
    let hit = 44.0
    let empty = 22.0

    private func rows(_ counts: [Int: MediaCounts], height: Double, reference: Int = 2026) -> [YearRow] {
        YearListLayout.rows(referenceYear: reference, counts: counts, availableHeight: height, hitRowHeight: hit, emptyRowHeight: empty)
    }

    @Test func listsEveryYearDownToOldestHit() {
        let result = rows([2025: MediaCounts(photos: 1), 2020: MediaCounts(videos: 2)], height: 0)
        #expect(result.map(\.year) == [2025, 2024, 2023, 2022, 2021, 2020])
        #expect(result.first == .hit(YearSummary(year: 2025, counts: MediaCounts(photos: 1), yearsAgo: 1)))
        #expect(result[1] == .empty(year: 2024))
        #expect(result.last == .hit(YearSummary(year: 2020, counts: MediaCounts(videos: 2), yearsAgo: 6)))
    }

    @Test func fillsAvailableHeightWithEmptyYears() {
        // 1 hit row (44) + 4 empty rows (88) = 132; room for 2 more empty rows in 180.
        let result = rows([2021: MediaCounts(photos: 1)], height: 180)
        #expect(result.map(\.year) == [2025, 2024, 2023, 2022, 2021, 2020, 2019])
    }

    @Test func neverExceedsAvailableHeightWithFiller() {
        let result = rows([:], height: 100)
        #expect(result.count == 4)
        #expect(result.allSatisfy { if case .empty = $0 { true } else { false } })
    }

    @Test func addsNoFillerWhenHitsAlreadyOverflow() {
        let result = rows([2025: MediaCounts(photos: 1), 1990: MediaCounts(photos: 1)], height: 300)
        #expect(result.map(\.year) == Array((1990...2025).reversed()))
    }

    @Test func stopsAt1980() {
        let result = rows([:], height: 10_000)
        #expect(result.last?.year == 1980)
        #expect(result.count == 46)
    }

    @Test func ignoresCountsOutsideRange() {
        let result = rows([1979: MediaCounts(photos: 5), 2026: MediaCounts(photos: 3)], height: 0)
        #expect(result.isEmpty)
    }

    @Test func emptyCountsAreEmptyYears() {
        let result = rows([2024: .zero], height: 0)
        #expect(result.isEmpty)
    }

    @Test func yearsAgoIsRelativeToReferenceYear() {
        let result = rows([2012: MediaCounts(photos: 1)], height: 0, reference: 2020)
        #expect(result.last == .hit(YearSummary(year: 2012, counts: MediaCounts(photos: 1), yearsAgo: 8)))
    }

    @Test func referenceYearBefore1981ListsNothing() {
        #expect(rows([:], height: 1000, reference: 1980).isEmpty)
    }
}
