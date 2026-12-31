import ImageIO
import Photos
import PhotosUI
import SwiftUI
import UIKit

/// The picker hands us just the requested image. Keep the decoded version in
/// memory and ask for add-only Photos access solely when the user taps Save.
enum WallpaperPhotos {
    enum Failure: Error {
        case invalidImage, denied, restricted, renderFailed
    }

    static func load(_ item: PhotosPickerItem) async throws -> UIImage {
        guard let data = try await item.loadTransferable(type: Data.self) else {
            throw Failure.invalidImage
        }
        try Task.checkCancellation()
        let image = try await thumbnail(from: data)
        return UIImage(cgImage: image)
    }

    @concurrent private static func thumbnail(from data: Data) async throws -> CGImage {
        let options: [CFString: Any] = [
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 3072
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { throw Failure.invalidImage }
        return image
    }

    static func save(_ wallpaper: VerseWallpaper) async throws {
        var status = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        if status == .notDetermined {
            status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        }
        switch status {
        case .authorized, .limited: break
        case .restricted: throw Failure.restricted
        default: throw Failure.denied
        }

        // Render the same content as the preview, without its iPhone chrome.
        let renderer = ImageRenderer(content: wallpaper.frame(width: 402, height: 874))
        renderer.scale = 3
        renderer.isOpaque = true
        guard let image = renderer.uiImage else { throw Failure.renderFailed }
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.creationRequestForAsset(from: image)
        }
    }
}
