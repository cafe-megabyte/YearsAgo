import AVFoundation
import Photos
import PhotosUI
import UIKit

/// A full-screen photo or Live Photo that zooms with pinch and double tap.
final class PhotoPageCell: UICollectionViewCell, UIScrollViewDelegate {
    private let scrollView = UIScrollView()
    private let imageView = UIImageView()
    private let livePhotoView = PHLivePhotoView()
    private let spinner = UIActivityIndicatorView(style: .medium)

    private var assetIdentifier: String?
    private var requestID: PHImageRequestID?
    private var aspectSize = CGSize(width: 1, height: 1)
    private var isLivePhoto = false
    private var laidOutSize = CGSize.zero

    /// Also `true` during a pinch.
    var isZoomed: Bool { scrollView.isZooming || scrollView.zoomScale > scrollView.minimumZoomScale + 0.01 }

    private var displayView: UIView { isLivePhoto ? livePhotoView : imageView }

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.backgroundColor = .black

        scrollView.delegate = self
        scrollView.minimumZoomScale = 1
        scrollView.maximumZoomScale = 4
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.contentInsetAdjustmentBehavior = .never
        scrollView.decelerationRate = .fast
        contentView.addSubview(scrollView)

        imageView.contentMode = .scaleAspectFit
        livePhotoView.contentMode = .scaleAspectFit
        scrollView.addSubview(imageView)
        scrollView.addSubview(livePhotoView)

        spinner.color = .white
        spinner.hidesWhenStopped = true
        contentView.addSubview(spinner)

        isAccessibilityElement = true
        accessibilityTraits = .image
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    // MARK: Content

    func configure(with asset: PHAsset, imageManager: PHImageManager, targetSize: CGSize) {
        cancelRequest(imageManager: imageManager)
        assetIdentifier = asset.localIdentifier
        aspectSize = CGSize(width: max(asset.pixelWidth, 1), height: max(asset.pixelHeight, 1))
        isLivePhoto = asset.mediaSubtypes.contains(.photoLive)
        imageView.image = nil
        livePhotoView.livePhoto = nil
        imageView.isHidden = isLivePhoto
        livePhotoView.isHidden = !isLivePhoto
        accessibilityLabel = asset.creationDate.map(DateText.assetTime)
        spinner.startAnimating()
        resetZoom()

        let identifier = asset.localIdentifier
        if isLivePhoto {
            let options = PHLivePhotoRequestOptions()
            options.isNetworkAccessAllowed = true
            options.deliveryMode = .opportunistic
            requestID = imageManager.requestLivePhoto(for: asset, targetSize: targetSize, contentMode: .aspectFit, options: options) { [weak self] livePhoto, _ in
                let result = UncheckedSendable(value: livePhoto)
                Task { @MainActor in
                    guard let self, self.assetIdentifier == identifier, let livePhoto = result.value else { return }
                    self.livePhotoView.livePhoto = livePhoto
                    self.spinner.stopAnimating()
                }
            }
        } else {
            let options = PHImageRequestOptions()
            options.isNetworkAccessAllowed = true
            options.deliveryMode = .opportunistic
            requestID = imageManager.requestImage(for: asset, targetSize: targetSize, contentMode: .aspectFit, options: options) { [weak self] image, _ in
                let result = UncheckedSendable(value: image)
                Task { @MainActor in
                    guard let self, self.assetIdentifier == identifier, let image = result.value else { return }
                    self.imageView.image = image
                    self.spinner.stopAnimating()
                }
            }
        }
    }

    func cancelRequest(imageManager: PHImageManager) {
        if let requestID {
            imageManager.cancelImageRequest(requestID)
        }
        requestID = nil
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        assetIdentifier = nil
        imageView.image = nil
        livePhotoView.livePhoto = nil
        livePhotoView.stopPlayback()
    }

    // MARK: Layout and zoom

    override func layoutSubviews() {
        super.layoutSubviews()
        scrollView.frame = contentView.bounds
        spinner.center = CGPoint(x: contentView.bounds.midX, y: contentView.bounds.midY)
        if laidOutSize != contentView.bounds.size {
            laidOutSize = contentView.bounds.size
            resetZoom()
        }
    }

    private func resetZoom() {
        scrollView.zoomScale = 1
        let bounds = contentView.bounds
        guard bounds.width > 0, bounds.height > 0 else { return }
        let fitted = AVMakeRect(aspectRatio: aspectSize, insideRect: bounds).size
        for view in [imageView, livePhotoView] as [UIView] {
            view.frame = CGRect(origin: .zero, size: fitted)
        }
        scrollView.contentSize = fitted
        centerContent()
    }

    private func centerContent() {
        let horizontal = max((scrollView.bounds.width - scrollView.contentSize.width) / 2, 0)
        let vertical = max((scrollView.bounds.height - scrollView.contentSize.height) / 2, 0)
        scrollView.contentInset = UIEdgeInsets(top: vertical, left: horizontal, bottom: vertical, right: horizontal)
    }

    /// Zooms in around `point` (in the cell's coordinates), or back out when zoomed in.
    func toggleZoom(at point: CGPoint) {
        if isZoomed {
            scrollView.setZoomScale(1, animated: true)
            return
        }
        let scale: CGFloat = 2.5
        let center = displayView.convert(point, from: self)
        let size = CGSize(width: scrollView.bounds.width / scale, height: scrollView.bounds.height / scale)
        scrollView.zoom(to: CGRect(x: center.x - size.width / 2, y: center.y - size.height / 2, width: size.width, height: size.height), animated: true)
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        displayView
    }

    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        centerContent()
    }
}
