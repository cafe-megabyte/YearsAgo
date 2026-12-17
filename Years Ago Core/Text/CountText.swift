import Foundation

/// Localized texts shared by the apps and by notifications.
public enum CountText {
    /// "12 photos"
    public static func photos(_ count: Int) -> String {
        String(localized: "\(count) photos", bundle: #bundle, comment: "Number of photos")
    }

    /// "2 videos"
    public static func videos(_ count: Int) -> String {
        String(localized: "\(count) videos", bundle: #bundle, comment: "Number of videos")
    }

    /// "12 photos, 2 videos". Zero counts are left out.
    public static func summary(_ counts: MediaCounts) -> String {
        var parts: [String] = []
        if counts.photos > 0 { parts.append(photos(counts.photos)) }
        if counts.videos > 0 { parts.append(videos(counts.videos)) }
        if parts.isEmpty { return noMedia }
        return parts.joined(separator: ", ")
    }

    /// "No photos or videos"
    public static var noMedia: String {
        String(localized: "No photos or videos", bundle: #bundle, comment: "A year without photos or videos")
    }

    /// "3 years ago"
    public static func yearsAgo(_ years: Int) -> String {
        String(localized: "\(years) years ago", bundle: #bundle, comment: "Distance to an earlier year")
    }

    /// "1, 3 and 14 years ago"
    public static func yearsAgo(list years: [Int], locale: Locale = .current) -> String {
        guard years.count > 1 else { return yearsAgo(years.first ?? 0) }
        let formatter = ListFormatter()
        formatter.locale = locale
        let list = formatter.string(from: years.map { String($0) }) ?? years.map { String($0) }.joined(separator: ", ")
        return String(localized: "\(list) years ago", bundle: #bundle, comment: "Distances to several earlier years; the argument is a list of numbers")
    }
}
