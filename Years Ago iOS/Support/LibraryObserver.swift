import Photos
import UIKit

/// Turns photo library changes into one main-thread notification, combining bursts of changes.
final class LibraryObserver: NSObject, PHPhotoLibraryChangeObserver {
    static let shared = LibraryObserver()

    static let didChangeNotification = Notification.Name("LibraryDidChange")

    private var isRegistered = false
    private var pendingPost: Task<Void, Never>?

    /// Starts observing. Call it only once the app has photo access.
    func start() {
        guard !isRegistered else { return }
        isRegistered = true
        PHPhotoLibrary.shared().register(self)
    }

    nonisolated func photoLibraryDidChange(_ changeInstance: PHChange) {
        Task { @MainActor in
            self.schedulePost()
        }
    }

    private func schedulePost() {
        pendingPost?.cancel()
        pendingPost = Task {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
        }
    }
}
