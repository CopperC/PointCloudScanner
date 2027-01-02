import CoreGraphics
import Foundation
import simd
import UIKit

/// Fast, software-rendered isometric 3D point cloud thumbnail & snapshot generator.
/// Works identically on physical devices, Simulator, and unit tests without an active Metal drawable.
public enum ScanThumbnailRenderer {
    public static func renderImage(
        points: [PointVertex],
        width: Int = 320,
        height: Int = 220
    ) -> UIImage? {
        guard !points.isEmpty, width > 0, height > 0 else { return nil }

        let bounds = BoundingBox3D.compute(from: points)
        var camera = OrbitCameraController()
        camera.fit(bounds: bounds)
        let vp = camera.viewProjectionMatrix(aspect: Float(width) / Float(height))

        let pixelCount = width * height
        var rgba = Array(repeating: UInt8(0), count: pixelCount * 4)
        var depthBuf = Array(repeating: Float.greatestFiniteMagnitude, count: pixelCount)

        // Neutral matte studio charcoal backdrop (keeps raw point RGB 100% untouched)
        for i in 0 ..< pixelCount {
            let p = i * 4
            rgba[p] = 24
            rgba[p + 1] = 26
            rgba[p + 2] = 30
            rgba[p + 3] = 255
        }

        // Subsample up to 40,000 points for crisp <15ms thumbnails
        let step = max(1, points.count / 40000)
        let fw = Float(width)
        let fh = Float(height)

        for idx in Swift.stride(from: 0, to: points.count, by: step) {
            let pt = points[idx]
            if pt.confidence == 0 { continue }
            let clip = vp * SIMD4<Float>(pt.x, pt.y, pt.z, 1.0)
            guard clip.w > 0.05 else { continue }
            let ndcX = clip.x / clip.w
            let ndcY = clip.y / clip.w
            let ndcZ = clip.z / clip.w
            guard ndcX >= -1, ndcX <= 1, ndcY >= -1, ndcY <= 1, ndcZ >= 0, ndcZ <= 1 else { continue }

            let px = Int((ndcX + 1.0) * 0.5 * fw)
            let py = Int((1.0 - ndcY) * 0.5 * fh)

            for dy in 0 ... 1 {
                let y = py + dy
                guard y >= 0, y < height else { continue }
                for dx in 0 ... 1 {
                    let x = px + dx
                    guard x >= 0, x < width else { continue }
                    let cell = y * width + x
                    if ndcZ < depthBuf[cell] {
                        depthBuf[cell] = ndcZ
                        let p = cell * 4
                        rgba[p] = pt.r
                        rgba[p + 1] = pt.g
                        rgba[p + 2] = pt.b
                        rgba[p + 3] = 255
                    }
                }
            }
        }

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
        guard let provider = CGDataProvider(data: Data(rgba) as CFData),
              let cgImage = CGImage(
                  width: width,
                  height: height,
                  bitsPerComponent: 8,
                  bitsPerPixel: 32,
                  bytesPerRow: width * 4,
                  space: colorSpace,
                  bitmapInfo: bitmapInfo,
                  provider: provider,
                  decode: nil,
                  shouldInterpolate: false,
                  intent: .defaultIntent
              ) else {
            return nil
        }

        return UIImage(cgImage: cgImage)
    }

    public static func renderPNG(
        points: [PointVertex],
        width: Int = 320,
        height: Int = 220
    ) -> Data? {
        renderImage(points: points, width: width, height: height)?.pngData()
    }

    public static func renderJPEG(
        points: [PointVertex],
        width: Int = 960,
        height: Int = 640,
        quality: CGFloat = 0.85
    ) -> Data? {
        renderImage(points: points, width: width, height: height)?.jpegData(compressionQuality: quality)
    }
}
