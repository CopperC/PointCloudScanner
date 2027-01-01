import CryptoKit
import Foundation
import Observation

public struct UploadArtifactManifest: Codable, Equatable, Sendable {
    public let format: String
    public let filename: String
    public let mimeType: String
    public let byteCount: Int
    public let sha256Hex: String

    public init(format: ExportFormat, filename: String, mimeType: String, byteCount: Int, sha256Hex: String) {
        self.format = format.rawValue
        self.filename = filename
        self.mimeType = mimeType
        self.byteCount = byteCount
        self.sha256Hex = sha256Hex
    }

    public init(rawFormat: String, filename: String, mimeType: String, byteCount: Int, sha256Hex: String) {
        format = rawFormat
        self.filename = filename
        self.mimeType = mimeType
        self.byteCount = byteCount
        self.sha256Hex = sha256Hex
    }
}

public struct ScanUploadManifest: Codable, Equatable, Sendable {
    public let schemaVersion: String
    public let scanID: UUID
    public let scanName: String
    public let createdAt: Date
    public let deviceModel: String
    public let isSimulated: Bool
    public let coordinateSystem: String
    public let spatialReference: SpatialReferenceSystem
    public let lmvRefPointTransform: [Double]
    public let arkitToTargetTransform: [Double]
    public let voxelSizeMeters: Float
    public let pointCount: Int
    public let bounds: BoundingBox3D
    public let jobsite: JobsiteMetadata
    public let captureQuality: CaptureQualitySummary?
    public let measurements: [Measurement3D]
    public let groups: [PointGroup]
    public let relationships: [SpatialRelationship]
    public let structuralEdges: [StructuralEdge3D]
    public let structuralCorners: [StructuralCorner3D]
    public let wallOpenings: [WallOpening3D]
    public let mepRuns: [MEPRunPrimitive3D]
    public let mepBanks: [MEPBank3D]
    public let penetrations: [Penetration3D]
    public let keyframes: [PosedKeyframe]
    public let topologySummary: SceneTopologySummary?
    public let artifacts: [UploadArtifactManifest]
}

public struct ScanUploadPackage: Sendable {
    public let packageDirectory: URL
    public let manifestURL: URL
    public let manifest: ScanUploadManifest
    public let artifactURLs: [URL]

    public var totalByteCount: Int {
        manifest.artifacts.reduce(0) { $0 + $1.byteCount }
    }

    public struct PackageInput: Sendable {
        public let scanMetadata: ScanMetadata
        public let points: [PointVertex]
        public let labels: [UInt8]?
        public let measurements: [Measurement3D]
        public let groups: [PointGroup]
        public let wallOpenings: [WallOpening3D]
        public let mepRuns: [MEPRunPrimitive3D]
        public let keyframes: [PosedKeyframe]
        public let keyframeDirectoryURL: URL?
        public let topologyGraph: SceneTopologyGraph?
        public let mesh: ReconstructedMesh?
        public let meshTextureJPEG: Data?
        public let roomPlanPriors: [RoomPlanPriorObject]
        public let formats: [ExportFormat]
        public let stagingRoot: URL?

        public init(
            scanMetadata: ScanMetadata,
            points: [PointVertex],
            labels: [UInt8]? = nil,
            measurements: [Measurement3D] = [],
            groups: [PointGroup] = [],
            wallOpenings: [WallOpening3D] = [],
            mepRuns: [MEPRunPrimitive3D] = [],
            keyframes: [PosedKeyframe] = [],
            keyframeDirectoryURL: URL? = nil,
            topologyGraph: SceneTopologyGraph? = nil,
            mesh: ReconstructedMesh? = nil,
            meshTextureJPEG: Data? = nil,
            roomPlanPriors: [RoomPlanPriorObject] = [],
            formats: [ExportFormat],
            stagingRoot: URL? = nil
        ) {
            self.scanMetadata = scanMetadata
            self.points = points
            self.labels = labels
            self.measurements = measurements
            self.groups = groups
            self.wallOpenings = wallOpenings
            self.mepRuns = mepRuns
            self.keyframes = keyframes
            self.keyframeDirectoryURL = keyframeDirectoryURL
            self.topologyGraph = topologyGraph
            self.mesh = mesh
            self.meshTextureJPEG = meshTextureJPEG
            self.roomPlanPriors = roomPlanPriors
            self.formats = formats
            self.stagingRoot = stagingRoot
        }
    }

    public static func build(input: PackageInput) throws -> ScanUploadPackage {
        let scanMetadata = input.scanMetadata
        let root: URL = if let stagingRoot = input.stagingRoot {
            stagingRoot
        } else {
            FileManager.default.temporaryDirectory
                .appendingPathComponent("ScanUploadStaging", isDirectory: true)
        }
        let packageDir = root.appendingPathComponent("\(scanMetadata.id.uuidString)-\(UUID().uuidString.prefix(8))", isDirectory: true)
        try FileManager.default.createDirectory(at: packageDir, withIntermediateDirectories: true)

        let bounds = BoundingBox3D.compute(from: input.points)
        let floorY = StructuralIntersectionEngine.finishedFloorElevation(from: input.groups, fallbackMinY: bounds.minY)
        let edges = StructuralIntersectionEngine.computeEdges(from: input.groups)
        let corners = StructuralIntersectionEngine.computeCorners(from: input.groups, floorElevationY: floorY)
        let banks = MEPPrimitiveEngine.detectParallelBanks(from: input.mepRuns)
        let penetrations = MEPPrimitiveEngine.detectPenetrations(
            runs: input.mepRuns,
            hostGroups: input.groups,
            floorElevationY: floorY
        )

        let bimContext = BIMExportContext(
            metadata: scanMetadata,
            groups: input.groups,
            openings: input.wallOpenings,
            mepRuns: input.mepRuns,
            penetrations: penetrations
        )

        let chosenFormats = input.formats.isEmpty ? [.plyBinary] : input.formats
        var artifactManifests: [UploadArtifactManifest] = []
        var artifactURLs: [URL] = []

        for format in chosenFormats {
            let exported: ExportResult = if format == .ifc || format == .step {
                try PointCloudExportService.exportBIM(
                    context: bimContext,
                    format: format,
                    directory: packageDir
                )
            } else if format == .obj || format == .usdz, let mesh = input.mesh, !mesh.isEmpty {
                try PointCloudExportService.exportWithMesh(
                    points: input.points,
                    metadata: scanMetadata,
                    format: format,
                    directory: packageDir,
                    meshPayload: MeshExportPayload(mesh: mesh, textureJPEGData: input.meshTextureJPEG)
                )
            } else {
                try PointCloudExportService.export(
                    points: input.points,
                    labels: input.labels,
                    metadata: scanMetadata,
                    format: format,
                    directory: packageDir
                )
            }
            artifactURLs.append(exported.fileURL)
            artifactManifests.append(
                UploadArtifactManifest(
                    format: format,
                    filename: exported.fileURL.lastPathComponent,
                    mimeType: format.mimeType,
                    byteCount: exported.byteCount,
                    sha256Hex: exported.sha256Hex
                )
            )
        }

        // Copy posed keyframe JPEGs into staging package with SHA-256 verification
        if let kfDir = input.keyframeDirectoryURL {
            for kf in input.keyframes {
                let srcURL = kfDir.appendingPathComponent(kf.filename)
                guard FileManager.default.fileExists(atPath: srcURL.path) else { continue }
                let dstURL = packageDir.appendingPathComponent(kf.filename)
                if FileManager.default.fileExists(atPath: dstURL.path) {
                    try FileManager.default.removeItem(at: dstURL)
                }
                try FileManager.default.copyItem(at: srcURL, to: dstURL)
                let data = try Data(contentsOf: dstURL)
                let sha = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
                artifactURLs.append(dstURL)
                artifactManifests.append(
                    UploadArtifactManifest(
                        rawFormat: "keyframe_jpeg",
                        filename: kf.filename,
                        mimeType: "image/jpeg",
                        byteCount: data.count,
                        sha256Hex: sha
                    )
                )
            }
        }

        // Emit standalone `crs.wkt2` sidecar artifact with verified SHA-256 for Forma Data Management / APS
        let wktData = Data(scanMetadata.spatialReference.wkt2.utf8)
        let wktURL = packageDir.appendingPathComponent("crs.wkt2")
        try wktData.write(to: wktURL, options: .atomic)
        let wktSHA = SHA256.hash(data: wktData).map { String(format: "%02x", $0) }.joined()
        artifactURLs.append(wktURL)
        artifactManifests.append(
            UploadArtifactManifest(
                rawFormat: "wkt2",
                filename: "crs.wkt2",
                mimeType: "text/plain",
                byteCount: wktData.count,
                sha256Hex: wktSHA
            )
        )

        // Emit compact holistic `topology.json` sidecar artifact when available
        let manifestEncoder = JSONEncoder()
        manifestEncoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        manifestEncoder.dateEncodingStrategy = .iso8601
        if let topo = input.topologyGraph {
            let topoData = try manifestEncoder.encode(topo)
            let topoURL = packageDir.appendingPathComponent("topology.json")
            try topoData.write(to: topoURL, options: .atomic)
            let topoSHA = SHA256.hash(data: topoData).map { String(format: "%02x", $0) }.joined()
            artifactURLs.append(topoURL)
            artifactManifests.append(
                UploadArtifactManifest(
                    rawFormat: "scene_topology_json",
                    filename: "topology.json",
                    mimeType: "application/json",
                    byteCount: topoData.count,
                    sha256Hex: topoSHA
                )
            )
        }

        // Emit optional reconstructed mesh (`mesh.bin`), texture atlas, and RoomPlan priors
        if let mesh = input.mesh, !mesh.isEmpty {
            let meshURL = packageDir.appendingPathComponent("mesh.bin")
            try BinaryMeshIO.write(mesh, to: meshURL)
            let meshData = try Data(contentsOf: meshURL)
            let meshSHA = SHA256.hash(data: meshData).map { String(format: "%02x", $0) }.joined()
            artifactURLs.append(meshURL)
            artifactManifests.append(
                UploadArtifactManifest(
                    rawFormat: "scene_mesh_bin",
                    filename: "mesh.bin",
                    mimeType: "application/octet-stream",
                    byteCount: meshData.count,
                    sha256Hex: meshSHA
                )
            )
        }
        if let texData = input.meshTextureJPEG {
            let texURL = packageDir.appendingPathComponent("mesh_texture.jpg")
            try texData.write(to: texURL, options: .atomic)
            let texSHA = SHA256.hash(data: texData).map { String(format: "%02x", $0) }.joined()
            artifactURLs.append(texURL)
            artifactManifests.append(
                UploadArtifactManifest(
                    rawFormat: "mesh_texture_jpeg",
                    filename: "mesh_texture.jpg",
                    mimeType: "image/jpeg",
                    byteCount: texData.count,
                    sha256Hex: texSHA
                )
            )
        }
        if !input.roomPlanPriors.isEmpty {
            let rpData = try manifestEncoder.encode(input.roomPlanPriors)
            let rpURL = packageDir.appendingPathComponent("roomplan_priors.json")
            try rpData.write(to: rpURL, options: .atomic)
            let rpSHA = SHA256.hash(data: rpData).map { String(format: "%02x", $0) }.joined()
            artifactURLs.append(rpURL)
            artifactManifests.append(
                UploadArtifactManifest(
                    rawFormat: "roomplan_priors_json",
                    filename: "roomplan_priors.json",
                    mimeType: "application/json",
                    byteCount: rpData.count,
                    sha256Hex: rpSHA
                )
            )
        }

        let inferredRelationships = SpatialRelationshipEngine.inferRelationships(
            between: input.groups,
            mepRuns: input.mepRuns,
            banks: banks,
            penetrations: penetrations
        )

        let manifest = ScanUploadManifest(
            schemaVersion: "1.6",
            scanID: scanMetadata.id,
            scanName: scanMetadata.name,
            createdAt: scanMetadata.createdAt,
            deviceModel: scanMetadata.deviceModel,
            isSimulated: scanMetadata.isSimulated,
            coordinateSystem: scanMetadata.coordinateSystem,
            spatialReference: scanMetadata.spatialReference,
            lmvRefPointTransform: scanMetadata.spatialReference.zUpToTargetMatrix4x4(),
            arkitToTargetTransform: scanMetadata.spatialReference.arkitToTargetMatrix4x4(),
            voxelSizeMeters: scanMetadata.voxelSizeMeters,
            pointCount: input.points.count,
            bounds: bounds,
            jobsite: scanMetadata.jobsite,
            captureQuality: scanMetadata.captureQuality,
            measurements: input.measurements,
            groups: input.groups,
            relationships: inferredRelationships,
            structuralEdges: edges,
            structuralCorners: corners,
            wallOpenings: input.wallOpenings,
            mepRuns: input.mepRuns,
            mepBanks: banks,
            penetrations: penetrations,
            keyframes: input.keyframes,
            topologySummary: input.topologyGraph?.summary,
            artifacts: artifactManifests
        )

        let manifestData = try manifestEncoder.encode(manifest)
        let manifestURL = packageDir.appendingPathComponent("manifest.json")
        try manifestData.write(to: manifestURL, options: .atomic)

        return ScanUploadPackage(
            packageDirectory: packageDir,
            manifestURL: manifestURL,
            manifest: manifest,
            artifactURLs: artifactURLs
        )
    }

    /// Convenience wrapper preserving concise call sites.
    public static func build(
        scanMetadata: ScanMetadata,
        points: [PointVertex],
        labels: [UInt8]? = nil,
        measurements: [Measurement3D],
        groups: [PointGroup] = [],
        wallOpenings: [WallOpening3D] = [],
        formats: [ExportFormat],
        stagingRoot: URL? = nil
    ) throws -> ScanUploadPackage {
        try build(
            input: PackageInput(
                scanMetadata: scanMetadata,
                points: points,
                labels: labels,
                measurements: measurements,
                groups: groups,
                wallOpenings: wallOpenings,
                formats: formats,
                stagingRoot: stagingRoot
            )
        )
    }
}

/// Streams multipart/form-data payloads directly to disk via `FileHandle` so huge scans
/// and 12 MP posed keyframes upload with constant low RAM footprint.
public enum MultipartFileBuilder {
    public static func writeMultipartFile(
        package: ScanUploadPackage,
        boundary: String,
        to outputURL: URL
    ) throws -> Int64 {
        FileManager.default.createFile(atPath: outputURL.path, contents: nil)
        let handle = try FileHandle(forWritingTo: outputURL)
        defer { try? handle.close() }

        func writeData(_ data: Data) throws {
            try handle.write(contentsOf: data)
        }

        func streamFileField(name: String, filename: String, mimeType: String, fileURL: URL) throws {
            let header = "--\(boundary)\r\n" +
                "Content-Disposition: form-data; name=\"\(name)\"; filename=\"\(filename)\"\r\n" +
                "Content-Type: \(mimeType)\r\n\r\n"
            try writeData(Data(header.utf8))

            let reader = try FileHandle(forReadingFrom: fileURL)
            defer { try? reader.close() }
            while let chunk = try reader.read(upToCount: 65536), !chunk.isEmpty {
                try writeData(chunk)
            }
            try writeData(Data("\r\n".utf8))
        }

        try streamFileField(
            name: "manifest",
            filename: "manifest.json",
            mimeType: "application/json",
            fileURL: package.manifestURL
        )

        for artifact in package.manifest.artifacts {
            let fileURL = package.packageDirectory.appendingPathComponent(artifact.filename)
            guard FileManager.default.fileExists(atPath: fileURL.path) else { continue }
            let fieldName = artifact.format == "keyframe_jpeg" ? "keyframes" : "files"
            try streamFileField(
                name: fieldName,
                filename: artifact.filename,
                mimeType: artifact.mimeType,
                fileURL: fileURL
            )
        }

        try writeData(Data("--\(boundary)--\r\n".utf8))

        let attrs = try FileManager.default.attributesOfItem(atPath: outputURL.path)
        return (attrs[.size] as? NSNumber)?.int64Value ?? 0
    }
}

public enum UploadDestinationMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case mockLocal = "Mock Pipeline (Local)"
    case backgroundHTTP = "Background HTTP (Field Resilient)"
    case httpMultipart = "Custom HTTP Endpoint"

    public var id: String { rawValue }
}

public struct UploadDestinationConfig: Codable, Equatable, Sendable {
    public var mode: UploadDestinationMode
    public var endpointURLString: String
    public var authBearerToken: String

    public init(
        mode: UploadDestinationMode = .mockLocal,
        endpointURLString: String = "https://api.example.com/v1/pointclouds/upload",
        authBearerToken: String = ""
    ) {
        self.mode = mode
        self.endpointURLString = endpointURLString
        self.authBearerToken = authBearerToken
    }
}

public struct UploadReceipt: Equatable, Sendable {
    public let remoteJobID: String
    public let uploadedAt: Date
    public let verifiedArtifactCount: Int
    public let totalBytes: Int
}

public protocol UploadTransport: Sendable {
    func upload(
        package: ScanUploadPackage,
        config: UploadDestinationConfig,
        onProgress: @escaping @Sendable (Double) -> Void
    ) async throws -> UploadReceipt
}

public enum UploadPipelineError: Error, LocalizedError, Sendable {
    case invalidEndpointURL(String)
    case httpFailure(statusCode: Int)
    case checksumVerificationFailed(String)

    public var errorDescription: String? {
        switch self {
        case let .invalidEndpointURL(raw):
            "Invalid upload endpoint URL: \(raw)"
        case let .httpFailure(code):
            "Upload failed with HTTP status \(code)."
        case let .checksumVerificationFailed(file):
            "SHA-256 checksum mismatch for \(file)."
        }
    }
}

/// Validates manifest + SHA-256 checksums locally and simulates staged upload progress.
public struct MockUploadTransport: UploadTransport {
    public let stepDelayNanoseconds: UInt64

    public init(stepDelayNanoseconds: UInt64 = 180_000_000) {
        self.stepDelayNanoseconds = stepDelayNanoseconds
    }

    public func upload(
        package: ScanUploadPackage,
        config: UploadDestinationConfig,
        onProgress: @escaping @Sendable (Double) -> Void
    ) async throws -> UploadReceipt {
        let totalSteps = max(1, package.manifest.artifacts.count + 1)
        for (idx, artifact) in package.manifest.artifacts.enumerated() {
            let fileURL = package.packageDirectory.appendingPathComponent(artifact.filename)
            let data = try Data(contentsOf: fileURL)
            let actualHash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
            guard actualHash == artifact.sha256Hex else {
                throw UploadPipelineError.checksumVerificationFailed(artifact.filename)
            }
            if stepDelayNanoseconds > 0 {
                try await Task.sleep(nanoseconds: stepDelayNanoseconds)
            }
            onProgress(Double(idx + 1) / Double(totalSteps))
        }

        if stepDelayNanoseconds > 0 {
            try await Task.sleep(nanoseconds: stepDelayNanoseconds)
        }
        onProgress(1.0)

        return UploadReceipt(
            remoteJobID: "stage2-\(package.manifest.scanID.uuidString.prefix(8).lowercased())",
            uploadedAt: Date(),
            verifiedArtifactCount: package.manifest.artifacts.count,
            totalBytes: package.totalByteCount
        )
    }
}

/// Production-ready foreground HTTP multipart uploader (uses disk-streamed multipart file).
public struct HTTPMultipartUploadTransport: UploadTransport {
    public init() {}

    public func upload(
        package: ScanUploadPackage,
        config: UploadDestinationConfig,
        onProgress: @escaping @Sendable (Double) -> Void
    ) async throws -> UploadReceipt {
        guard let url = URL(string: config.endpointURLString), url.scheme?.hasPrefix("http") == true else {
            throw UploadPipelineError.invalidEndpointURL(config.endpointURLString)
        }

        let boundary = "Boundary-\(UUID().uuidString)"
        let payloadFileURL = package.packageDirectory.appendingPathComponent("upload_\(UUID().uuidString.prefix(8)).multipart")
        defer { try? FileManager.default.removeItem(at: payloadFileURL) }
        _ = try MultipartFileBuilder.writeMultipartFile(package: package, boundary: boundary, to: payloadFileURL)

        onProgress(0.25)

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        if !config.authBearerToken.isEmpty {
            request.setValue("Bearer \(config.authBearerToken)", forHTTPHeaderField: "Authorization")
        }

        let (_, response) = try await URLSession.shared.upload(for: request, fromFile: payloadFileURL)
        guard let http = response as? HTTPURLResponse, (200 ..< 300).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw UploadPipelineError.httpFailure(statusCode: code)
        }

        onProgress(1.0)
        return UploadReceipt(
            remoteJobID: http.value(forHTTPHeaderField: "X-Job-Id") ?? UUID().uuidString,
            uploadedAt: Date(),
            verifiedArtifactCount: package.manifest.artifacts.count,
            totalBytes: package.totalByteCount
        )
    }
}

private final class BackgroundUploadSessionDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    private let onProgress: @Sendable (Double) -> Void
    private var continuation: CheckedContinuation<URLResponse?, Error>?
    private var completed = false

    init(
        onProgress: @escaping @Sendable (Double) -> Void,
        continuation: CheckedContinuation<URLResponse?, Error>
    ) {
        self.onProgress = onProgress
        self.continuation = continuation
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didSendBodyData bytesSent: Int64,
        totalBytesSent: Int64,
        totalBytesExpectedToSend: Int64
    ) {
        guard totalBytesExpectedToSend > 0 else { return }
        let fraction = min(0.99, Double(totalBytesSent) / Double(totalBytesExpectedToSend))
        onProgress(fraction)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard !completed, let cont = continuation else { return }
        completed = true
        continuation = nil
        if let error {
            cont.resume(throwing: error)
        } else {
            cont.resume(returning: task.response)
        }
        session.finishTasksAndInvalidate()
    }
}

/// Field-resilient background `URLSession` uploader backed by a streamed `.multipart` file on disk.
/// Survives app backgrounding and spotty jobsite LTE/5G connectivity (`waitsForConnectivity = true`).
public struct BackgroundFileUploadTransport: UploadTransport {
    public init() {}

    public func upload(
        package: ScanUploadPackage,
        config: UploadDestinationConfig,
        onProgress: @escaping @Sendable (Double) -> Void
    ) async throws -> UploadReceipt {
        guard let url = URL(string: config.endpointURLString), url.scheme?.hasPrefix("http") == true else {
            throw UploadPipelineError.invalidEndpointURL(config.endpointURLString)
        }

        let boundary = "Boundary-\(UUID().uuidString)"
        let payloadFileURL = package.packageDirectory.appendingPathComponent("bg_upload_\(UUID().uuidString.prefix(8)).multipart")
        _ = try MultipartFileBuilder.writeMultipartFile(package: package, boundary: boundary, to: payloadFileURL)
        defer { try? FileManager.default.removeItem(at: payloadFileURL) }

        onProgress(0.1)

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        if !config.authBearerToken.isEmpty {
            request.setValue("Bearer \(config.authBearerToken)", forHTTPHeaderField: "Authorization")
        }

        let identifier = "com.appdev.PointCloudScanner.bgUpload.\(UUID().uuidString.prefix(8))"
        let sessionConfig = URLSessionConfiguration.background(withIdentifier: identifier)
        sessionConfig.waitsForConnectivity = true
        sessionConfig.isDiscretionary = false
        sessionConfig.sessionSendsLaunchEvents = true

        let response: URLResponse? = try await withCheckedThrowingContinuation { continuation in
            let delegate = BackgroundUploadSessionDelegate(onProgress: onProgress, continuation: continuation)
            let session = URLSession(configuration: sessionConfig, delegate: delegate, delegateQueue: nil)
            let task = session.uploadTask(with: request, fromFile: payloadFileURL)
            task.resume()
        }

        guard let http = response as? HTTPURLResponse, (200 ..< 300).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw UploadPipelineError.httpFailure(statusCode: code)
        }

        onProgress(1.0)
        return UploadReceipt(
            remoteJobID: http.value(forHTTPHeaderField: "X-Job-Id") ?? UUID().uuidString,
            uploadedAt: Date(),
            verifiedArtifactCount: package.manifest.artifacts.count,
            totalBytes: package.totalByteCount
        )
    }
}

public enum UploadJobStatus: Equatable, Sendable {
    case packaging
    case uploading(Double)
    case completed(UploadReceipt)
    case failed(String)
}

public struct UploadJob: Identifiable, Sendable {
    public let id: UUID
    public let scanID: UUID
    public let scanName: String
    public let formats: [ExportFormat]
    public var status: UploadJobStatus
    public var manifest: ScanUploadManifest?
    public let createdAt: Date
}

@MainActor
@Observable
public final class UploadQueueManager {
    public var destinationConfig = UploadDestinationConfig()
    public private(set) var jobs: [UploadJob] = []

    private let mockTransport: UploadTransport
    private let httpTransport: UploadTransport
    private let backgroundTransport: UploadTransport

    public init(
        mockTransport: UploadTransport = MockUploadTransport(),
        httpTransport: UploadTransport = HTTPMultipartUploadTransport(),
        backgroundTransport: UploadTransport = BackgroundFileUploadTransport()
    ) {
        self.mockTransport = mockTransport
        self.httpTransport = httpTransport
        self.backgroundTransport = backgroundTransport
    }

    public var activeCount: Int {
        jobs.filter {
            switch $0.status {
            case .packaging, .uploading: true
            case .completed, .failed: false
            }
        }.count
    }

    @discardableResult
    public func enqueueUpload(input: ScanUploadPackage.PackageInput) -> UUID {
        let jobID = UUID()
        let job = UploadJob(
            id: jobID,
            scanID: input.scanMetadata.id,
            scanName: input.scanMetadata.name,
            formats: input.formats,
            status: .packaging,
            manifest: nil,
            createdAt: Date()
        )
        jobs.insert(job, at: 0)

        let config = destinationConfig
        let transport: UploadTransport = switch config.mode {
        case .mockLocal: mockTransport
        case .backgroundHTTP: backgroundTransport
        case .httpMultipart: httpTransport
        }

        Task {
            await executeUpload(jobID: jobID, input: input, config: config, transport: transport)
        }
        return jobID
    }

    @discardableResult
    public func enqueueUpload(
        metadata: ScanMetadata,
        points: [PointVertex],
        labels: [UInt8]? = nil,
        measurements: [Measurement3D],
        groups: [PointGroup] = [],
        wallOpenings: [WallOpening3D] = [],
        formats: [ExportFormat]
    ) -> UUID {
        enqueueUpload(
            input: ScanUploadPackage.PackageInput(
                scanMetadata: metadata,
                points: points,
                labels: labels,
                measurements: measurements,
                groups: groups,
                wallOpenings: wallOpenings,
                formats: formats
            )
        )
    }

    private func executeUpload(
        jobID: UUID,
        input: ScanUploadPackage.PackageInput,
        config: UploadDestinationConfig,
        transport: UploadTransport
    ) async {
        do {
            let package = try ScanUploadPackage.build(input: input)
            updateJob(jobID) { job in
                job.manifest = package.manifest
                job.status = .uploading(0.05)
            }

            let receipt = try await transport.upload(package: package, config: config) { [weak self] progress in
                Task { @MainActor in
                    self?.updateJob(jobID) { job in
                        job.status = .uploading(progress)
                    }
                }
            }

            updateJob(jobID) { job in
                job.status = .completed(receipt)
            }
        } catch {
            updateJob(jobID) { job in
                job.status = .failed(error.localizedDescription)
            }
        }
    }

    private func updateJob(_ id: UUID, mutate: (inout UploadJob) -> Void) {
        guard let idx = jobs.firstIndex(where: { $0.id == id }) else { return }
        mutate(&jobs[idx])
    }
}
