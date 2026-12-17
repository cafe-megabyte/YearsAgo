import Foundation

/// The number of photos and videos, counted separately.
public struct MediaCounts: Hashable, Sendable, Codable {
    public var photos: Int
    public var videos: Int

    public init(photos: Int = 0, videos: Int = 0) {
        self.photos = photos
        self.videos = videos
    }

    public static let zero = MediaCounts()

    public var total: Int { photos + videos }
    public var isEmpty: Bool { total == 0 }

    public static func + (lhs: MediaCounts, rhs: MediaCounts) -> MediaCounts {
        MediaCounts(photos: lhs.photos + rhs.photos, videos: lhs.videos + rhs.videos)
    }

    public static func += (lhs: inout MediaCounts, rhs: MediaCounts) {
        lhs = lhs + rhs
    }
}

/// One earlier year with at least one photo or video on the matching day.
public struct YearSummary: Hashable, Sendable {
    public var year: Int
    public var counts: MediaCounts
    /// Years between this year and the reference year.
    public var yearsAgo: Int

    public init(year: Int, counts: MediaCounts, yearsAgo: Int) {
        self.year = year
        self.counts = counts
        self.yearsAgo = yearsAgo
    }
}
