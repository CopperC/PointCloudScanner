import ARKit
import Foundation
import simd
import SwiftUI
import UIKit

#if canImport(RoomPlan) && !targetEnvironment(simulator)
    import RoomPlan

    private final class RoomPlanOnceFlag: @unchecked Sendable {
        private let lock = NSLock()
        private var fired = false
        func tryFire() -> Bool {
            lock.lock()
            defer { lock.unlock() }
            if fired { return false }
            fired = true
            return true
        }
    }

    /// Native Apple RoomPlan bridge owning a live `RoomCaptureView` (real-time 3D wireframe floorplan + coaching UI)
    /// and finalizing via `RoomBuilder` so RoomPlan Pass captures walls, floors, doors, windows, openings,
    /// and casework cleanly without competing with `LiDARCaptureManager`'s `ARSession`.
    @MainActor
    public final class RoomPlanHybridBridge: NSObject, RoomCaptureSessionDelegate {
        public let roomCaptureView: RoomCaptureView
        private var latestRoom: CapturedRoom?
        private var completionHandler: (@MainActor ([RoomPlanPriorObject]) -> Void)?
        private var activeBuildOnce: RoomPlanOnceFlag?

        public var captureSession: RoomCaptureSession { roomCaptureView.captureSession }
        public var arSession: ARSession { roomCaptureView.captureSession.arSession }

        public private(set) var liveWallCount = 0
        public private(set) var liveOpeningCount = 0
        public private(set) var liveObjectCount = 0

        public var onLivePriorCountChanged: (@MainActor (Int) -> Void)?
        public var onLiveMetricsChanged: (@MainActor (_ walls: Int, _ openings: Int, _ objects: Int) -> Void)?

        override public init() {
            roomCaptureView = RoomCaptureView()
            roomCaptureView.isModelEnabled = true
            super.init()
            roomCaptureView.captureSession.delegate = self
        }

        public static var isSupported: Bool {
            RoomCaptureSession.isSupported
        }

        public func start(config: RoomCaptureSession.Configuration = RoomCaptureSession.Configuration()) {
            latestRoom = nil
            liveWallCount = 0
            liveOpeningCount = 0
            liveObjectCount = 0
            roomCaptureView.captureSession.run(configuration: config)
        }

        public func cancel() {
            completionHandler = nil
            activeBuildOnce = nil
            latestRoom = nil
            roomCaptureView.captureSession.stop(pauseARSession: true)
        }

        /// Immediately finishes finalization with the latest live `CapturedRoom` draft if `RoomBuilder` stalls.
        public func skipBeautificationAndUseLiveDraft() {
            guard let once = activeBuildOnce, once.tryFire(), let cb = completionHandler else { return }
            completionHandler = nil
            activeBuildOnce = nil
            cb(Self.convert(room: latestRoom))
        }

        public func stopAndExportPriorsWithWorldMap(
            onStageUpdate: (@MainActor (_ stage: String, _ detailBytes: Int?) -> Void)? = nil,
            completion: @escaping @MainActor ([RoomPlanPriorObject], Data?) -> Void
        ) {
            let mapOnce = RoomPlanOnceFlag()
            onStageUpdate?("worldmap_start", nil)
            let proceed: @MainActor (Data?) -> Void = { [weak self] mapData in
                guard let self else {
                    completion([], mapData)
                    return
                }
                onStageUpdate?("worldmap_done", mapData?.count)
                onStageUpdate?("roombuilder_start", nil)
                stopAndExportPriors { priors in
                    completion(priors, mapData)
                }
            }
            roomCaptureView.captureSession.arSession.getCurrentWorldMap { worldMap, _ in
                let data = worldMap.flatMap {
                    try? NSKeyedArchiver.archivedData(withRootObject: $0, requiringSecureCoding: true)
                }
                if mapOnce.tryFire() {
                    Task { @MainActor in proceed(data) }
                }
            }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(1500))
                if mapOnce.tryFire() {
                    proceed(nil)
                }
            }
        }

        public func stopAndExportPriors(completion: @escaping @MainActor ([RoomPlanPriorObject]) -> Void) {
            let buildOnce = RoomPlanOnceFlag()
            activeBuildOnce = buildOnce
            completionHandler = completion
            let snapshot = latestRoom
            roomCaptureView.captureSession.stop(pauseARSession: true)
            // Safety fallback (7.0 s) so RoomBuilder can never trap the field user indefinitely
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(7000))
                guard let self, buildOnce.tryFire(), let cb = completionHandler else { return }
                completionHandler = nil
                activeBuildOnce = nil
                cb(Self.convert(room: latestRoom ?? snapshot))
            }
        }

        public nonisolated func captureSession(_ session: RoomCaptureSession, didUpdate room: CapturedRoom) {
            let walls = room.walls.count
            let openings = room.doors.count + room.windows.count + room.openings.count
            let objects = room.objects.count
            let total = walls + room.floors.count + openings + objects
            Task { @MainActor [weak self] in
                guard let self else { return }
                latestRoom = room
                liveWallCount = walls
                liveOpeningCount = openings
                liveObjectCount = objects
                onLivePriorCountChanged?(total)
                onLiveMetricsChanged?(walls, openings, objects)
            }
        }

        public nonisolated func captureSession(_ session: RoomCaptureSession, didEndWith data: CapturedRoomData, error: (any Error)?) {
            Task { @MainActor [weak self] in
                guard let self else { return }
                let built = await (try? RoomBuilder(options: [.beautifyObjects]).capturedRoom(from: data)) ?? latestRoom
                guard let once = activeBuildOnce, once.tryFire(), let cb = completionHandler else { return }
                completionHandler = nil
                activeBuildOnce = nil
                cb(Self.convert(room: built))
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
                priors.append(makePrior(
                    category: categoryName,
                    isOpen: isOpen,
                    transform: surface.transform,
                    dimensions: surface.dimensions,
                    polygonCorners: surface.polygonCorners
                ))
            }

            for object in room.objects {
                let categoryName = String(describing: object.category)
                priors.append(makePrior(
                    category: categoryName,
                    isOpen: nil,
                    transform: object.transform,
                    dimensions: object.dimensions,
                    polygonCorners: []
                ))
            }
            return priors
        }

        private static func makePrior(
            category: String,
            isOpen: Bool?,
            transform t: simd_float4x4,
            dimensions: simd_float3,
            polygonCorners: [simd_float3]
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
                polygonCorners: polygonCorners,
                confidence: 0.90
            )
        }
    }

    public struct RoomPlanCaptureContainerView: UIViewRepresentable {
        public let bridge: RoomPlanHybridBridge

        public init(bridge: RoomPlanHybridBridge) {
            self.bridge = bridge
        }

        public func makeUIView(context: Context) -> RoomCaptureView {
            bridge.roomCaptureView
        }

        public func updateUIView(_ uiView: RoomCaptureView, context: Context) {}
    }
#else
    /// Simulator / non-RoomPlan stub keeping API uniform across targets.
    @MainActor
    public final class RoomPlanHybridBridge: NSObject {
        public static var isSupported: Bool { false }
        public private(set) var liveWallCount = 0
        public private(set) var liveOpeningCount = 0
        public private(set) var liveObjectCount = 0
        public var onLivePriorCountChanged: (@MainActor (Int) -> Void)?
        public var onLiveMetricsChanged: (@MainActor (_ walls: Int, _ openings: Int, _ objects: Int) -> Void)?

        public func start() {}
        public func cancel() {}
        public func skipBeautificationAndUseLiveDraft() {}
        public func stopAndExportPriorsWithWorldMap(
            onStageUpdate: (@MainActor (_ stage: String, _ detailBytes: Int?) -> Void)? = nil,
            completion: @escaping @MainActor ([RoomPlanPriorObject], Data?) -> Void
        ) {
            completion([], nil)
        }

        public func stopAndExportPriors(completion: @escaping @MainActor ([RoomPlanPriorObject]) -> Void) {
            completion([])
        }
    }

    public struct RoomPlanCaptureContainerView: UIViewRepresentable {
        public let bridge: RoomPlanHybridBridge

        public init(bridge: RoomPlanHybridBridge) {
            self.bridge = bridge
        }

        public func makeUIView(context: Context) -> UIView {
            let v = UIView()
            v.backgroundColor = .black
            return v
        }

        public func updateUIView(_ uiView: UIView, context: Context) {}
    }
#endif

public extension RoomPlanHybridBridge {
    /// Synthesizes metric surface vertices from Apple Neural `RoomPlanPriorObject`s
    /// so a dedicated **RoomPlan Quick-Pass** produces an inspectable `.pcscan` bundle ready for IFC4 authoring.
    static func synthesizeSurfacePoints(from priors: [RoomPlanPriorObject], spacingMeters: Float = 0.05) -> [PointVertex] {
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
            let corners = prior.polygonCorners
            let usePoly = corners.count >= 3
            let minX = usePoly ? (corners.map(\.x).min() ?? -dims.x * 0.5) : -dims.x * 0.5
            let maxX = usePoly ? (corners.map(\.x).max() ?? dims.x * 0.5) : dims.x * 0.5
            let minY = usePoly ? (corners.map(\.y).min() ?? -dims.y * 0.5) : -dims.y * 0.5
            let maxY = usePoly ? (corners.map(\.y).max() ?? dims.y * 0.5) : dims.y * 0.5
            let w = max(0.15, maxX - minX)
            let h = max(0.15, maxY - minY)
            let d = max(0.05, dims.z)
            let poly2D = usePoly ? corners.map { SIMD2<Float>($0.x, $0.y) } : []
            let rgb = prior.suggestedSemanticClass.rgbColor
            let nx = max(2, min(60, Int((w / step).rounded())))
            let ny = max(2, min(48, Int((h / step).rounded())))
            let halfD = d * 0.5

            for ix in 0 ... nx {
                let u = minX + (Float(ix) / Float(nx)) * w
                for iy in 0 ... ny {
                    let v = minY + (Float(iy) / Float(ny)) * h
                    if usePoly, !RoomPlanIFCAuthoringEngine.pointInPolygon(SIMD2(u, v), polygon: poly2D) {
                        continue
                    }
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
