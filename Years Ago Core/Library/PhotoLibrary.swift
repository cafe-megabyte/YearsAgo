import Foundation
import Photos

/// The app's access to the photo library.
public enum LibraryAccess: Sendable, Equatable {
    case notDetermined
    case denied
    case restricted
    /// Only photos the user selected are visible.
    case limited
    case full

    init(_ status: PHAuthorizationStatus) {
        switch status {
        case .notDetermined: self = .notDetermined
        case .restricted: self = .restricted
        case .denied: self = .denied
        case .limited: self = .limited
        case .authorized: self = .full
        @unknown default: self = .denied
        }
    }

    /// Whether the app can read assets.
    public var canRead: Bool { self == .limited || self == .full }
}

/// Queries against the system photo library. All functions are safe to call from any thread.
public enum PhotoLibrary {
    public static var access: LibraryAccess {
        LibraryAccess(PHPhotoLibrary.authorizationStatus(for: .readWrite))
    }

    public static func requestAccess() async -> LibraryAccess {
        LibraryAccess(await PHPhotoLibrary.requestAuthorization(for: .readWrite))
    }

    /// Fetch options for the app's selection of assets: everything in the system library
    /// (including the iCloud Shared Library), but no shared albums and only the representative
    /// photo of a burst. Assets are sorted ascending by creation date.
    public static func fetchOptions(includeHidden: Bool, interval: DateInterval?) -> PHFetchOptions {
        let options = PHFetchOptions()
        options.includeHiddenAssets = includeHidden
        options.includeAllBurstAssets = false
        options.includeAssetSourceTypes = [.typeUserLibrary, .typeiTunesSynced]
        if let interval {
            options.predicate = NSPredicate(
                format: "creationDate >= %@ AND creationDate < %@",
                interval.start as NSDate, interval.end as NSDate
            )
        }
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
        return options
    }

    /// The photos and videos of `year` that match `reference`, sorted ascending by creation date.
    public static func assets(
        in year: Int,
        matching reference: CalendarDay,
        calendar: DayCalendar,
        includeHidden: Bool
    ) -> PHFetchResult<PHAsset> {
        let interval = calendar.interval(for: reference, in: year)
        return PHAsset.fetchAssets(with: fetchOptions(includeHidden: includeHidden, interval: interval))
    }

    /// Counts per earlier year for `reference`. Years without photos or videos are omitted.
    ///
    /// Reads only counts; no asset is loaded. Call it off the main thread.
    public static func countsByYear(
        matching reference: CalendarDay,
        calendar: DayCalendar,
        includeHidden: Bool
    ) -> [Int: MediaCounts] {
        var result: [Int: MediaCounts] = [:]
        for year in calendar.candidateYears(before: reference.year) {
            let assets = self.assets(in: year, matching: reference, calendar: calendar, includeHidden: includeHidden)
            let counts = MediaCounts(
                photos: assets.countOfAssets(with: .image),
                videos: assets.countOfAssets(with: .video)
            )
            if !counts.isEmpty {
                result[year] = counts
            }
        }
        return result
    }
}
