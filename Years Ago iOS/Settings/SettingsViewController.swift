import UIKit
import YearsAgoCore

/// Reminder, custom date, hidden photos, and an explanation of which years are shown.
final class SettingsViewController: UITableViewController {
    private enum Section: Int, CaseIterable {
        case reminder, date, library, about
    }

    private enum Row {
        case reminderEnabled, reminderTime, openNotificationSettings
        case customDateEnabled, customDate
        case showsHidden
        case about
    }

    private let settings = AppSettings.shared
    private var notificationsDenied = false

    private lazy var reminderSwitch = makeSwitch(isOn: settings.reminderEnabled) { [unowned self] isOn in
        settings.reminderEnabled = isOn
        updateEnabledStates()
    }
    private lazy var customDateSwitch = makeSwitch(isOn: settings.usesCustomDate) { [unowned self] isOn in
        if isOn, settings.customDay == nil {
            settings.customDay = DayCalendar().day(of: .now)
            customDatePicker.date = pickerDate(for: settings.customDay!)
        }
        settings.usesCustomDate = isOn
        updateEnabledStates()
    }
    private lazy var hiddenSwitch = makeSwitch(isOn: settings.showsHiddenAssets) { [unowned self] isOn in
        settings.showsHiddenAssets = isOn
    }

    private lazy var reminderTimePicker: UIDatePicker = {
        let picker = UIDatePicker()
        picker.datePickerMode = .time
        picker.preferredDatePickerStyle = .compact
        let calendar = DayCalendar()
        picker.date = calendar.date(calendar.day(of: .now), minuteOfDay: settings.reminderMinuteOfDay)
        picker.addAction(UIAction { [unowned self, unowned picker] _ in
            let components = Calendar.current.dateComponents([.hour, .minute], from: picker.date)
            settings.reminderMinuteOfDay = (components.hour ?? 0) * 60 + (components.minute ?? 0)
        }, for: .valueChanged)
        picker.sizeToFit()
        return picker
    }()

    private lazy var customDatePicker: UIDatePicker = {
        let picker = UIDatePicker()
        picker.datePickerMode = .date
        picker.preferredDatePickerStyle = .compact
        picker.calendar = DayCalendar().calendar
        picker.timeZone = DayCalendar().calendar.timeZone
        picker.minimumDate = pickerDate(for: CalendarDay(year: DayCalendar.earliestYear + 1, month: 1, day: 1))
        picker.maximumDate = pickerDate(for: CalendarDay(year: 2100, month: 12, day: 31))
        picker.date = pickerDate(for: settings.customDay ?? DayCalendar().day(of: .now))
        picker.addAction(UIAction { [unowned self, unowned picker] _ in
            settings.customDay = DayCalendar().day(of: picker.date)
        }, for: .valueChanged)
        picker.sizeToFit()
        return picker
    }()

    init() {
        super.init(style: .insetGrouped)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = String(localized: "Settings", comment: "Title of the settings")
        navigationItem.rightBarButtonItem = UIBarButtonItem(systemItem: .done, primaryAction: UIAction { [weak self] _ in
            self?.dismiss(animated: true)
        })
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
        updateEnabledStates()

        NotificationCenter.default.addObserver(self, selector: #selector(refreshNotificationState), name: UIScene.willEnterForegroundNotification, object: nil)
        refreshNotificationState()
    }

    @objc private func refreshNotificationState() {
        Task {
            let denied = await NotificationScheduler.shared.isDenied()
            guard denied != notificationsDenied else { return }
            notificationsDenied = denied
            // A section reload is lost while the sheet is still being presented, so reload all.
            tableView.reloadData()
        }
    }

    private func updateEnabledStates() {
        reminderTimePicker.isEnabled = reminderSwitch.isOn
        customDatePicker.isEnabled = customDateSwitch.isOn
    }

    // MARK: Helpers

    private func makeSwitch(isOn: Bool, onChange: @escaping (Bool) -> Void) -> UISwitch {
        let control = UISwitch()
        control.isOn = isOn
        control.addAction(UIAction { action in
            onChange((action.sender as? UISwitch)?.isOn ?? false)
        }, for: .valueChanged)
        return control
    }

    private func pickerDate(for day: CalendarDay) -> Date {
        DayCalendar().date(day, minuteOfDay: 12 * 60)
    }

    private func rows(in section: Section) -> [Row] {
        switch section {
        case .reminder: notificationsDenied ? [.reminderEnabled, .reminderTime, .openNotificationSettings] : [.reminderEnabled, .reminderTime]
        case .date: [.customDateEnabled, .customDate]
        case .library: [.showsHidden]
        case .about: [.about]
        }
    }

    private func row(at indexPath: IndexPath) -> Row {
        rows(in: Section(rawValue: indexPath.section)!)[indexPath.row]
    }

    // MARK: UITableViewDataSource

    override func numberOfSections(in tableView: UITableView) -> Int {
        Section.allCases.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        rows(in: Section(rawValue: section)!).count
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch Section(rawValue: section)! {
        case .reminder: String(localized: "Notification", comment: "Settings section about the daily reminder")
        case .date: String(localized: "Date", comment: "Settings section about the custom date")
        case .library: String(localized: "Library", comment: "Settings section about the photo library")
        case .about: String(localized: "About", comment: "Settings section with information about the app")
        }
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        switch Section(rawValue: section)! {
        case .reminder:
            let footer = String(localized: "Only on days with photos or videos.", comment: "Footer of the reminder settings")
            guard notificationsDenied else { return footer }
            return footer + " " + String(localized: "Notifications for Years Ago are turned off in Settings.", comment: "Footer when notifications are denied")
        case .date:
            return String(localized: "Shows another day instead of today.", comment: "Footer of the custom date settings")
        default:
            return nil
        }
    }

    override func tableView(_ tableView: UITableView, viewForFooterInSection section: Int) -> UIView? {
        // Other sections fall back to their footer titles.
        guard Section(rawValue: section) == .about else { return nil }
        return Self.makeVersionFooter()
    }

    /// "Version 1.0" and the build number below it, centered, a little apart from the info text.
    private static func makeVersionFooter() -> UIView {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"

        let label = UILabel()
        label.text = String(localized: "Version \(version)", comment: "App version below the settings, for example Version 1.0") + "\n" + build
        label.numberOfLines = 0
        label.textAlignment = .center
        label.font = .preferredFont(forTextStyle: .footnote)
        label.adjustsFontForContentSizeCategory = true
        label.textColor = .secondaryLabel
        label.translatesAutoresizingMaskIntoConstraints = false

        let footer = UITableViewHeaderFooterView(reuseIdentifier: nil)
        footer.contentView.addSubview(label)
        let margins = footer.contentView.layoutMarginsGuide
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: footer.contentView.topAnchor, constant: 20),
            label.bottomAnchor.constraint(equalTo: margins.bottomAnchor),
            label.leadingAnchor.constraint(equalTo: margins.leadingAnchor),
            label.trailingAnchor.constraint(equalTo: margins.trailingAnchor),
        ])
        return footer
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        var content = cell.defaultContentConfiguration()
        cell.accessoryView = nil
        cell.accessoryType = .none
        cell.selectionStyle = .none

        switch row(at: indexPath) {
        case .reminderEnabled:
            content.text = String(localized: "Daily reminder", comment: "Setting that turns the daily notification on")
            cell.accessoryView = reminderSwitch
        case .reminderTime:
            content.text = String(localized: "Time", comment: "Setting for the time of the daily notification")
            cell.accessoryView = reminderTimePicker
        case .openNotificationSettings:
            content.text = String(localized: "Open Settings", comment: "Button that opens the app's page in the Settings app")
            content.textProperties.color = .tintColor
            cell.selectionStyle = .default
        case .customDateEnabled:
            content.text = String(localized: "Custom date", comment: "Setting that replaces today with another date")
            cell.accessoryView = customDateSwitch
        case .customDate:
            content.text = String(localized: "Date", comment: "Setting for the custom date")
            cell.accessoryView = customDatePicker
        case .showsHidden:
            content.text = String(localized: "Show hidden photos", comment: "Setting that includes the Hidden album")
            cell.accessoryView = hiddenSwitch
        case .about:
            content.text = String(localized: "Years Ago lists every year back to your oldest photo for this day and fills the rest of the screen with empty years. Photos taken before 1980 aren't shown. Shared albums aren't included.", comment: "Explanation of which years and photos are shown")
            content.textProperties.color = .secondaryLabel
            content.textProperties.font = .preferredFont(forTextStyle: .subheadline)
        }
        cell.contentConfiguration = content
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard case .openNotificationSettings = row(at: indexPath),
              let url = URL(string: UIApplication.openNotificationSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}
