import CryptoKit
import Foundation
import Observation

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
        _ = try await Task.detached(priority: .utility) {
            try MultipartFileBuilder.writeMultipartFile(package: package, boundary: boundary, to: payloadFileURL)
        }.value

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
        _ = try await Task.detached(priority: .utility) {
            try MultipartFileBuilder.writeMultipartFile(package: package, boundary: boundary, to: payloadFileURL)
        }.value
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

/// Synchronously pins posed keyframe JPEGs into an immutable per-job APFS hard-link snapshot directory
/// (`FileManager.linkItem`, zero extra APFS storage bytes, `copyItem` fallback) at enqueue time so queued
/// background Forma/APS uploads remain 100% immune to subsequent live scan edits or scan deletion.
enum KeyframeSnapshotStager {
    static func stageImmutableKeyframes(
        keyframes: [PosedKeyframe],
        sourceDirectoryURL: URL?,
        jobID: UUID
    ) -> URL? {
        guard !keyframes.isEmpty, let srcDir = sourceDirectoryURL else { return nil }
        let fm = FileManager.default
        let snapshotDir = fm.temporaryDirectory
            .appendingPathComponent("PCSKeyframeSnapshots", isDirectory: true)
            .appendingPathComponent(jobID.uuidString, isDirectory: true)
        do {
            try fm.createDirectory(at: snapshotDir, withIntermediateDirectories: true)
        } catch {
            return nil
        }

        var stagedCount = 0
        for kf in keyframes {
            let srcURL = srcDir.appendingPathComponent(kf.filename)
            guard fm.fileExists(atPath: srcURL.path) else { continue }
            let dstURL = snapshotDir.appendingPathComponent(kf.filename)
            if fm.fileExists(atPath: dstURL.path) {
                try? fm.removeItem(at: dstURL)
            }
            if (try? fm.linkItem(at: srcURL, to: dstURL)) != nil {
                stagedCount += 1
            } else if (try? fm.copyItem(at: srcURL, to: dstURL)) != nil {
                stagedCount += 1
            }
        }

        if stagedCount == 0 {
            try? fm.removeItem(at: snapshotDir)
            return nil
        }
        return snapshotDir
    }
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
        let stagedKeyframeDir = KeyframeSnapshotStager.stageImmutableKeyframes(
            keyframes: input.keyframes,
            sourceDirectoryURL: input.keyframeDirectoryURL,
            jobID: jobID
        )
        let isolatedInput = stagedKeyframeDir != nil
            ? input.withKeyframeDirectoryURL(stagedKeyframeDir)
            : input

        let job = UploadJob(
            id: jobID,
            scanID: isolatedInput.scanMetadata.id,
            scanName: isolatedInput.scanMetadata.name,
            formats: isolatedInput.formats,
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
            await executeUpload(
                jobID: jobID,
                input: isolatedInput,
                stagedKeyframeDir: stagedKeyframeDir,
                config: config,
                transport: transport
            )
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
        stagedKeyframeDir: URL?,
        config: UploadDestinationConfig,
        transport: UploadTransport
    ) async {
        defer {
            if let stagedKeyframeDir {
                try? FileManager.default.removeItem(at: stagedKeyframeDir)
            }
        }
        do {
            let package = try await Task.detached(priority: .utility) {
                try ScanUploadPackage.build(input: input)
            }.value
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
