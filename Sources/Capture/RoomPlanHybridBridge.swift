import ARKit
import Foundation
import simd

#if canImport(RoomPlan) && !targetEnvironment(simulator)
    import RoomPlan

    /// Optional hybrid RoomPlan bridge that shares its underlying `ARSession` with `LiDARCaptureManager`
    /// so cabinetry (`storage`), appliances, sinks, doors, windows, and stairs are captured simultaneously
    /// alongside the dense raw LiDAR + 12 MP RGB point cloud.
    @MainActor
    public final class RoomPlanHybridBridge: NSObject, RoomCaptureSessionDelegate {
        public let captureSession: RoomCaptureSession
        private var latestRoom: CapturedRoom?
        private var completionHandler: (@MainActor ([RoomPlanPriorObject]) -> Void)?

        public var arSession: ARSession { captureSession.arSession }

        override public init() {
            captureSession = RoomCaptureSession()
            super.init()
            captureSession.delegate = self
        }

        public static var isSupported: Bool {
            RoomCaptureSession.isSupported
        }

        public var onLivePriorCountChanged: (@MainActor (Int) -> Void)?

        public func start(config: RoomCaptureSession.Configuration = RoomCaptureSession.Configuration()) {
            latestRoom = nil
            captureSession.run(configuration: config)
        }

        public func stopAndExportPriors(completion: @escaping @MainActor ([RoomPlanPriorObject]) -> Void) {
            completionHandler = completion
            captureSession.stop(pauseARSession: true)
            // Fallback in case delegate callback takes too long
            let snapshot = latestRoom
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(900))
                guard let self, let cb = completionHandler else { return }
                completionHandler = nil
                cb(Self.convert(room: latestRoom ?? snapshot))
            }
        }

        public nonisolated func captureSession(_ session: RoomCaptureSession, didUpdate room: CapturedRoom) {
            let count = room.walls.count + room.floors.count + room.doors.count + room.windows.count + room.objects.count
            Task { @MainActor [weak self] in
                self?.latestRoom = room
                self?.onLivePriorCountChanged?(count)
            }
        }

        public nonisolated func captureSession(_ session: RoomCaptureSession, didEndWith data: CapturedRoomData, error: (any Error)?) {
            Task { @MainActor [weak self] in
                guard let self else { return }
                let room = latestRoom
                let cb = completionHandler
                completionHandler = nil
                cb?(Self.convert(room: room))
            }
        }

        private static func convert(room: CapturedRoom?) -> [RoomPlanPriorObject] {
            guard let room else { return [] }
            var priors: [RoomPlanPriorObject] = []

            let surfaces = room.walls + room.floors + room.openings + room.windows + room.doors
            for surface in surfaces {
                let categoryName: String
                var isOpen: Bool?
                switch surface.category {
                case .wall: categoryName = "wall"
                case .floor: categoryName = "floor"
                case .opening: categoryName = "opening"
                case .window: categoryName = "window"
                case let .door(open):
                    categoryName = "door"
                    isOpen = open
                @unknown default:
                    continue
                }
                priors.append(makePrior(category: categoryName, isOpen: isOpen, transform: surface.transform, dimensions: surface.dimensions))
            }

            for object in room.objects {
                let categoryName = String(describing: object.category)
                priors.append(makePrior(category: categoryName, isOpen: nil, transform: object.transform, dimensions: object.dimensions))
            }
            return priors
        }

        private static func makePrior(
            category: String,
            isOpen: Bool?,
            transform t: simd_float4x4,
            dimensions: simd_float3
        ) -> RoomPlanPriorObject {
            let center = SIMD3<Float>(t.columns.3.x, t.columns.3.y, t.columns.3.z)
            let cols = [
                t.columns.0.x, t.columns.0.y, t.columns.0.z, t.columns.0.w,
                t.columns.1.x, t.columns.1.y, t.columns.1.z, t.columns.1.w,
                t.columns.2.x, t.columns.2.y, t.columns.2.z, t.columns.2.w,
                t.columns.3.x, t.columns.3.y, t.columns.3.z, t.columns.3.w,
            ]
            return RoomPlanPriorObject(
                category: category,
                isOpen: isOpen,
                center: center,
                dimensions: SIMD3<Float>(dimensions.x, dimensions.y, dimensions.z),
                transformColumns: cols,
                confidence: 0.90
            )
        }
    }
#else
    /// Simulator / non-RoomPlan stub keeping API uniform across targets.
    @MainActor
    public final class RoomPlanHybridBridge: NSObject {
        public static var isSupported: Bool { false }
        public func stopAndExportPriors(completion: @escaping @MainActor ([RoomPlanPriorObject]) -> Void) {
            completion([])
        }
    }
#endif

public extension RoomPlanHybridBridge {
    /// Synthesizes metric surface vertices from Apple Neural `RoomPlanPriorObject`s
    /// so a dedicated **RoomPlan Quick-Pass** produces an inspectable `.pcscan` bundle ready for IFC4 authoring.
    static func synthesizeSurfacePoints(from priors: [RoomPlanPriorObject], spacingMeters: Float = 0.08) -> [PointVertex] {
        guard !priors.isEmpty else { return [] }
        let step = max(0.04, spacingMeters)
        var out: [PointVertex] = []
        for prior in priors {
            let c = prior.transformColumns
            let t = if c.count == 16 {
                simd_float4x4(columns: (
                    SIMD4<Float>(c[0], c[1], c[2], c[3]),
                    SIMD4<Float>(c[4], c[5], c[6], c[7]),
                    SIMD4<Float>(c[8], c[9], c[10], c[11]),
                    SIMD4<Float>(c[12], c[13], c[14], c[15])
                ))
            } else {
                simd_float4x4(columns: (
                    SIMD4<Float>(1, 0, 0, 0),
                    SIMD4<Float>(0, 1, 0, 0),
                    SIMD4<Float>(0, 0, 1, 0),
                    SIMD4<Float>(prior.center.x, prior.center.y, prior.center.z, 1)
                ))
            }
            let dims = prior.dimensions
            let w = max(0.15, dims.x)
            let h = max(0.15, dims.y)
            let d = max(0.05, dims.z)
            let rgb = prior.suggestedSemanticClass.rgbColor
            let nx = max(2, min(40, Int((w / step).rounded())))
            let ny = max(2, min(32, Int((h / step).rounded())))

            let halfW = w * 0.5
            let halfH = h * 0.5
            let halfD = d * 0.5
            for ix in 0 ... nx {
                let u = -halfW + (Float(ix) / Float(nx)) * w
                for iy in 0 ... ny {
                    let v = -halfH + (Float(iy) / Float(ny)) * h
                    for zOff in [halfD, -halfD] {
                        let local = SIMD4<Float>(u, v, zOff, 1.0)
                        let world = t * local
                        out.append(PointVertex(x: world.x, y: world.y, z: world.z, r: rgb.x, g: rgb.y, b: rgb.z, confidence: 2))
                    }
                }
            }
        }
        return out
    }
}
