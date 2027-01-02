import ARKit
import CoreGraphics
import CoreImage
import CoreVideo
import Foundation
import ImageIO
import simd
import UniformTypeIdentifiers

public struct EncodedMetricKeyframe: Sendable {
    public let data: Data
    public let fileExtension: String
    public let hasEmbeddedDepth: Bool
    public let gravityVectorCameraSpace: SIMD3<Float>
}

/// Single-pass Metric HEIC keyframe encoder preserving `kCGImagePropertyOrientation`,
/// camera-space gravity vector metadata, and embedded `Float32` LiDAR depth (`kCGImageAuxiliaryDataTypeDepth`)
/// for downstream `PhotogrammetrySession`, Autodesk ReCap Photo, and Forma pipelines.
public enum MetricKeyframeEncoder {
    public static func encode(
        frame: ARFrame,
        orientation: Int,
        ciContext: CIContext
    ) -> EncodedMetricKeyframe? {
        let colorBuffer = frame.capturedImage
        let ciImage = CIImage(cvPixelBuffer: colorBuffer)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let cgImage = ciContext.createCGImage(ciImage, from: ciImage.extent, format: .RGBA8, colorSpace: colorSpace) else {
            return nil
        }

        // Camera-space gravity vector derived from world down (0, -1, 0) transformed by camera inverse rotation
        let t = frame.camera.transform
        let rot = simd_float3x3(
            SIMD3(t.columns.0.x, t.columns.0.y, t.columns.0.z),
            SIMD3(t.columns.1.x, t.columns.1.y, t.columns.1.z),
            SIMD3(t.columns.2.x, t.columns.2.y, t.columns.2.z)
        )
        let gravityCam = simd_normalize(rot.transpose * SIMD3<Float>(0, -1, 0))
        let depthMap = (frame.smoothedSceneDepth ?? frame.sceneDepth)?.depthMap
        return encodeHEIC(
            cgImage: cgImage,
            depthBuffer: depthMap,
            gravity: gravityCam,
            orientation: orientation
        )
    }

    /// Encodes a `CGImage` + optional `Float32` depth `CVPixelBuffer` directly to HEIC (with JPEG fallback)
    /// in a single `CGImageDestination` pass.
    public static func encodeHEIC(
        cgImage: CGImage,
        depthBuffer: CVPixelBuffer?,
        gravity: SIMD3<Float>,
        orientation: Int
    ) -> EncodedMetricKeyframe? {
        let gravityDict: [String: Any] = [
            "gravityCameraSpace": [gravity.x, gravity.y, gravity.z],
            "isMetricLiDARDepth": depthBuffer != nil,
            "schema": "FieldRealityCapture.MetricKeyframe.v1",
        ]
        let exifComment: String = (try? JSONSerialization.data(withJSONObject: gravityDict, options: []))
            .flatMap { String(data: $0, encoding: .utf8) } ?? ""

        let properties: [CFString: Any] = [
            kCGImagePropertyOrientation: orientation,
            kCGImageDestinationLossyCompressionQuality: 0.88,
            kCGImagePropertyExifDictionary: [
                kCGImagePropertyExifUserComment: exifComment,
            ],
        ]

        // Prefer single-pass HEIC with auxiliary depth map; fall back to single-pass JPEG if HEIC unavailable
        for candidate in [(type: UTType.heic.identifier, ext: "heic"), (type: UTType.jpeg.identifier, ext: "jpg")] {
            let out = NSMutableData()
            guard let dest = CGImageDestinationCreateWithData(out, candidate.type as CFString, 1, nil) else {
                continue
            }
            CGImageDestinationAddImage(dest, cgImage, properties as CFDictionary)

            var embeddedDepth = false
            if candidate.ext == "heic",
               let depthBuffer,
               let auxInfo = makeDepthAuxiliaryDictionary(from: depthBuffer) {
                CGImageDestinationAddAuxiliaryDataInfo(dest, kCGImageAuxiliaryDataTypeDepth, auxInfo as CFDictionary)
                embeddedDepth = true
            }

            if CGImageDestinationFinalize(dest), out.length > 0 {
                return EncodedMetricKeyframe(
                    data: out as Data,
                    fileExtension: candidate.ext,
                    hasEmbeddedDepth: embeddedDepth,
                    gravityVectorCameraSpace: gravity
                )
            }
        }
        return nil
    }

    private static func makeDepthAuxiliaryDictionary(from depthBuffer: CVPixelBuffer) -> [CFString: Any]? {
        let width = CVPixelBufferGetWidth(depthBuffer)
        let height = CVPixelBufferGetHeight(depthBuffer)
        let bytesPerRow = CVPixelBufferGetBytesPerRow(depthBuffer)
        let pixelFormat = CVPixelBufferGetPixelFormatType(depthBuffer)
        guard width > 0, height > 0,
              pixelFormat == kCVPixelFormatType_DepthFloat32 || pixelFormat == kCVPixelFormatType_OneComponent32Float else {
            return nil
        }

        CVPixelBufferLockBaseAddress(depthBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(depthBuffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(depthBuffer) else { return nil }

        let totalBytes = bytesPerRow * height
        let rawData = Data(bytes: base, count: totalBytes)
        let desc: [CFString: Any] = [
            kCGImagePropertyPixelFormat: Int(kCVPixelFormatType_DepthFloat32),
            kCGImagePropertyWidth: width,
            kCGImagePropertyHeight: height,
            kCGImagePropertyBytesPerRow: bytesPerRow,
        ]
        let meta: [CFString: Any] = [
            kCGImageAuxiliaryDataInfoData: rawData,
            kCGImageAuxiliaryDataInfoDataDescription: desc,
        ]
        return meta
    }
}
