import AVKit
import Photos
import UIKit

/// A full-screen video with the system playback controls.
final class VideoPageCell: UICollectionViewCell {
    private let playerController = AVPlayerViewController()
    private var isAttached = false
    private var assetIdentifier: String?
    private var requestID: PHImageRequestID?
    /// Set by `play()`; a video that is still loading starts as soon as it is ready.
    private var wantsPlayback = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.backgroundColor = .black
        playerController.entersFullScreenWhenPlaybackBegins = false
        playerController.exitsFullScreenWhenPlaybackEnds = false
        playerController.allowsPictureInPicturePlayback = false
        playerController.updatesNowPlayingInfoCenter = false
        playerController.videoGravity = .resizeAspect
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// Embeds the player view controller in `parent`. Safe to call repeatedly.
    func attach(to parent: UIViewController) {
        guard !isAttached else { return }
        isAttached = true
        parent.addChild(playerController)
        playerController.view.frame = contentView.bounds
        playerController.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        playerController.view.backgroundColor = .black
        contentView.addSubview(playerController.view)
        playerController.didMove(toParent: parent)
    }

    func configure(with asset: PHAsset, imageManager: PHImageManager) {
        cancelRequest(imageManager: imageManager)
        pause()
        playerController.player = nil
        assetIdentifier = asset.localIdentifier

        let options = PHVideoRequestOptions()
        options.isNetworkAccessAllowed = true
        options.deliveryMode = .automatic
        let identifier = asset.localIdentifier
        requestID = imageManager.requestPlayerItem(forVideo: asset, options: options) { [weak self] item, _ in
            let result = UncheckedSendable(value: item)
            Task { @MainActor in
                guard let self, self.assetIdentifier == identifier, let item = result.value else { return }
                let player = AVPlayer(playerItem: item)
                self.playerController.player = player
                if self.wantsPlayback {
                    player.play()
                }
            }
        }
    }

    /// Starts the video from where it is, or as soon as it has loaded. A video that has ended starts over.
    func play() {
        wantsPlayback = true
        guard let player = playerController.player else { return }
        if let item = player.currentItem, item.duration.isNumeric, item.currentTime() >= item.duration {
            player.seek(to: .zero)
        }
        player.play()
    }

    func pause() {
        wantsPlayback = false
        playerController.player?.pause()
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
        playerController.player = nil
    }
}
