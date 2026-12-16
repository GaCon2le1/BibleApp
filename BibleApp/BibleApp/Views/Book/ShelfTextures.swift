import UIKit

/// Small textures made once at launch: leather/paper grain and wood grain.
enum ShelfTextures {
    /// Fine dark speckle, tiled over spines and the back wall.
    static let noise: UIImage = make(width: 96, height: 96, seed: 11) { _, _ in 1 }

    /// A narrow strip of noise that varies down its height; stretched across
    /// a board it reads as wood grain running along the board.
    static let grain: UIImage = make(width: 2, height: 48, seed: 29) { _, y in
        0.55 + 0.45 * sin(Double(y) * 0.9)
    }

    private static func make(width: Int, height: Int, seed: UInt64,
                             weight: (Int, Int) -> Double) -> UIImage {
        var state = seed
        func next() -> Double {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Double(state >> 33) / Double(UInt32.max >> 1)
        }
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        for y in 0..<height {
            for x in 0..<width {
                let alpha = min(1, next() * 0.6 * weight(x, y))
                let i = (y * width + x) * 4
                bytes[i + 3] = UInt8(alpha * 255)
            }
        }
        let provider = CGDataProvider(data: Data(bytes) as CFData)!
        let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                            bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                            provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
        return UIImage(cgImage: image)
    }
}
