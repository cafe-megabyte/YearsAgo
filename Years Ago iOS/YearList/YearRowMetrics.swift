import UIKit

/// Fonts and sizes of the year list. They follow Dynamic Type, so they are derived from a trait collection.
struct YearRowMetrics: Equatable {
    /// The marks after the counts, for example "12 🖼️".
    static let photoSymbol = "\u{1F5BC}\u{FE0F}" // 🖼️ framed picture
    static let videoSymbol = "\u{1F3A5}" // 🎥 movie camera
    /// The mark in front of a year with hits.
    static let hitMarker = "\u{1F3AF}" // 🎯 direct hit

    let hitRowHeight: CGFloat
    let emptyRowHeight: CGFloat
    let yearFont: UIFont
    let emptyYearFont: UIFont
    let countFont: UIFont
    /// Width of a count, right-aligned, so the digits line up.
    let countNumberWidth: CGFloat
    /// Width of the symbol after a count, so the symbols line up.
    let countSymbolWidth: CGFloat
    /// Space between a count and its symbol.
    let countSymbolSpacing: CGFloat
    /// Space between the photo column and the video column.
    let countColumnSpacing: CGFloat
    /// Width of the hit marker; empty years are indented by it plus `markerSpacing`, so all years line up.
    let markerWidth: CGFloat
    /// Space between the hit marker and the year.
    let markerSpacing: CGFloat

    init(traitCollection: UITraitCollection) {
        let body = UIFontMetrics(forTextStyle: .body)
        let title3 = UIFontMetrics(forTextStyle: .title3)
        let footnote = UIFontMetrics(forTextStyle: .footnote)

        yearFont = title3.scaledFont(for: .systemFont(ofSize: 20, weight: .medium), compatibleWith: traitCollection)
        emptyYearFont = footnote.scaledFont(for: .systemFont(ofSize: 13), compatibleWith: traitCollection)
        countFont = title3.scaledFont(for: .monospacedDigitSystemFont(ofSize: 20, weight: .regular), compatibleWith: traitCollection)

        hitRowHeight = title3.scaledValue(for: 48, compatibleWith: traitCollection).rounded()
        emptyRowHeight = footnote.scaledValue(for: 22, compatibleWith: traitCollection).rounded()
        markerSpacing = body.scaledValue(for: 8, compatibleWith: traitCollection).rounded()

        // Wide enough for four digits.
        countNumberWidth = ceil(Self.width(of: "8888", font: countFont))
        countSymbolWidth = ceil(max(Self.width(of: Self.photoSymbol, font: countFont), Self.width(of: Self.videoSymbol, font: countFont)))
        countSymbolSpacing = body.scaledValue(for: 4, compatibleWith: traitCollection).rounded()
        countColumnSpacing = body.scaledValue(for: 8, compatibleWith: traitCollection).rounded()
        markerWidth = ceil(Self.width(of: Self.hitMarker, font: yearFont))
    }

    private static func width(of text: String, font: UIFont) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: font]).width
    }
}
