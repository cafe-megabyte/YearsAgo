import Photos
import UIKit
import YearsAgoCore

/// The main screen: one row per earlier year, newest first.
final class YearListViewController: UIViewController, UICollectionViewDelegate {
    private enum Content {
        case loading
        case noAccess(LibraryAccess)
        case years(reference: CalendarDay, calendar: DayCalendar, counts: [Int: MediaCounts])
    }

    private let settings = AppSettings.shared
    private var content = Content.loading
    private var metrics = YearRowMetrics(traitCollection: .current)

    private var collectionView: UICollectionView!
    private var dataSource: UICollectionViewDiffableDataSource<Int, YearRow>!
    private var appliedRows: [YearRow] = []
    private var appliedMetrics: YearRowMetrics?
    /// The top inset with the large title expanded, for the view size it was measured at.
    private var expandedTopInset: (size: CGSize, inset: CGFloat) = (.zero, 0)
    private var reloadTask: Task<Void, Never>?
    /// The day whose photos were opened from the list; `nil` while the list itself is shown.
    private var openedReference: CalendarDay?

    // MARK: Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        title = String(localized: "Years Ago", comment: "App name and title of the year list")
        navigationItem.largeTitleDisplayMode = .always
        navigationItem.backButtonDisplayMode = .minimal
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: String(localized: "Settings", comment: "Button that opens the settings"),
            image: UIImage(systemName: "gearshape"),
            primaryAction: UIAction { [weak self] _ in self?.showSettings() }
        )

        configureCollectionView()
        metrics = YearRowMetrics(traitCollection: traitCollection)
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (self: Self, _) in
            self.metrics = YearRowMetrics(traitCollection: self.traitCollection)
            self.updateRows(force: true)
        }

        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(reload), name: AppSettings.didChangeNotification, object: nil)
        center.addObserver(self, selector: #selector(reload), name: UIApplication.significantTimeChangeNotification, object: nil)
        center.addObserver(self, selector: #selector(reload), name: UIScene.willEnterForegroundNotification, object: nil)
        center.addObserver(self, selector: #selector(reload), name: LibraryObserver.didChangeNotification, object: nil)

        reload()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        updateToolbar(animated: animated)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        openedReference = nil
    }

    /// Whether photos of a day are open that is no longer the reference day, for example after midnight.
    var isShowingOutdatedDay: Bool {
        guard let openedReference else { return false }
        return openedReference != settings.referenceDay(today: DayCalendar().day(of: .now))
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateRows(force: false)
    }

    // MARK: Collection view

    private func configureCollectionView() {
        var configuration = UICollectionLayoutListConfiguration(appearance: .plain)
        configuration.showsSeparators = true
        configuration.backgroundColor = .systemBackground
        let layout = UICollectionViewCompositionalLayout.list(using: configuration)

        collectionView = UICollectionView(frame: view.bounds, collectionViewLayout: layout)
        collectionView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        // Collapsing the large title can make the rows fit. Without bouncing, the list could then
        // not be pulled down again. `updateRows` turns scrolling off when it isn't needed.
        collectionView.alwaysBounceVertical = true
        collectionView.delegate = self
        view.addSubview(collectionView)

        let hitRegistration = UICollectionView.CellRegistration<HitYearCell, YearSummary> { [unowned self] cell, _, summary in
            cell.configure(with: summary, metrics: metrics)
        }
        let emptyRegistration = UICollectionView.CellRegistration<EmptyYearCell, Int> { [unowned self] cell, _, year in
            cell.configure(year: year, metrics: metrics)
        }
        dataSource = UICollectionViewDiffableDataSource(collectionView: collectionView) { collectionView, indexPath, row in
            switch row {
            case .hit(let summary):
                collectionView.dequeueConfiguredReusableCell(using: hitRegistration, for: indexPath, item: summary)
            case .empty(let year):
                collectionView.dequeueConfiguredReusableCell(using: emptyRegistration, for: indexPath, item: year)
            }
        }
    }

    /// The height the rows may fill without the list becoming scrollable, with the large title expanded.
    private var availableHeight: CGFloat {
        collectionView.bounds.height - expandedTopInset.inset - collectionView.adjustedContentInset.bottom
    }

    private var isTitleCollapsed: Bool {
        collectionView.adjustedContentInset.top < expandedTopInset.inset - 0.5
    }

    /// The title is always expanded after a size change, so the largest inset at a size is the expanded one.
    private func measureExpandedTopInset() {
        let size = collectionView.bounds.size
        let inset = collectionView.adjustedContentInset.top
        if expandedTopInset.size != size || inset > expandedTopInset.inset {
            expandedTopInset = (size, inset)
        }
    }

    private var isScrolledToTop: Bool {
        collectionView.contentOffset.y <= -collectionView.adjustedContentInset.top + 0.5
    }

    /// Recomputes which years are listed, for example after a size change.
    ///
    /// The rows are laid out for the expanded large title and only recomputed at the top,
    /// so scrolling doesn't change them.
    private func updateRows(force: Bool) {
        guard case .years(let reference, _, let counts) = content else { return }
        let isScrolling = collectionView.isDragging || collectionView.isDecelerating
        guard force || (!isScrolling && isScrolledToTop) else { return }
        measureExpandedTopInset()

        let rows = YearListLayout.rows(
            referenceYear: reference.year,
            counts: counts,
            availableHeight: Double(availableHeight),
            hitRowHeight: Double(metrics.hitRowHeight),
            emptyRowHeight: Double(metrics.emptyRowHeight)
        )
        // Scrolling is only possible when the years down to the oldest hit don't fit,
        // or while it is needed to expand the title again.
        let contentHeight = rows.reduce(0) { height, row in
            if case .hit = row { height + metrics.hitRowHeight } else { height + metrics.emptyRowHeight }
        }
        collectionView.isScrollEnabled = contentHeight > availableHeight + 0.5 || isTitleCollapsed

        let metricsChanged = appliedMetrics != metrics
        guard rows != appliedRows || metricsChanged else { return }
        appliedRows = rows
        appliedMetrics = metrics

        var snapshot = NSDiffableDataSourceSnapshot<Int, YearRow>()
        snapshot.appendSections([0])
        snapshot.appendItems(rows)
        if metricsChanged {
            snapshot.reconfigureItems(rows)
        }
        dataSource.apply(snapshot, animatingDifferences: false)
    }

    // MARK: Loading

    @objc private func reload() {
        let access = PhotoLibrary.access
        guard access.canRead else {
            content = .noAccess(access)
            updateContent()
            return
        }
        LibraryObserver.shared.start()

        let calendar = DayCalendar()
        let reference = settings.referenceDay(today: calendar.day(of: .now))
        let includeHidden = settings.showsHiddenAssets
        // Set the title right away, so the navigation bar is laid out once with its subtitle.
        updateTitle(reference: reference, calendar: calendar)

        reloadTask?.cancel()
        reloadTask = Task {
            let counts = await Task.detached(priority: .userInitiated) {
                PhotoLibrary.countsByYear(matching: reference, calendar: calendar, includeHidden: includeHidden)
            }.value
            guard !Task.isCancelled else { return }
            content = .years(reference: reference, calendar: calendar, counts: counts)
            updateContent()
        }

        Task {
            await NotificationScheduler.shared.requestPermissionIfNeeded()
        }
    }

    private func requestAccess() {
        Task {
            _ = await PhotoLibrary.requestAccess()
            reload()
        }
    }

    // MARK: Presentation

    private func updateContent() {
        switch content {
        case .loading:
            contentUnavailableConfiguration = UIContentUnavailableConfiguration.loading()
            collectionView.isHidden = true
        case .noAccess(let access):
            contentUnavailableConfiguration = accessConfiguration(for: access)
            collectionView.isHidden = true
            navigationItem.subtitle = nil
            navigationItem.leftBarButtonItem = nil
        case .years(let reference, let calendar, _):
            contentUnavailableConfiguration = nil
            collectionView.isHidden = false
            updateTitle(reference: reference, calendar: calendar)
            updateRows(force: true)
        }
        updateToolbar(animated: false)
    }

    private func updateTitle(reference: CalendarDay, calendar: DayCalendar) {
        if settings.activeCustomDay != nil {
            let date = DateText.referenceDay(reference, calendar: calendar, includesYear: true)
            var subtitle = AttributedString(String(localized: "Custom date: \(date)", comment: "Subtitle of the year list while a custom date is set"))
            subtitle.foregroundColor = .systemOrange
            navigationItem.attributedSubtitle = subtitle
            navigationItem.largeAttributedSubtitle = subtitle
            navigationItem.leftBarButtonItem = UIBarButtonItem(
                title: String(localized: "Today", comment: "Button that turns the custom date off"),
                primaryAction: UIAction { [weak self] _ in self?.settings.usesCustomDate = false }
            )
        } else {
            let subtitle = DateText.referenceDay(reference, calendar: calendar, includesYear: false)
            navigationItem.attributedSubtitle = nil
            navigationItem.largeAttributedSubtitle = nil
            navigationItem.subtitle = subtitle
            navigationItem.largeSubtitle = subtitle
            navigationItem.leftBarButtonItem = nil
        }
    }

    /// With limited access, a toolbar explains that only the selected photos are counted.
    private func updateToolbar(animated: Bool) {
        guard let navigationController, navigationController.topViewController === self else { return }
        let isLimited: Bool
        if case .years = content { isLimited = PhotoLibrary.access == .limited } else { isLimited = false }

        if isLimited {
            let label = UILabel()
            label.text = String(localized: "Only selected photos are counted.", comment: "Toolbar text with limited photo access")
            label.font = .preferredFont(forTextStyle: .footnote)
            label.adjustsFontForContentSizeCategory = true
            label.textColor = .secondaryLabel
            let labelItem = UIBarButtonItem(customView: label)
            labelItem.hidesSharedBackground = true
            let manageItem = UIBarButtonItem(
                title: String(localized: "Manage", comment: "Button that changes the selection of accessible photos"),
                primaryAction: UIAction { [weak self] _ in
                    guard let self else { return }
                    PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: self)
                }
            )
            toolbarItems = [labelItem, .flexibleSpace(), manageItem]
        } else {
            toolbarItems = nil
        }
        navigationController.setToolbarHidden(!isLimited, animated: animated)
    }

    private func accessConfiguration(for access: LibraryAccess) -> UIContentUnavailableConfiguration {
        var configuration = UIContentUnavailableConfiguration.empty()
        configuration.image = UIImage(systemName: "photo.on.rectangle.angled")
        var button = UIButton.Configuration.borderedProminent()
        if access == .notDetermined {
            configuration.text = String(localized: "See your photos from this day", comment: "Title before photo access is granted")
            configuration.secondaryText = String(localized: "Years Ago shows the photos and videos you took on this date in earlier years.", comment: "Explanation before photo access is granted")
            button.title = String(localized: "Allow access", comment: "Button that asks for photo access")
            configuration.button = button
            configuration.buttonProperties.primaryAction = UIAction { [weak self] _ in self?.requestAccess() }
        } else {
            configuration.text = String(localized: "No access to your photos", comment: "Title when photo access was denied")
            configuration.secondaryText = String(localized: "Allow access to your photos in Settings.", comment: "Explanation when photo access was denied")
            if access == .denied {
                button.title = String(localized: "Open Settings", comment: "Button that opens the app's page in the Settings app")
                configuration.button = button
                configuration.buttonProperties.primaryAction = UIAction { _ in
                    guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                    UIApplication.shared.open(url)
                }
            }
        }
        return configuration
    }

    private func showSettings() {
        let navigationController = UINavigationController(rootViewController: SettingsViewController())
        present(navigationController, animated: true)
    }

    // MARK: UICollectionViewDelegate

    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate { updateRows(force: false) }
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        updateRows(force: false)
    }

    func collectionView(_ collectionView: UICollectionView, shouldHighlightItemAt indexPath: IndexPath) -> Bool {
        if case .hit = dataSource.itemIdentifier(for: indexPath) { true } else { false }
    }

    func collectionView(_ collectionView: UICollectionView, shouldSelectItemAt indexPath: IndexPath) -> Bool {
        self.collectionView(collectionView, shouldHighlightItemAt: indexPath)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: true)
        guard case .hit(let summary) = dataSource.itemIdentifier(for: indexPath),
              case .years(let reference, let calendar, _) = content else { return }

        let fetch = { [settings] in
            PhotoLibrary.assets(in: summary.year, matching: reference, calendar: calendar, includeHidden: settings.showsHiddenAssets)
        }
        let assets = fetch()
        switch assets.count {
        case 0:
            reload()
        case 1:
            openedReference = reference
            let viewer = MediaViewerController(assets: assets, startIndex: 0, refetch: fetch)
            viewer.present(from: self) { [weak collectionView] _ in
                collectionView?.cellForItem(at: indexPath)
            }
        default:
            openedReference = reference
            let grid = YearGridViewController(summary: summary, reference: reference, calendar: calendar, assets: assets)
            navigationController?.pushViewController(grid, animated: true)
        }
    }
}
