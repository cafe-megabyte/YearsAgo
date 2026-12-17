import BackgroundTasks
import UIKit
import YearsAgoCore

/// Refreshes the scheduled reminders about once a day while the app isn't used.
enum BackgroundRefresh {
    static var identifier: String { (Bundle.main.bundleIdentifier ?? "YearsAgo") + ".refresh" }

    /// Registers the task handler. Call it before launch finishes.
    static func register() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: identifier, using: .main) { task in
            MainActor.assumeIsolated {
                handle(task)
            }
        }
    }

    /// Asks the system to run the refresh again in about half a day.
    static func schedule() {
        let identifier = identifier
        Task {
            let request = BGAppRefreshTaskRequest(identifier: identifier)
            request.earliestBeginDate = Date(timeIntervalSinceNow: 12 * 3600)
            // Fails in the simulator and when background refresh is off; the next launch tries again.
            try? await BGTaskScheduler.shared.submitTaskRequest(request)
        }
    }

    private static func handle(_ task: BGTask) {
        schedule()
        let work = Task {
            await NotificationScheduler.shared.rescheduleNow()
            task.setTaskCompleted(success: !Task.isCancelled)
        }
        task.expirationHandler = {
            work.cancel()
        }
    }
}
