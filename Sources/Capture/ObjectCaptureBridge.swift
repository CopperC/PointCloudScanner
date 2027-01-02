import Foundation
import Observation
import SwiftUI

/// Lifecycle phase of RealityKit's `ObjectCaptureSession` state machine.
public enum ObjectCapturePhase: String, Equatable, Sendable {
    case idle
    case ready
    case detecting
    case capturing
    case finishing
    case completed
    case failed
}

/// Target reconstruction workflow for Apple Object Capture (`ObjectCaptureSession` + `PhotogrammetrySession`).
public enum ObjectCaptureTargetMode: String, CaseIterable, Identifiable, Sendable {
    case onDevice = "On-Device USDZ"
    case offloadMacCloud = "Over-Capture (Mac/Cloud)"

    public var id: String { rawValue }
}

/// Pure value-type summary verifying `ObjectCaptureSession` & `PhotogrammetrySession` configuration rules.
public struct ObjectCaptureSessionConfigSummary: Equatable, Sendable {
    public let targetMode: ObjectCaptureTargetMode
    public let checkpointDirectoryURL: URL
    public let imagesDirectoryURL: URL
    public let isOverCaptureEnabled: Bool
    public let respectsOnDeviceImageLimit: Bool

    public static func make(
        targetMode: ObjectCaptureTargetMode,
        rootDirectory: URL
    ) -> ObjectCaptureSessionConfigSummary {
        let images = rootDirectory.appendingPathComponent("images", isDirectory: true)
        let checkpoints = rootDirectory.appendingPathComponent("checkpoints", isDirectory: true)
        let overCapture = (targetMode == .offloadMacCloud)
        return ObjectCaptureSessionConfigSummary(
            targetMode: targetMode,
            checkpointDirectoryURL: checkpoints,
            imagesDirectoryURL: images,
            isOverCaptureEnabled: overCapture,
            respectsOnDeviceImageLimit: !overCapture
        )
    }
}

public struct ReconstructedObjectCaptureResult: Equatable, Sendable {
    public let usdzURL: URL?
    public let imagesDirectoryURL: URL
    public let checkpointDirectoryURL: URL
    public let capturedImageCount: Int
    public let targetMode: ObjectCaptureTargetMode
}

#if canImport(RealityKit) && canImport(SwiftUI) && !targetEnvironment(simulator)
    @preconcurrency import _RealityKit_SwiftUI
    import RealityKit

    /// Native RealityKit `ObjectCaptureSession` + `PhotogrammetrySession` bridge for millimeter-accurate
    /// equipment skids, pumps, valves, and electrical switchgear complementing room-scale LiDAR IFC scans.
    ///
    /// Shares a single writable `checkpointDirectory` between capture and on-device reconstruction,
    /// toggles `isOverCaptureEnabled` only when offloading to macOS/cloud, gates capture via async
    /// `feedback` / `cameraTracking` / `stateUpdates` streams, and exposes `pause()` / `resume()` for thermal safety.
    @MainActor
    @Observable
    public final class ObjectCaptureBridge {
        public static var isSupported: Bool {
            ObjectCaptureSession.isSupported
        }

        public var targetMode: ObjectCaptureTargetMode = .onDevice
        public private(set) var phase: ObjectCapturePhase = .idle
        public private(set) var feedbackMessage = "Point at equipment or object"
        public private(set) var trackingSummary = "Initializing"
        public private(set) var capturedImageCount = 0
        public private(set) var isPaused = false
        public private(set) var isReconstructing = false
        public private(set) var reconstructionProgress: Double = 0.0
        public private(set) var activeSession: ObjectCaptureSession?
        public private(set) var configSummary: ObjectCaptureSessionConfigSummary?

        private var feedbackTask: Task<Void, Never>?
        private var trackingTask: Task<Void, Never>?
        private var imageCountTask: Task<Void, Never>?
        private var stateTask: Task<Void, Never>?

        public init() {}

        public func start(targetMode: ObjectCaptureTargetMode) {
            cancelStreams()
            self.targetMode = targetMode
            let runRoot = FileManager.default.temporaryDirectory
                .appendingPathComponent("PCSObjectCapture", isDirectory: true)
                .appendingPathComponent(UUID().uuidString, isDirectory: true)
            let summary = ObjectCaptureSessionConfigSummary.make(targetMode: targetMode, rootDirectory: runRoot)
            configSummary = summary
            try? FileManager.default.createDirectory(at: summary.imagesDirectoryURL, withIntermediateDirectories: true)
            try? FileManager.default.createDirectory(at: summary.checkpointDirectoryURL, withIntermediateDirectories: true)

            let session = ObjectCaptureSession()
            var config = ObjectCaptureSession.Configuration()
            config.checkpointDirectory = summary.checkpointDirectoryURL
            config.isOverCaptureEnabled = summary.isOverCaptureEnabled

            session.start(imagesDirectory: summary.imagesDirectoryURL, configuration: config)
            activeSession = session
            phase = .ready
            isPaused = false
            capturedImageCount = 0
            reconstructionProgress = 0.0

            stateTask = Task { [weak self] in
                for await state in session.stateUpdates {
                    guard let self else { break }
                    phase = Self.mapPhase(state)
                }
            }
            feedbackTask = Task { [weak self] in
                for await feedbackSet in session.feedbackUpdates {
                    guard let self else { break }
                    feedbackMessage = Self.describeFeedback(feedbackSet)
                }
            }
            trackingTask = Task { [weak self] in
                for await tracking in session.cameraTrackingUpdates {
                    guard let self else { break }
                    switch tracking {
                    case .normal:
                        trackingSummary = "Tracking Normal"
                    case .limited:
                        trackingSummary = "Limited — Move Slowly"
                    case .notAvailable:
                        trackingSummary = "Tracking Unavailable"
                    @unknown default:
                        trackingSummary = "Tracking"
                    }
                }
            }
            imageCountTask = Task { [weak self] in
                for await count in session.numberOfShotsTakenUpdates {
                    guard let self else { break }
                    capturedImageCount = count
                }
            }
        }

        public func beginDetecting() {
            guard let session = activeSession else { return }
            if session.startDetecting() {
                phase = .detecting
            }
        }

        public func beginCapturing() {
            guard let session = activeSession else { return }
            session.startCapturing()
            phase = .capturing
        }

        public func pause() {
            guard !isPaused, let session = activeSession else { return }
            session.pause()
            isPaused = true
        }

        public func resume() {
            guard isPaused, let session = activeSession else { return }
            session.resume()
            isPaused = false
        }

        public func cancel() {
            cancelStreams()
            activeSession?.cancel()
            activeSession = nil
            phase = .idle
            isPaused = false
            isReconstructing = false
        }

        public func finishAndReconstruct() async -> ReconstructedObjectCaptureResult? {
            guard let summary = configSummary, let session = activeSession else { return nil }
            let shots = capturedImageCount
            cancelStreams()
            phase = .finishing
            session.finish()
            activeSession = nil
            isPaused = false

            guard summary.targetMode == .onDevice, PhotogrammetrySession.isSupported else {
                phase = .completed
                return ReconstructedObjectCaptureResult(
                    usdzURL: nil,
                    imagesDirectoryURL: summary.imagesDirectoryURL,
                    checkpointDirectoryURL: summary.checkpointDirectoryURL,
                    capturedImageCount: shots,
                    targetMode: summary.targetMode
                )
            }

            isReconstructing = true
            defer { isReconstructing = false }

            let usdzURL = summary.imagesDirectoryURL.deletingLastPathComponent()
                .appendingPathComponent("equipment_model.usdz")
            do {
                var pgConfig = PhotogrammetrySession.Configuration()
                pgConfig.checkpointDirectory = summary.checkpointDirectoryURL
                let pgSession = try PhotogrammetrySession(input: summary.imagesDirectoryURL, configuration: pgConfig)
                try pgSession.process(requests: [.modelFile(url: usdzURL, detail: .reduced)])
                for try await output in pgSession.outputs {
                    switch output {
                    case let .requestProgress(_, fractionComplete):
                        reconstructionProgress = fractionComplete
                    case .processingComplete:
                        phase = .completed
                        return ReconstructedObjectCaptureResult(
                            usdzURL: usdzURL,
                            imagesDirectoryURL: summary.imagesDirectoryURL,
                            checkpointDirectoryURL: summary.checkpointDirectoryURL,
                            capturedImageCount: shots,
                            targetMode: summary.targetMode
                        )
                    case .requestError:
                        phase = .failed
                        return nil
                    default:
                        break
                    }
                }
            } catch {
                phase = .failed
                return nil
            }
            phase = .failed
            return nil
        }

        private func cancelStreams() {
            stateTask?.cancel()
            stateTask = nil
            feedbackTask?.cancel()
            feedbackTask = nil
            trackingTask?.cancel()
            trackingTask = nil
            imageCountTask?.cancel()
            imageCountTask = nil
        }

        private static func mapPhase(_ state: ObjectCaptureSession.CaptureState) -> ObjectCapturePhase {
            switch state {
            case .initializing: .idle
            case .ready: .ready
            case .detecting: .detecting
            case .capturing: .capturing
            case .finishing: .finishing
            case .completed: .completed
            case .failed: .failed
            @unknown default: .idle
            }
        }

        private static func describeFeedback(_ feedback: Set<ObjectCaptureSession.Feedback>) -> String {
            if feedback.contains(.objectTooClose) { return "Move back from object" }
            if feedback.contains(.objectTooFar) { return "Move closer to object" }
            if feedback.contains(.movingTooFast) { return "Slow down orbit speed" }
            if feedback.contains(.environmentLowLight) { return "Add lighting for photogrammetry" }
            if feedback.contains(.outOfFieldOfView) { return "Keep equipment centered" }
            if feedback.contains(.objectNotDetected) { return "Frame equipment to begin" }
            return "Ready — orbit smoothly around object"
        }
    }

    public struct ObjectCaptureContainerView: View {
        @Bindable var bridge: ObjectCaptureBridge

        public init(bridge: ObjectCaptureBridge) {
            self.bridge = bridge
        }

        public var body: some View {
            if let session = bridge.activeSession {
                ObjectCaptureView(session: session)
            } else {
                ZStack {
                    Color.black
                    VStack(spacing: 10) {
                        Image(systemName: "view.3d")
                            .font(.largeTitle)
                            .foregroundStyle(.secondary)
                        Text("Object Capture Ready")
                            .font(.headline)
                            .foregroundStyle(.white)
                        Text("Tap Start Object Capture, then orbit around equipment skids, pumps, or valves.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 28)
                    }
                }
            }
        }
    }
#else
    /// Simulator / non-RealityKit stub keeping API uniform across targets.
    @MainActor
    @Observable
    public final class ObjectCaptureBridge {
        public static var isSupported: Bool { false }
        public var targetMode: ObjectCaptureTargetMode = .onDevice
        public private(set) var phase: ObjectCapturePhase = .idle
        public private(set) var feedbackMessage = "Object Capture requires LiDAR iPhone/iPad"
        public private(set) var trackingSummary = "Simulator"
        public private(set) var capturedImageCount = 0
        public private(set) var isPaused = false
        public private(set) var isReconstructing = false
        public private(set) var reconstructionProgress: Double = 0.0
        public private(set) var configSummary: ObjectCaptureSessionConfigSummary?

        public init() {}

        public func start(targetMode: ObjectCaptureTargetMode) {
            self.targetMode = targetMode
            let runRoot = FileManager.default.temporaryDirectory
                .appendingPathComponent("PCSObjectCapture", isDirectory: true)
                .appendingPathComponent(UUID().uuidString, isDirectory: true)
            configSummary = ObjectCaptureSessionConfigSummary.make(targetMode: targetMode, rootDirectory: runRoot)
            phase = .ready
        }

        public func beginDetecting() { phase = .detecting }
        public func beginCapturing() { phase = .capturing }
        public func pause() { isPaused = true }
        public func resume() { isPaused = false }
        public func cancel() { isPaused = false; isReconstructing = false; phase = .idle }
        public func finishAndReconstruct() async -> ReconstructedObjectCaptureResult? { nil }
    }

    public struct ObjectCaptureContainerView: View {
        @Bindable var bridge: ObjectCaptureBridge

        public init(bridge: ObjectCaptureBridge) {
            self.bridge = bridge
        }

        public var body: some View {
            Color.black
        }
    }
#endif
