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
            Task { @MainActor [weak self] in
                self?.latestRoom = room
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
