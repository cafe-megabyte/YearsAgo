import Photos
import UIKit
import YearsAgoCore

/// All photos and videos of one year's matching day, oldest first.
final class YearGridViewController: UIViewController, UICollectionViewDataSource, UICollectionViewDelegate, UICollectionViewDataSourcePrefetching {
    private let summary: YearSummary
    private let reference: CalendarDay
    private let calendar: DayCalendar
    private var assets: PHFetchResult<PHAsset>

    private let imageManager = PHCachingImageManager()
    private var collectionView: UICollectionView!

    private static let spacing: CGFloat = 2
    private static let minimumColumns = 4
    private static let preferredItemWidth: CGFloat = 110

    init(summary: YearSummary, reference: CalendarDay, calendar: DayCalendar, assets: PHFetchResult<PHAsset>) {
        self.summary = summary
        self.reference = reference
        self.calendar = calendar
        self.assets = assets
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        title = String(summary.year)
        navigationItem.largeTitleDisplayMode = .never
        updateSubtitle()

        collectionView = UICollectionView(frame: view.bounds, collectionViewLayout: Self.makeLayout())
        collectionView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        collectionView.backgroundColor = .systemBackground
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.prefetchDataSource = self
        collectionView.register(ThumbnailCell.self, forCellWithReuseIdentifier: "thumbnail")
        view.addSubview(collectionView)

        NotificationCenter.default.addObserver(self, selector: #selector(libraryDidChange), name: LibraryObserver.didChangeNotification, object: nil)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setToolbarHidden(true, animated: animated)
    }

    private func updateSubtitle() {
        let counts = MediaCounts(photos: assets.countOfAssets(with: .image), videos: assets.countOfAssets(with: .video))
        navigationItem.subtitle = "\(CountText.yearsAgo(summary.yearsAgo)) · \(CountText.summary(counts))"
    }

    // MARK: Layout

    /// Square items; the column count follows the available width, so it adapts when the scene resizes.
    private static func makeLayout() -> UICollectionViewCompositionalLayout {
        UICollectionViewCompositionalLayout { _, environment in
            let width = environment.container.effectiveContentSize.width
            let columns = max(minimumColumns, Int(width / preferredItemWidth))
            let fraction = 1 / CGFloat(columns)
            let item = NSCollectionLayoutItem(layoutSize: NSCollectionLayoutSize(
                widthDimension: .fractionalWidth(fraction), heightDimension: .fractionalWidth(fraction)
            ))
            let group = NSCollectionLayoutGroup.horizontal(
                layoutSize: NSCollectionLayoutSize(widthDimension: .fractionalWidth(1), heightDimension: .fractionalWidth(fraction)),
                repeatingSubitem: item, count: columns
            )
            group.interItemSpacing = .fixed(spacing)
            let section = NSCollectionLayoutSection(group: group)
            section.interGroupSpacing = spacing
            return section
        }
    }

    private var thumbnailSize: CGSize {
        let width = collectionView.bounds.width
        let columns = max(Self.minimumColumns, Int(width / Self.preferredItemWidth))
        let side = (width / CGFloat(columns)) * traitCollection.displayScale
        return CGSize(width: side, height: side)
    }

    // MARK: UICollectionViewDataSource

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        assets.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "thumbnail", for: indexPath) as! ThumbnailCell
        let asset = assets[indexPath.item]
        cell.configure(with: asset)

        let options = PHImageRequestOptions()
        options.isNetworkAccessAllowed = true
        options.deliveryMode = .opportunistic
        let identifier = asset.localIdentifier
        imageManager.requestImage(for: asset, targetSize: thumbnailSize, contentMode: .aspectFill, options: options) { [weak cell] image, _ in
            MainActor.assumeIsolated {
                guard let cell, cell.assetIdentifier == identifier else { return }
                cell.imageView.image = image
            }
        }
        return cell
    }

    // MARK: UICollectionViewDataSourcePrefetching

    func collectionView(_ collectionView: UICollectionView, prefetchItemsAt indexPaths: [IndexPath]) {
        imageManager.startCachingImages(for: indexPaths.map { assets[$0.item] }, targetSize: thumbnailSize, contentMode: .aspectFill, options: nil)
    }

    func collectionView(_ collectionView: UICollectionView, cancelPrefetchingForItemsAt indexPaths: [IndexPath]) {
        let valid = indexPaths.filter { $0.item < assets.count }
        imageManager.stopCachingImages(for: valid.map { assets[$0.item] }, targetSize: thumbnailSize, contentMode: .aspectFill, options: nil)
    }

    // MARK: UICollectionViewDelegate

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: false)
        let viewer = MediaViewerController(assets: assets, startIndex: indexPath.item) { [summary, reference, calendar] in
            PhotoLibrary.assets(in: summary.year, matching: reference, calendar: calendar, includeHidden: AppSettings.shared.showsHiddenAssets)
        }
        viewer.present(from: self) { [weak self] index in
            guard let self, index < self.collectionView.numberOfItems(inSection: 0) else { return nil }
            let indexPath = IndexPath(item: index, section: 0)
            if self.collectionView.cellForItem(at: indexPath) == nil {
                self.collectionView.scrollToItem(at: indexPath, at: .centeredVertically, animated: false)
                self.collectionView.layoutIfNeeded()
            }
            return self.collectionView.cellForItem(at: indexPath)
        }
    }

    // MARK: Library changes

    @objc private func libraryDidChange() {
        assets = PhotoLibrary.assets(
            in: summary.year, matching: reference, calendar: calendar,
            includeHidden: AppSettings.shared.showsHiddenAssets
        )
        guard assets.count > 0 else {
            navigationController?.popToRootViewController(animated: true)
            return
        }
        imageManager.stopCachingImagesForAllAssets()
        collectionView.reloadData()
        updateSubtitle()
    }
}
