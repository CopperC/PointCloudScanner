import Foundation
import RealityGeometryCore

/// Registers the iOS/iPadOS software isometric PNG thumbnail generator with `RealityGeometryCore`'s
/// cross-platform `ScanBundleStore`.
public enum ScanThumbnailBootstrap {
    public static func registerDefaultProvider() {
        ScanThumbnailProviderRegistry.shared.register { points in
            ScanThumbnailRenderer.renderPNG(points: points)
        }
    }
}
