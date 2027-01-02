import Foundation
import Observation

/// Actionable thermal & Low Power Mode mitigation limits enforced during live field capture.
public struct ThermalMitigationPolicy: Equatable, Sendable {
    public let preferredLiveFPS: Int
    public let minimumDepthStride: Int
    public let torchMaxLevel: Float
    public let autoShutterDistanceMultiplier: Float
    public let allowAutoShutter: Bool
    public let allowMeshClassification: Bool
    public let allowSceneMesh: Bool
    public let allowLiveWireframeOverlay: Bool
    public let shouldEmergencyPauseAndSnapshot: Bool
    public let bannerMessage: String?

    public init(
        preferredLiveFPS: Int,
        minimumDepthStride: Int,
        torchMaxLevel: Float,
        autoShutterDistanceMultiplier: Float,
        allowAutoShutter: Bool,
        allowMeshClassification: Bool,
        allowSceneMesh: Bool,
        allowLiveWireframeOverlay: Bool,
        shouldEmergencyPauseAndSnapshot: Bool,
        bannerMessage: String?
    ) {
        self.preferredLiveFPS = preferredLiveFPS
        self.minimumDepthStride = minimumDepthStride
        self.torchMaxLevel = torchMaxLevel
        self.autoShutterDistanceMultiplier = autoShutterDistanceMultiplier
        self.allowAutoShutter = allowAutoShutter
        self.allowMeshClassification = allowMeshClassification
        self.allowSceneMesh = allowSceneMesh
        self.allowLiveWireframeOverlay = allowLiveWireframeOverlay
        self.shouldEmergencyPauseAndSnapshot = shouldEmergencyPauseAndSnapshot
        self.bannerMessage = bannerMessage
    }

    public static func evaluate(
        thermalState: ProcessInfo.ThermalState,
        isLowPowerMode: Bool
    ) -> ThermalMitigationPolicy {
        switch thermalState {
        case .critical:
            return ThermalMitigationPolicy(
                preferredLiveFPS: 0,
                minimumDepthStride: 4,
                torchMaxLevel: 0.0,
                autoShutterDistanceMultiplier: 0.0,
                allowAutoShutter: false,
                allowMeshClassification: false,
                allowSceneMesh: false,
                allowLiveWireframeOverlay: false,
                shouldEmergencyPauseAndSnapshot: true,
                bannerMessage: "Critical thermal state — scan auto-paused and snapshotted. Let device cool before resuming."
            )
        case .serious:
            return ThermalMitigationPolicy(
                preferredLiveFPS: 20,
                minimumDepthStride: 3,
                torchMaxLevel: 0.35,
                autoShutterDistanceMultiplier: 0.0,
                allowAutoShutter: false,
                allowMeshClassification: false,
                allowSceneMesh: false,
                allowLiveWireframeOverlay: false,
                shouldEmergencyPauseAndSnapshot: false,
                bannerMessage: "Device warm — reduced preview FPS & mesh to preserve LiDAR precision."
            )
        case .fair:
            return ThermalMitigationPolicy(
                preferredLiveFPS: 30,
                minimumDepthStride: 2,
                torchMaxLevel: 0.65,
                autoShutterDistanceMultiplier: 1.5,
                allowAutoShutter: true,
                allowMeshClassification: false,
                allowSceneMesh: true,
                allowLiveWireframeOverlay: false,
                shouldEmergencyPauseAndSnapshot: false,
                bannerMessage: "Warming up — preview capped at 30 FPS and mesh classification relaxed."
            )
        case .nominal:
            if isLowPowerMode {
                return ThermalMitigationPolicy(
                    preferredLiveFPS: 30,
                    minimumDepthStride: 2,
                    torchMaxLevel: 0.65,
                    autoShutterDistanceMultiplier: 1.5,
                    allowAutoShutter: true,
                    allowMeshClassification: false,
                    allowSceneMesh: true,
                    allowLiveWireframeOverlay: false,
                    shouldEmergencyPauseAndSnapshot: false,
                    bannerMessage: "Low Power Mode — preview capped at 30 FPS to extend field battery."
                )
            }
            return ThermalMitigationPolicy(
                preferredLiveFPS: 60,
                minimumDepthStride: 1,
                torchMaxLevel: 1.0,
                autoShutterDistanceMultiplier: 1.0,
                allowAutoShutter: true,
                allowMeshClassification: true,
                allowSceneMesh: true,
                allowLiveWireframeOverlay: true,
                shouldEmergencyPauseAndSnapshot: false,
                bannerMessage: nil
            )
        @unknown default:
            return ThermalMitigationPolicy(
                preferredLiveFPS: 30,
                minimumDepthStride: 2,
                torchMaxLevel: 0.65,
                autoShutterDistanceMultiplier: 1.5,
                allowAutoShutter: true,
                allowMeshClassification: false,
                allowSceneMesh: true,
                allowLiveWireframeOverlay: false,
                shouldEmergencyPauseAndSnapshot: false,
                bannerMessage: nil
            )
        }
    }
}

/// Observes `ProcessInfo` thermal and Low Power Mode notifications continuously and publishes
/// a unified `ThermalMitigationPolicy` for live capture throttling, torch clamping, and emergency pauses.
@MainActor
@Observable
public final class ThermalPowerGovernor {
    public private(set) var thermalState: ProcessInfo.ThermalState
    public private(set) var isLowPowerMode: Bool
    public private(set) var policy: ThermalMitigationPolicy
    public var onPolicyChanged: ((ThermalMitigationPolicy) -> Void)?

    private final class ObserverBag: @unchecked Sendable {
        let lock = NSLock()
        var tokens: [NSObjectProtocol] = []
    }

    private let observerBag = ObserverBag()

    public init() {
        let currentThermal = ProcessInfo.processInfo.thermalState
        let currentLowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        thermalState = currentThermal
        isLowPowerMode = currentLowPower
        policy = ThermalMitigationPolicy.evaluate(
            thermalState: currentThermal,
            isLowPowerMode: currentLowPower
        )

        let nc = NotificationCenter.default
        let thermalToken = nc.addObserver(
            forName: ProcessInfo.thermalStateDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refresh()
            }
        }
        let powerToken = nc.addObserver(
            forName: .NSProcessInfoPowerStateDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refresh()
            }
        }
        observerBag.lock.lock()
        observerBag.tokens = [thermalToken, powerToken]
        observerBag.lock.unlock()
    }

    deinit {
        observerBag.lock.lock()
        let tokens = observerBag.tokens
        observerBag.tokens.removeAll()
        observerBag.lock.unlock()
        let nc = NotificationCenter.default
        for token in tokens {
            nc.removeObserver(token)
        }
    }

    public func refresh() {
        let nextThermal = ProcessInfo.processInfo.thermalState
        let nextLowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        let nextPolicy = ThermalMitigationPolicy.evaluate(
            thermalState: nextThermal,
            isLowPowerMode: nextLowPower
        )
        let changed = nextPolicy != policy || nextThermal != thermalState || nextLowPower != isLowPowerMode
        thermalState = nextThermal
        isLowPowerMode = nextLowPower
        policy = nextPolicy
        if changed {
            onPolicyChanged?(nextPolicy)
        }
    }
}
