import AVFoundation
import ImageIO
import OSLog
import Photos
import UIKit
import UniformTypeIdentifiers

/// Writes an asset's file to a temporary location so it can be shared.
///
/// Usually that is the original file. Photos doesn't always give access to the file of items that were synced
/// from a computer; those are shared the way they are shown instead.
///
/// Only the file being shared lives in the share folder: it is emptied before every new copy and when the app
/// launches, so nothing is left behind if the app is quit while the share sheet is open.
enum AssetExporter {
    enum ExportError: Error {
        case noResource
        case noImage
        case noVideo
    }

    private static let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "YearsAgo", category: "Export")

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
        do {
            return try await writeResource(of: asset, from: resources)
        } catch {
            logger.notice("No file from resources (\(resources.count), source type \(asset.sourceType.rawValue)): \(String(describing: error), privacy: .public)")
        }
        let name = baseName(of: asset, resources: resources)
        if asset.mediaType == .video {
            return try await exportVideo(asset, name: name)
        }
        do {
            return try await writeImageData(of: asset, name: name)
        } catch {
            logger.notice("No image data: \(String(describing: error), privacy: .public)")
        }
        return try await writeRenderedImage(of: asset, name: name)
    }

    // MARK: Original file

    private static func writeResource(of asset: PHAsset, from resources: [PHAssetResource]) async throws -> URL {
        let preferredTypes: [PHAssetResourceType] = asset.mediaType == .video ? [.fullSizeVideo, .video] : [.fullSizePhoto, .photo]
        guard let resource = preferredTypes.lazy.compactMap({ type in resources.first { $0.type == type } }).first
            ?? resources.first else {
            throw ExportError.noResource
        }

        let fileExtension = ((resource.filename ?? "") as NSString).pathExtension
        let url = try emptyFileURL(name: baseName(of: asset, resources: resources), fileExtension: fileExtension)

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
        guard fileExtension.isEmpty else { return url }

        // Items synced from a computer can come without a file name. Without an extension, receivers see a generic document.
        let typedURL = url.appendingPathExtension(detectedFileExtension(of: url, resource: resource, isVideo: asset.mediaType == .video))
        try FileManager.default.moveItem(at: url, to: typedURL)
        return typedURL
    }

    /// The file extension that matches the content of the file at `url`.
    private static func detectedFileExtension(of url: URL, resource: PHAssetResource, isVideo: Bool) -> String {
        var type = UTType(resource.uniformTypeIdentifier)
        if !isVideo, let source = CGImageSourceCreateWithURL(url as CFURL, nil), let identifier = CGImageSourceGetType(source) {
            type = UTType(identifier as String)
        }
        return type?.preferredFilenameExtension ?? (isVideo ? "mov" : "jpg")
    }

    /// The original file name without extension, or the capture date if the item has no name. An edited asset's own file is called "FullSizeRender".
    private static func baseName(of asset: PHAsset, resources: [PHAssetResource]) -> String {
        let original = resources.first { $0.type == (asset.mediaType == .video ? .video : .photo) } ?? resources.first
        let name = ((original?.filename ?? "") as NSString).deletingPathExtension.replacing("/", with: "-")
        guard name.isEmpty else { return name }
        return asset.creationDate.map(fileName(for:)) ?? "Item"
    }

    /// "2023-12-17 14.32", the same in every language and region.
    private static func fileName(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH.mm"
        return formatter.string(from: date)
    }

    /// A location in the emptied share folder.
    private static func emptyFileURL(name: String, fileExtension: String) throws -> URL {
        removeSharedFiles()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appending(path: fileExtension.isEmpty ? name : "\(name).\(fileExtension)")
    }

    // MARK: Without access to the file

    /// Writes the photo's data as Photos hands it out, including its metadata.
    private static func writeImageData(of asset: PHAsset, name: String) async throws -> URL {
        let options = PHImageRequestOptions()
        options.isNetworkAccessAllowed = true
        let (data, type): (Data, String?) = try await withCheckedThrowingContinuation { continuation in
            PHImageManager.default().requestImageDataAndOrientation(for: asset, options: options) { @Sendable data, type, _, info in
                if let data {
                    continuation.resume(returning: (data, type))
                } else {
                    continuation.resume(throwing: info?[PHImageErrorKey] as? Error ?? ExportError.noImage)
                }
            }
        }
        guard let image = UIImage(data: data), isFullSize(image, of: asset) else { throw ExportError.noImage }
        let fileExtension = type.flatMap { UTType($0)?.preferredFilenameExtension } ?? "jpg"
        let url = try emptyFileURL(name: name, fileExtension: fileExtension)
        try data.write(to: url)
        return url
    }

    /// Writes the photo as the viewer shows it, in full size.
    private static func writeRenderedImage(of asset: PHAsset, name: String) async throws -> URL {
        let options = PHImageRequestOptions()
        options.isNetworkAccessAllowed = true
        options.deliveryMode = .highQualityFormat
        let size = CGSize(width: asset.pixelWidth, height: asset.pixelHeight)
        // High quality format calls the handler exactly once.
        let image: UIImage = try await withCheckedThrowingContinuation { continuation in
            PHImageManager.default().requestImage(for: asset, targetSize: size, contentMode: .aspectFit, options: options) { @Sendable image, info in
                if let image {
                    continuation.resume(returning: image)
                } else {
                    continuation.resume(throwing: info?[PHImageErrorKey] as? Error ?? ExportError.noImage)
                }
            }
        }
        guard isFullSize(image, of: asset), let data = image.jpegData(compressionQuality: 0.95) else {
            throw ExportError.noImage
        }
        let url = try emptyFileURL(name: name, fileExtension: "jpg")
        try data.write(to: url)
        return url
    }

    /// Photos may return just a thumbnail without marking it as degraded; an error is better than sharing that.
    private static func isFullSize(_ image: UIImage, of asset: PHAsset) -> Bool {
        let pixels = max(image.size.width, image.size.height) * image.scale
        return pixels >= CGFloat(max(asset.pixelWidth, asset.pixelHeight)) / 2
    }

    /// Copies the video that Photos would play, without encoding it again.
    private static func exportVideo(_ asset: PHAsset, name: String) async throws -> URL {
        let options = PHVideoRequestOptions()
        options.isNetworkAccessAllowed = true
        options.deliveryMode = .highQualityFormat
        let session: UncheckedSendable<AVAssetExportSession> = try await withCheckedThrowingContinuation { continuation in
            // The handler is called on an arbitrary queue.
            PHImageManager.default().requestExportSession(
                forVideo: asset, options: options, exportPreset: AVAssetExportPresetPassthrough
            ) { @Sendable session, info in
                if let session {
                    continuation.resume(returning: UncheckedSendable(value: session))
                } else {
                    continuation.resume(throwing: info?[PHImageErrorKey] as? Error ?? ExportError.noVideo)
                }
            }
        }
        let url = try emptyFileURL(name: name, fileExtension: "mov")
        try await session.value.export(to: url, as: .mov)
        return url
    }
}
