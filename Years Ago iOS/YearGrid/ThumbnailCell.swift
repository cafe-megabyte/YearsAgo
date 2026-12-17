import Photos
import UIKit

/// A square thumbnail; videos show their duration.
final class ThumbnailCell: UICollectionViewCell {
    let imageView = UIImageView()
    private let durationLabel = UILabel()

    /// The asset the cell currently shows, to ignore late image results for reused cells.
    var assetIdentifier: String?
    var requestID: PHImageRequestID?

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.backgroundColor = .secondarySystemFill
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(imageView)

        durationLabel.font = UIFontMetrics(forTextStyle: .caption2)
            .scaledFont(for: .monospacedDigitSystemFont(ofSize: 11, weight: .semibold))
        durationLabel.adjustsFontForContentSizeCategory = true
        durationLabel.textColor = .white
        durationLabel.layer.shadowColor = UIColor.black.cgColor
        durationLabel.layer.shadowOpacity = 0.6
        durationLabel.layer.shadowRadius = 2
        durationLabel.layer.shadowOffset = .zero
        durationLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(durationLabel)

        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: contentView.topAnchor),
            imageView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            imageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            durationLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -4),
            durationLabel.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -3),
        ])
        isAccessibilityElement = true
        accessibilityTraits = [.button, .image]
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func configure(with asset: PHAsset) {
        assetIdentifier = asset.localIdentifier
        imageView.image = nil
        durationLabel.text = asset.mediaType == .video ? DateText.duration(asset.duration) : nil

        let kind = asset.mediaType == .video
            ? String(localized: "Video", comment: "Accessibility: the item is a video")
            : String(localized: "Photo", comment: "Accessibility: the item is a photo")
        accessibilityLabel = asset.creationDate.map { "\(kind), \(DateText.assetTime($0))" } ?? kind
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        assetIdentifier = nil
        imageView.image = nil
    }
}
