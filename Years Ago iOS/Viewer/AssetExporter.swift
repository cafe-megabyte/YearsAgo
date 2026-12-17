import Foundation
import Photos

/// Writes an asset's original file to a temporary location so it can be shared.
///
/// Only the file being shared lives in the share folder: it is emptied before every new copy and when the app
/// launches, so nothing is left behind if the app is quit while the share sheet is open.
enum AssetExporter {
    enum ExportError: Error {
        case noResource
    }

    private static var directory: URL {
        FileManager.default.temporaryDirectory.appending(path: "Share", directoryHint: .isDirectory)
    }

    /// Deletes all files copied for sharing.
    static func removeSharedFiles() {
        try? FileManager.default.removeItem(at: directory)
    }

    /// The file of `asset` with edits applied, named like the original.
    static func fileForSharing(_ asset: PHAsset) async throws -> URL {
        let resources = PHAssetResource.assetResources(for: asset)
        let isVideo = asset.mediaType == .video
        let preferredTypes: [PHAssetResourceType] = isVideo ? [.fullSizeVideo, .video] : [.fullSizePhoto, .photo]
        guard let resource = preferredTypes.lazy.compactMap({ type in resources.first { $0.type == type } }).first
            ?? resources.first else {
            throw ExportError.noResource
        }

        // An edited asset's file is called "FullSizeRender"; keep the original name with the edited file's extension.
        let originalName = resources.first { $0.type == (isVideo ? .video : .photo) }?.filename ?? resource.filename ?? "Item"
        let baseName = (originalName as NSString).deletingPathExtension
        let fileExtension = ((resource.filename ?? "") as NSString).pathExtension

        removeSharedFiles()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appending(path: fileExtension.isEmpty ? baseName : "\(baseName).\(fileExtension)")

        let options = PHAssetResourceRequestOptions()
        options.isNetworkAccessAllowed = true
        let request = UncheckedSendable(value: (resource, options))
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHAssetResourceManager.default().writeData(for: request.value.0, toFile: url, options: request.value.1) { error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }
        return url
    }
}
