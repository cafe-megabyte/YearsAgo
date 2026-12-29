import AVFoundation
import Photos
import UIKit

/// A full-screen video, in HDR if it was recorded that way. The viewer shows the playback controls.
final class VideoPageCell: UICollectionViewCell {
    /// Called when the video has loaded and `player` is set.
    var onPlayerLoaded: (() -> Void)?

    private let playerView = PlayerView()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private var readyObservation: NSKeyValueObservation?
    private var assetIdentifier: String?
    private var requestID: PHImageRequestID?
    /// Set by `play()`; a video that is still loading starts as soon as it is ready.
    private var wantsPlayback = false

    /// `nil` while the video is loading.
    var player: AVPlayer? { playerView.playerLayer.player }

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.backgroundColor = .black
        isAccessibilityElement = true

        playerView.playerLayer.videoGravity = .resizeAspect
        playerView.playerLayer.preferredDynamicRange = .high
        playerView.frame = contentView.bounds
        playerView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        contentView.addSubview(playerView)

        spinner.color = .white
        spinner.center = CGPoint(x: contentView.bounds.midX, y: contentView.bounds.midY)
        spinner.autoresizingMask = [.flexibleTopMargin, .flexibleBottomMargin, .flexibleLeftMargin, .flexibleRightMargin]
        contentView.addSubview(spinner)

        readyObservation = playerView.playerLayer.observe(\.isReadyForDisplay) { @Sendable [weak self] _, _ in
            Task { @MainActor in
                guard let self, self.playerView.playerLayer.isReadyForDisplay else { return }
                self.spinner.stopAnimating()
            }
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func configure(with asset: PHAsset, imageManager: PHImageManager) {
        cancelRequest(imageManager: imageManager)
        pause()
        playerView.playerLayer.player = nil
        assetIdentifier = asset.localIdentifier
        accessibilityLabel = asset.creationDate.map(DateText.assetTime)
        spinner.startAnimating()

        let options = PHVideoRequestOptions()
        options.isNetworkAccessAllowed = true
        // `.automatic` would stream videos that are only in iCloud as a smaller version (typically 720p), not the original.
        options.deliveryMode = .highQualityFormat
        let identifier = asset.localIdentifier
        requestID = imageManager.requestPlayerItem(forVideo: asset, options: options) { [weak self] item, _ in
            let result = UncheckedSendable(value: item)
            Task { @MainActor in
                guard let self, self.assetIdentifier == identifier else { return }
                guard let item = result.value else {
                    self.spinner.stopAnimating()
                    return
                }
                let player = AVPlayer(playerItem: item)
                self.playerView.playerLayer.player = player
                if self.wantsPlayback {
                    player.play()
                }
                self.onPlayerLoaded?()
            }
        }
    }

    /// Starts the video from where it is, or as soon as it has loaded. A video that has ended starts over.
    func play() {
        wantsPlayback = true
        guard let player else { return }
        if let item = player.currentItem, item.duration.isNumeric, item.currentTime() >= item.duration {
            player.seek(to: .zero)
        }
        player.play()
    }

    func pause() {
        wantsPlayback = false
        player?.pause()
    }

    func togglePlayback() {
        if player?.timeControlStatus == .paused {
            play()
        } else {
            pause()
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
        pause()
        assetIdentifier = nil
        onPlayerLoaded = nil
        playerView.playerLayer.player = nil
    }
}

/// A view that shows the picture of an `AVPlayer`.
private final class PlayerView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
}
