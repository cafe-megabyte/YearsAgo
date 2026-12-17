import UIKit
import YearsAgoCore

/// A year with photos or videos: 🎯, year, and the two counts in aligned columns ("12 🖼️   2 🎥").
final class HitYearCell: UICollectionViewListCell {
    private let marker = UILabel()
    private let yearLabel = UILabel()
    private let photosLabel = UILabel()
    private let photosSymbol = UILabel()
    private let videosLabel = UILabel()
    private let videosSymbol = UILabel()

    private var heightConstraint: NSLayoutConstraint!
    private var markerWidthConstraint: NSLayoutConstraint!
    private var markerSpacingConstraint: NSLayoutConstraint!
    private var numberWidthConstraints: [NSLayoutConstraint] = []
    private var symbolWidthConstraints: [NSLayoutConstraint] = []
    private var symbolSpacingConstraints: [NSLayoutConstraint] = []
    private var columnSpacingConstraint: NSLayoutConstraint!

    override init(frame: CGRect) {
        super.init(frame: frame)

        marker.text = YearRowMetrics.hitMarker
        marker.textAlignment = .center
        for label in [marker, yearLabel, photosLabel, photosSymbol, videosLabel, videosSymbol] {
            label.adjustsFontForContentSizeCategory = false
            label.textColor = .label
            label.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview(label)
        }
        photosLabel.textAlignment = .right
        videosLabel.textAlignment = .right
        photosSymbol.text = YearRowMetrics.photoSymbol
        videosSymbol.text = YearRowMetrics.videoSymbol

        let margins = contentView.layoutMarginsGuide
        heightConstraint = contentView.heightAnchor.constraint(equalToConstant: 44)
        heightConstraint.priority = .required - 1
        markerWidthConstraint = marker.widthAnchor.constraint(equalToConstant: 22)
        markerSpacingConstraint = yearLabel.leadingAnchor.constraint(equalTo: marker.trailingAnchor, constant: 8)
        numberWidthConstraints = [
            photosLabel.widthAnchor.constraint(equalToConstant: 40),
            videosLabel.widthAnchor.constraint(equalToConstant: 40),
        ]
        symbolWidthConstraints = [
            photosSymbol.widthAnchor.constraint(equalToConstant: 22),
            videosSymbol.widthAnchor.constraint(equalToConstant: 22),
        ]
        symbolSpacingConstraints = [
            photosSymbol.leadingAnchor.constraint(equalTo: photosLabel.trailingAnchor, constant: 4),
            videosSymbol.leadingAnchor.constraint(equalTo: videosLabel.trailingAnchor, constant: 4),
        ]
        columnSpacingConstraint = videosLabel.leadingAnchor.constraint(equalTo: photosSymbol.trailingAnchor, constant: 8)

        var constraints = numberWidthConstraints + symbolWidthConstraints + symbolSpacingConstraints
        constraints += [
            heightConstraint,
            markerWidthConstraint,
            markerSpacingConstraint,
            columnSpacingConstraint,
            marker.leadingAnchor.constraint(equalTo: margins.leadingAnchor),
            photosLabel.leadingAnchor.constraint(greaterThanOrEqualTo: yearLabel.trailingAnchor, constant: 8),
            videosSymbol.trailingAnchor.constraint(equalTo: margins.trailingAnchor),
            separatorLayoutGuide.leadingAnchor.constraint(equalTo: yearLabel.leadingAnchor),
        ]
        constraints += [marker, yearLabel, photosLabel, photosSymbol, videosLabel, videosSymbol].map {
            $0.centerYAnchor.constraint(equalTo: contentView.centerYAnchor)
        }
        NSLayoutConstraint.activate(constraints)

        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func configure(with summary: YearSummary, metrics: YearRowMetrics) {
        heightConstraint.constant = metrics.hitRowHeight
        markerWidthConstraint.constant = metrics.markerWidth
        markerSpacingConstraint.constant = metrics.markerSpacing
        numberWidthConstraints.forEach { $0.constant = metrics.countNumberWidth }
        symbolWidthConstraints.forEach { $0.constant = metrics.countSymbolWidth }
        symbolSpacingConstraints.forEach { $0.constant = metrics.countSymbolSpacing }
        columnSpacingConstraint.constant = metrics.countColumnSpacing

        marker.font = metrics.yearFont
        yearLabel.font = metrics.yearFont
        yearLabel.text = String(summary.year)
        // A zero count leaves its column empty.
        for (label, symbol, count) in [(photosLabel, photosSymbol, summary.counts.photos), (videosLabel, videosSymbol, summary.counts.videos)] {
            label.font = metrics.countFont
            symbol.font = metrics.countFont
            label.text = count > 0 ? String(count) : nil
            symbol.isHidden = count == 0
        }

        accessibilityLabel = String(summary.year)
        accessibilityValue = CountText.summary(summary.counts)
    }
}

/// A year without photos or videos: a compact, muted row.
final class EmptyYearCell: UICollectionViewListCell {
    private let yearLabel = UILabel()
    private var heightConstraint: NSLayoutConstraint!
    private var leadingConstraint: NSLayoutConstraint!

    override init(frame: CGRect) {
        super.init(frame: frame)
        yearLabel.textColor = .tertiaryLabel
        yearLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(yearLabel)

        heightConstraint = contentView.heightAnchor.constraint(equalToConstant: 22)
        heightConstraint.priority = .required - 1
        leadingConstraint = yearLabel.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor, constant: 18)
        NSLayoutConstraint.activate([
            heightConstraint,
            leadingConstraint,
            yearLabel.trailingAnchor.constraint(lessThanOrEqualTo: contentView.layoutMarginsGuide.trailingAnchor),
            yearLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            separatorLayoutGuide.leadingAnchor.constraint(equalTo: yearLabel.leadingAnchor),
        ])

        isAccessibilityElement = true
        accessibilityTraits = .staticText
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func configure(year: Int, metrics: YearRowMetrics) {
        heightConstraint.constant = metrics.emptyRowHeight
        leadingConstraint.constant = metrics.markerWidth + metrics.markerSpacing
        yearLabel.font = metrics.emptyYearFont
        yearLabel.text = String(year)
        accessibilityLabel = String(year)
        accessibilityValue = CountText.noMedia
    }
}
