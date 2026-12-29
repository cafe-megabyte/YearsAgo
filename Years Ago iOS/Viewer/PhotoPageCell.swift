import AVFoundation
import Photos
import PhotosUI
import UIKit

/// A full-screen photo or Live Photo that zooms with pinch and double tap. HDR photos are shown in HDR.
final class PhotoPageCell: UICollectionViewCell, UIScrollViewDelegate, PHLivePhotoViewDelegate {
    /// The brightest highlights to ask for, relative to SDR white. The image view reduces them to what the
    /// display can show at the moment.
    private static let hdrHeadroom: CGFloat = 8

    private let scrollView = UIScrollView()
    /// Holds both views below and is what zooms.
    private let pictureView = UIView()
    /// Lies over `livePhotoView`, which shows its still image only in SDR (iOS 27.3), and hides while that plays.
    private let imageView = UIImageView()
    private let livePhotoView = PHLivePhotoView()
    private let spinner = UIActivityIndicatorView(style: .medium)

    private var assetIdentifier: String?
    private var requestIDs: [PHImageRequestID] = []
    private var aspectSize = CGSize(width: 1, height: 1)
    private var laidOutSize = CGSize.zero

    /// Also `true` during a pinch.
    var isZoomed: Bool { scrollView.isZooming || scrollView.zoomScale > scrollView.minimumZoomScale + 0.01 }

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
        imageView.preferredImageDynamicRange = .high
        livePhotoView.contentMode = .scaleAspectFit
        livePhotoView.delegate = self
        for view in [livePhotoView, imageView] as [UIView] {
            view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            pictureView.addSubview(view)
        }
        scrollView.addSubview(pictureView)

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
        let isLivePhoto = asset.mediaSubtypes.contains(.photoLive)
        imageView.image = nil
        imageView.alpha = 1
        livePhotoView.livePhoto = nil
        livePhotoView.isHidden = !isLivePhoto
        accessibilityLabel = asset.creationDate.map(DateText.assetTime)
        spinner.startAnimating()
        resetZoom()

        let identifier = asset.localIdentifier
        let options = PHImageRequestOptions()
        options.isNetworkAccessAllowed = true
        options.deliveryMode = .opportunistic
        options.preferHDR = true
        options.targetHDRHeadroom = Self.hdrHeadroom
        requestIDs.append(imageManager.requestImage(for: asset, targetSize: targetSize, contentMode: .aspectFit, options: options) { [weak self] image, _ in
            let result = UncheckedSendable(value: image)
            Task { @MainActor in
                guard let self, self.assetIdentifier == identifier, let image = result.value else { return }
                self.imageView.image = image
                self.spinner.stopAnimating()
            }
        })

        guard isLivePhoto else { return }
        let liveOptions = PHLivePhotoRequestOptions()
        liveOptions.isNetworkAccessAllowed = true
        liveOptions.deliveryMode = .opportunistic
        requestIDs.append(imageManager.requestLivePhoto(for: asset, targetSize: targetSize, contentMode: .aspectFit, options: liveOptions) { [weak self] livePhoto, _ in
            let result = UncheckedSendable(value: livePhoto)
            Task { @MainActor in
                guard let self, self.assetIdentifier == identifier, let livePhoto = result.value else { return }
                self.livePhotoView.livePhoto = livePhoto
                self.spinner.stopAnimating()
            }
        })
    }

    func cancelRequest(imageManager: PHImageManager) {
        requestIDs.forEach(imageManager.cancelImageRequest)
        requestIDs = []
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        assetIdentifier = nil
        imageView.image = nil
        livePhotoView.livePhoto = nil
        livePhotoView.stopPlayback()
    }

    // MARK: PHLivePhotoViewDelegate

    func livePhotoView(_ livePhotoView: PHLivePhotoView, willBeginPlaybackWith playbackStyle: PHLivePhotoViewPlaybackStyle) {
        UIView.animate(withDuration: 0.2) { self.imageView.alpha = 0 }
    }

    func livePhotoView(_ livePhotoView: PHLivePhotoView, didEndPlaybackWith playbackStyle: PHLivePhotoViewPlaybackStyle) {
        UIView.animate(withDuration: 0.2) { self.imageView.alpha = 1 }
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
        pictureView.frame = CGRect(origin: .zero, size: fitted)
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
        let center = pictureView.convert(point, from: self)
        let size = CGSize(width: scrollView.bounds.width / scale, height: scrollView.bounds.height / scale)
        scrollView.zoom(to: CGRect(x: center.x - size.width / 2, y: center.y - size.height / 2, width: size.width, height: size.height), animated: true)
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        pictureView
    }

    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        centerContent()
    }
}
