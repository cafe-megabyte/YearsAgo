import Photos
import UIKit
import YearsAgoCore

/// Pages through the photos and videos of one year's day, full screen.
final class MediaViewerController: UIViewController, UICollectionViewDataSource, UICollectionViewDelegate, UIGestureRecognizerDelegate {
    private var assets: PHFetchResult<PHAsset>
    private let refetch: () -> PHFetchResult<PHAsset>
    private var currentIndex: Int
    private let imageManager = PHImageManager.default()

    private var layout: UICollectionViewFlowLayout!
    private var collectionView: UICollectionView!
    private var shareItem: UIBarButtonItem!
    private var barsHidden = false
    private var didScrollToStart = false
    private var didAutoplayOnAppear = false

    /// - Parameter refetch: Fetches the same assets again after the library changed.
    init(assets: PHFetchResult<PHAsset>, startIndex: Int, refetch: @escaping () -> PHFetchResult<PHAsset>) {
        self.assets = assets
        self.refetch = refetch
        self.currentIndex = startIndex
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// Presents the viewer full screen with a zoom transition from the view `sourceView` returns
    /// for an index. Swiping down closes it again.
    func present(from presenter: UIViewController, sourceView: @escaping (Int) -> UIView?) {
        let navigationController = UINavigationController(rootViewController: self)
        navigationController.modalPresentationStyle = .fullScreen
        navigationController.overrideUserInterfaceStyle = .dark

        let options = UIViewController.Transition.ZoomOptions()
        options.interactiveDismissShouldBegin = { [weak self] context in
            guard let self else { return true }
            return !self.isCurrentPageZoomed && context.velocity.dy > abs(context.velocity.dx)
        }
        navigationController.preferredTransition = .zoom(options: options) { [weak self] _ in
            sourceView(self?.currentIndex ?? 0)
        }
        presenter.present(navigationController, animated: true)
    }

    // MARK: Lifecycle

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // Only when the viewer opens, so a video the user paused doesn't start again.
        guard !didAutoplayOnAppear else { return }
        didAutoplayOnAppear = true
        playCurrentVideo()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        layout.minimumLineSpacing = 0
        layout.minimumInteritemSpacing = 0
        collectionView = UICollectionView(frame: view.bounds, collectionViewLayout: layout)
        collectionView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        collectionView.backgroundColor = .black
        collectionView.isPagingEnabled = true
        collectionView.showsHorizontalScrollIndicator = false
        collectionView.contentInsetAdjustmentBehavior = .never
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.register(PhotoPageCell.self, forCellWithReuseIdentifier: "photo")
        collectionView.register(VideoPageCell.self, forCellWithReuseIdentifier: "video")
        view.addSubview(collectionView)

        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        doubleTap.delegate = self
        let singleTap = UITapGestureRecognizer(target: self, action: #selector(handleSingleTap))
        singleTap.require(toFail: doubleTap)
        singleTap.delegate = self
        collectionView.addGestureRecognizer(doubleTap)
        collectionView.addGestureRecognizer(singleTap)

        configureNavigationBar()
        updateTitle()

        NotificationCenter.default.addObserver(self, selector: #selector(libraryDidChange), name: LibraryObserver.didChangeNotification, object: nil)
    }

    private func configureNavigationBar() {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        navigationItem.standardAppearance = appearance
        navigationItem.scrollEdgeAppearance = appearance
        navigationItem.largeTitleDisplayMode = .never

        navigationItem.leftBarButtonItem = UIBarButtonItem(systemItem: .close, primaryAction: UIAction { [weak self] _ in
            self?.dismiss(animated: true)
        })
        shareItem = UIBarButtonItem(
            title: String(localized: "Share", comment: "Button that shares the current photo or video"),
            image: UIImage(systemName: "square.and.arrow.up"),
            primaryAction: UIAction { [weak self] _ in self?.shareCurrentAsset() }
        )
        navigationItem.rightBarButtonItem = shareItem
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // Pages always fill the view; after a size change (rotation, folding) stay on the same page.
        let size = collectionView.bounds.size
        guard size.width > 0, size.height > 0 else { return }
        if layout.itemSize != size {
            layout.itemSize = size
            layout.invalidateLayout()
            collectionView.layoutIfNeeded()
            scrollToCurrentPage()
        } else if !didScrollToStart {
            scrollToCurrentPage()
        }
        didScrollToStart = true
    }

    override var prefersStatusBarHidden: Bool { barsHidden }
    override var prefersHomeIndicatorAutoHidden: Bool { barsHidden }

    private func scrollToCurrentPage() {
        guard currentIndex < assets.count else { return }
        collectionView.contentOffset = CGPoint(x: CGFloat(currentIndex) * collectionView.bounds.width, y: 0)
    }

    // MARK: State

    private var currentAsset: PHAsset? {
        currentIndex < assets.count ? assets[currentIndex] : nil
    }

    private var isCurrentPageZoomed: Bool {
        let cell = collectionView.cellForItem(at: IndexPath(item: currentIndex, section: 0)) as? PhotoPageCell
        return cell?.isZoomed ?? false
    }

    private func updateTitle() {
        guard let asset = currentAsset else { return }
        let position = String(localized: "\(currentIndex + 1) of \(assets.count)", comment: "Position of the current item, for example 5 of 14")
        if let date = asset.creationDate {
            navigationItem.title = DateText.assetDay(date)
            navigationItem.subtitle = "\(DateText.assetTime(date)) · \(position)"
        } else {
            navigationItem.title = position
            navigationItem.subtitle = nil
        }
    }

    /// A video page that becomes the current page starts by itself.
    private func playCurrentVideo() {
        (collectionView.cellForItem(at: IndexPath(item: currentIndex, section: 0)) as? VideoPageCell)?.play()
    }

    private func setBarsHidden(_ hidden: Bool) {
        barsHidden = hidden
        navigationController?.setNavigationBarHidden(hidden, animated: true)
        UIView.animate(withDuration: 0.25) {
            self.setNeedsStatusBarAppearanceUpdate()
        }
        setNeedsUpdateOfHomeIndicatorAutoHidden()
    }

    // MARK: Actions

    @objc private func handleSingleTap() {
        setBarsHidden(!barsHidden)
    }

    @objc private func handleDoubleTap(_ recognizer: UITapGestureRecognizer) {
        guard let cell = collectionView.cellForItem(at: IndexPath(item: currentIndex, section: 0)) as? PhotoPageCell else { return }
        cell.toggleZoom(at: recognizer.location(in: cell))
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        // Video pages handle taps with their own playback controls.
        !(collectionView.cellForItem(at: IndexPath(item: currentIndex, section: 0)) is VideoPageCell)
    }

    private func shareCurrentAsset() {
        guard let asset = currentAsset else { return }
        shareItem.isEnabled = false
        Task {
            defer { shareItem.isEnabled = true }
            do {
                let url = try await AssetExporter.fileForSharing(asset)
                let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
                activity.popoverPresentationController?.sourceItem = shareItem
                present(activity, animated: true)
            } catch {
                let alert = UIAlertController(
                    title: String(localized: "Couldn't share this item.", comment: "Error when a photo or video can't be shared"),
                    message: nil, preferredStyle: .alert
                )
                alert.addAction(UIAlertAction(title: String(localized: "OK", comment: "Closes an alert"), style: .default))
                present(alert, animated: true)
            }
        }
    }

    @objc private func libraryDidChange() {
        let previousIdentifier = currentAsset?.localIdentifier
        assets = refetch()
        guard assets.count > 0 else {
            dismiss(animated: true)
            return
        }
        if let previousIdentifier, currentIndex < assets.count, assets[currentIndex].localIdentifier == previousIdentifier {
            updateTitle()
            return
        }
        currentIndex = min(currentIndex, assets.count - 1)
        collectionView.reloadData()
        collectionView.layoutIfNeeded()
        scrollToCurrentPage()
        updateTitle()
        playCurrentVideo()
    }

    // MARK: UICollectionViewDataSource

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        assets.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let asset = assets[indexPath.item]
        if asset.mediaType == .video {
            let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "video", for: indexPath) as! VideoPageCell
            cell.attach(to: self)
            cell.configure(with: asset, imageManager: imageManager)
            return cell
        }
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "photo", for: indexPath) as! PhotoPageCell
        let scale = traitCollection.displayScale
        let targetSize = CGSize(width: collectionView.bounds.width * scale * 2, height: collectionView.bounds.height * scale * 2)
        cell.configure(with: asset, imageManager: imageManager, targetSize: targetSize)
        return cell
    }

    // MARK: UICollectionViewDelegate

    func collectionView(_ collectionView: UICollectionView, didEndDisplaying cell: UICollectionViewCell, forItemAt indexPath: IndexPath) {
        (cell as? VideoPageCell)?.pause()
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        // Only scrolling by the user changes the page; size changes also move the offset.
        guard scrollView.isDragging || scrollView.isDecelerating, scrollView.bounds.width > 0 else { return }
        let index = Int((scrollView.contentOffset.x / scrollView.bounds.width).rounded())
        let clamped = min(max(index, 0), assets.count - 1)
        if clamped != currentIndex {
            currentIndex = clamped
            updateTitle()
        }
    }

    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate {
            playCurrentVideo()
        }
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        playCurrentVideo()
    }
}
