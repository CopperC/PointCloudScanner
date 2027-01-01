import Foundation

public enum ScanStorageError: Error, LocalizedError, Sendable {
    case invalidBinaryHeader
    case corruptedPointBuffer(expectedBytes: Int, actualBytes: Int)
    case scanNotFound(UUID)

    public var errorDescription: String? {
        switch self {
        case .invalidBinaryHeader:
            "The point cloud binary file has an invalid header."
        case let .corruptedPointBuffer(expected, actual):
            "Point buffer size mismatch (expected \(expected) bytes, found \(actual))."
        case let .scanNotFound(id):
            "Scan \(id.uuidString) could not be found."
        }
    }
}

public enum BinaryPointIO {
    private static let magic: UInt32 = 0x4353_4350 // "PCSC" little-endian
    private static let formatVersion: UInt32 = 1
    private static let headerSize = 16

    public static func write(_ points: [PointVertex], to url: URL) throws {
        var data = Data(capacity: headerSize + points.count * MemoryLayout<PointVertex>.stride)
        var magicLE = magic.littleEndian
        var versionLE = formatVersion.littleEndian
        var countLE = UInt64(points.count).littleEndian

        withUnsafeBytes(of: &magicLE) { data.append(contentsOf: $0) }
        withUnsafeBytes(of: &versionLE) { data.append(contentsOf: $0) }
        withUnsafeBytes(of: &countLE) { data.append(contentsOf: $0) }

        points.withUnsafeBytes { rawBuffer in
            data.append(contentsOf: rawBuffer)
        }

        try data.write(to: url, options: .atomic)
    }

    public static func read(from url: URL) throws -> [PointVertex] {
        let data = try Data(contentsOf: url)
        guard data.count >= headerSize else {
            throw ScanStorageError.invalidBinaryHeader
        }

        let headerMagic: UInt32 = data.withUnsafeBytes { raw in
            UInt32(littleEndian: raw.load(fromByteOffset: 0, as: UInt32.self))
        }
        let version: UInt32 = data.withUnsafeBytes { raw in
            UInt32(littleEndian: raw.load(fromByteOffset: 4, as: UInt32.self))
        }
        let count: UInt64 = data.withUnsafeBytes { raw in
            UInt64(littleEndian: raw.load(fromByteOffset: 8, as: UInt64.self))
        }

        guard headerMagic == magic, version == formatVersion else {
            throw ScanStorageError.invalidBinaryHeader
        }

        let expectedPayload = Int(count) * MemoryLayout<PointVertex>.stride
        let actualPayload = data.count - headerSize
        guard actualPayload == expectedPayload else {
            throw ScanStorageError.corruptedPointBuffer(expectedBytes: expectedPayload, actualBytes: actualPayload)
        }

        if count == 0 { return [] }

        return data.withUnsafeBytes { raw -> [PointVertex] in
            let base = raw.baseAddress!.advanced(by: headerSize)
            let typed = base.bindMemory(to: PointVertex.self, capacity: Int(count))
            return Array(UnsafeBufferPointer(start: typed, count: Int(count)))
        }
    }
}

/// Manages `.pcscan` bundles on disk.
public struct ScanBundleStore: Sendable {
    public let rootDirectory: URL

    public init(rootDirectory: URL? = nil) {
        if let rootDirectory {
            self.rootDirectory = rootDirectory
        } else {
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            self.rootDirectory = docs.appendingPathComponent("Scans", isDirectory: true)
        }
    }

    public func bundleURL(for id: UUID) -> URL {
        rootDirectory.appendingPathComponent("\(id.uuidString).pcscan", isDirectory: true)
    }

    public func metadataURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("metadata.json")
    }

    public func rawPointsURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("points_raw.bin")
    }

    public func editedPointsURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("points_edited.bin")
    }

    public func measurementsURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("measurements.json")
    }

    public func labelsURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("labels.bin")
    }

    public func groupIndicesURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("group_ids.bin")
    }

    public func groupsURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("groups.json")
    }

    public func openingsURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("openings.json")
    }

    public func mepRunsURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("mep_runs.json")
    }

    public func penetrationProfilesURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("penetration_bim.json")
    }

    public func suppressedPenetrationsURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("suppressed_penetrations.json")
    }

    public func keyframesDirectoryURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("keyframes", isDirectory: true)
    }

    public func keyframesMetadataURL(for id: UUID) -> URL {
        keyframesDirectoryURL(for: id).appendingPathComponent("keyframes.json")
    }

    public func keyframeImageURL(for id: UUID, filename: String) -> URL {
        keyframesDirectoryURL(for: id).appendingPathComponent(filename)
    }

    public func thumbnailURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("thumbnail.png")
    }

    public func crsURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("crs.json")
    }

    public func wkt2URL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("crs.wkt2")
    }

    public func topologyURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("topology.json")
    }

    public func meshURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("mesh.bin")
    }

    public func meshTextureURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("mesh_texture.jpg")
    }

    public func roomPlanPriorsURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("roomplan_priors.json")
    }

    public func worldMapURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("worldmap.arworldmap")
    }

    private func ensureRootExists() throws {
        try FileManager.default.createDirectory(at: rootDirectory, withIntermediateDirectories: true)
    }

    private func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    private func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    public func listScans() throws -> [ScanMetadata] {
        try ensureRootExists()
        let contents = try FileManager.default.contentsOfDirectory(
            at: rootDirectory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )
        let decoder = makeDecoder()
        var results: [ScanMetadata] = []
        for url in contents where url.pathExtension == "pcscan" {
            let metaURL = url.appendingPathComponent("metadata.json")
            guard let data = try? Data(contentsOf: metaURL),
                  let metadata = try? decoder.decode(ScanMetadata.self, from: data) else {
                continue
            }
            results.append(metadata)
        }
        return results.sorted { $0.createdAt > $1.createdAt }
    }

    @discardableResult
    public func saveNewScan(
        name: String,
        points: [PointVertex],
        voxelSizeMeters: Float,
        deviceModel: String,
        isSimulated: Bool,
        measurements: [Measurement3D] = [],
        jobsite: JobsiteMetadata = JobsiteMetadata()
    ) throws -> ScanMetadata {
        try ensureRootExists()
        let id = UUID()
        let bundle = bundleURL(for: id)
        try FileManager.default.createDirectory(at: bundle, withIntermediateDirectories: true)

        let bounds = BoundingBox3D.compute(from: points)
        let metadata = ScanMetadata(
            id: id,
            name: name,
            deviceModel: deviceModel,
            isSimulated: isSimulated,
            voxelSizeMeters: voxelSizeMeters,
            rawPointCount: points.count,
            editedPointCount: points.count,
            bounds: bounds,
            jobsite: jobsite
        )

        try BinaryPointIO.write(points, to: rawPointsURL(for: id))
        try BinaryPointIO.write(points, to: editedPointsURL(for: id))
        try saveMetadata(metadata)
        try saveSpatialReference(metadata.spatialReference, for: id)
        try saveMeasurements(measurements, for: id)
        if let thumbData = ScanThumbnailRenderer.renderPNG(points: points) {
            try? saveThumbnail(thumbData, for: id)
        }
        return metadata
    }

    public func saveMetadata(_ metadata: ScanMetadata) throws {
        let data = try makeEncoder().encode(metadata)
        try data.write(to: metadataURL(for: metadata.id), options: .atomic)
    }

    public func loadMetadata(for id: UUID) throws -> ScanMetadata {
        let url = metadataURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw ScanStorageError.scanNotFound(id)
        }
        let data = try Data(contentsOf: url)
        return try makeDecoder().decode(ScanMetadata.self, from: data)
    }

    public func loadEditedPoints(for id: UUID) throws -> [PointVertex] {
        try BinaryPointIO.read(from: editedPointsURL(for: id))
    }

    public func loadRawPoints(for id: UUID) throws -> [PointVertex] {
        try BinaryPointIO.read(from: rawPointsURL(for: id))
    }

    @discardableResult
    public func saveEditedPoints(_ points: [PointVertex], for id: UUID) throws -> ScanMetadata {
        var metadata = try loadMetadata(for: id)
        try BinaryPointIO.write(points, to: editedPointsURL(for: id))
        metadata.editedPointCount = points.count
        metadata.bounds = BoundingBox3D.compute(from: points)
        metadata.updatedAt = Date()
        try saveMetadata(metadata)
        if let thumbData = ScanThumbnailRenderer.renderPNG(points: points) {
            try? saveThumbnail(thumbData, for: id)
        }
        return metadata
    }

    @discardableResult
    public func resetToRaw(for id: UUID) throws -> (metadata: ScanMetadata, points: [PointVertex]) {
        let raw = try loadRawPoints(for: id)
        let metadata = try saveEditedPoints(raw, for: id)
        try saveLabels(Array(repeating: SemanticClass.unclassified.rawValue, count: raw.count), for: id)
        try saveGroupIndices(Array(repeating: 0, count: raw.count), for: id)
        try saveGroups([], for: id)
        try saveOpenings([], for: id)
        try saveMEPRuns([], for: id)
        try savePenetrationProfiles([:], for: id)
        try saveSuppressedPenetrations([], for: id)
        return (metadata, raw)
    }

    public func loadLabels(for id: UUID, expectedCount: Int) -> [UInt8] {
        let url = labelsURL(for: id)
        guard let data = try? Data(contentsOf: url), data.count == expectedCount else {
            return Array(repeating: SemanticClass.unclassified.rawValue, count: expectedCount)
        }
        return Array(data)
    }

    public func saveLabels(_ labels: [UInt8], for id: UUID) throws {
        try Data(labels).write(to: labelsURL(for: id), options: .atomic)
    }

    public func loadGroupIndices(for id: UUID, expectedCount: Int) -> [UInt16] {
        let url = groupIndicesURL(for: id)
        let expectedBytes = expectedCount * MemoryLayout<UInt16>.size
        guard let data = try? Data(contentsOf: url), data.count == expectedBytes else {
            return Array(repeating: 0, count: expectedCount)
        }
        return data.withUnsafeBytes { raw in
            var result: [UInt16] = []
            result.reserveCapacity(expectedCount)
            for idx in 0 ..< expectedCount {
                let rawVal = raw.loadUnaligned(fromByteOffset: idx * 2, as: UInt16.self)
                result.append(UInt16(littleEndian: rawVal))
            }
            return result
        }
    }

    public func saveGroupIndices(_ indices: [UInt16], for id: UUID) throws {
        var data = Data(capacity: indices.count * 2)
        for value in indices {
            var le = value.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }
        try data.write(to: groupIndicesURL(for: id), options: .atomic)
    }

    public func loadGroups(for id: UUID) throws -> [PointGroup] {
        let url = groupsURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path) else {
            return []
        }
        let data = try Data(contentsOf: url)
        return try makeDecoder().decode([PointGroup].self, from: data)
    }

    public func saveGroups(_ groups: [PointGroup], for id: UUID) throws {
        let data = try makeEncoder().encode(groups)
        try data.write(to: groupsURL(for: id), options: .atomic)
    }

    public func loadOpenings(for id: UUID) throws -> [WallOpening3D] {
        let url = openingsURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path) else {
            return []
        }
        let data = try Data(contentsOf: url)
        return try makeDecoder().decode([WallOpening3D].self, from: data)
    }

    public func saveOpenings(_ openings: [WallOpening3D], for id: UUID) throws {
        let data = try makeEncoder().encode(openings)
        try data.write(to: openingsURL(for: id), options: .atomic)
    }

    public func loadMEPRuns(for id: UUID) throws -> [MEPRunPrimitive3D] {
        let url = mepRunsURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path) else {
            return []
        }
        let data = try Data(contentsOf: url)
        return try makeDecoder().decode([MEPRunPrimitive3D].self, from: data)
    }

    public func saveMEPRuns(_ runs: [MEPRunPrimitive3D], for id: UUID) throws {
        let data = try makeEncoder().encode(runs)
        try data.write(to: mepRunsURL(for: id), options: .atomic)
    }

    public func loadPenetrationProfiles(for id: UUID) -> [String: IFCBIMProfile] {
        let url = penetrationProfilesURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url),
              let decoded = try? makeDecoder().decode([String: IFCBIMProfile].self, from: data) else {
            return [:]
        }
        return decoded
    }

    public func savePenetrationProfiles(_ profiles: [String: IFCBIMProfile], for id: UUID) throws {
        let data = try makeEncoder().encode(profiles)
        try data.write(to: penetrationProfilesURL(for: id), options: .atomic)
    }

    public func loadSuppressedPenetrations(for id: UUID) -> Set<String> {
        let url = suppressedPenetrationsURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url),
              let decoded = try? makeDecoder().decode([String].self, from: data) else {
            return []
        }
        return Set(decoded)
    }

    public func saveSuppressedPenetrations(_ keys: Set<String>, for id: UUID) throws {
        let data = try makeEncoder().encode(Array(keys).sorted())
        try data.write(to: suppressedPenetrationsURL(for: id), options: .atomic)
    }

    public func loadKeyframes(for id: UUID) throws -> [PosedKeyframe] {
        let url = keyframesMetadataURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path) else {
            return []
        }
        let data = try Data(contentsOf: url)
        return try makeDecoder().decode([PosedKeyframe].self, from: data)
    }

    public func saveKeyframes(_ keyframes: [PosedKeyframe], images: [String: Data], for id: UUID) throws {
        let dir = keyframesDirectoryURL(for: id)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for (filename, jpegData) in images {
            let fileURL = dir.appendingPathComponent(filename)
            try jpegData.write(to: fileURL, options: .atomic)
        }
        let data = try makeEncoder().encode(keyframes)
        try data.write(to: keyframesMetadataURL(for: id), options: .atomic)
    }

    public func loadMeasurements(for id: UUID) throws -> [Measurement3D] {
        let url = measurementsURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path) else {
            return []
        }
        let data = try Data(contentsOf: url)
        return try makeDecoder().decode([Measurement3D].self, from: data)
    }

    public func saveMeasurements(_ measurements: [Measurement3D], for id: UUID) throws {
        let data = try makeEncoder().encode(measurements)
        try data.write(to: measurementsURL(for: id), options: .atomic)
    }

    public func saveThumbnail(_ pngData: Data, for id: UUID) throws {
        try pngData.write(to: thumbnailURL(for: id), options: .atomic)
    }

    public func saveSpatialReference(_ crs: SpatialReferenceSystem, for id: UUID) throws {
        let data = try makeEncoder().encode(crs)
        try data.write(to: crsURL(for: id), options: .atomic)
        let wktData = Data(crs.wkt2.utf8)
        try wktData.write(to: wkt2URL(for: id), options: .atomic)
    }

    public func loadSpatialReference(for id: UUID, fallback: SpatialReferenceSystem) -> SpatialReferenceSystem {
        let url = crsURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url),
              let decoded = try? makeDecoder().decode(SpatialReferenceSystem.self, from: data) else {
            return fallback
        }
        return decoded
    }

    public func saveTopology(_ graph: SceneTopologyGraph, for id: UUID) throws {
        let dir = bundleURL(for: id)
        guard FileManager.default.fileExists(atPath: dir.path) else {
            throw ScanStorageError.scanNotFound(id)
        }
        let data = try makeEncoder().encode(graph)
        try data.write(to: topologyURL(for: id), options: .atomic)
    }

    public func loadTopology(for id: UUID) -> SceneTopologyGraph? {
        let url = topologyURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url),
              let decoded = try? makeDecoder().decode(SceneTopologyGraph.self, from: data) else {
            return nil
        }
        return decoded
    }

    public func deleteTopology(for id: UUID) {
        let url = topologyURL(for: id)
        if FileManager.default.fileExists(atPath: url.path) {
            try? FileManager.default.removeItem(at: url)
        }
    }

    public func saveMesh(_ mesh: ReconstructedMesh, for id: UUID) throws {
        let dir = bundleURL(for: id)
        guard FileManager.default.fileExists(atPath: dir.path) else {
            throw ScanStorageError.scanNotFound(id)
        }
        try BinaryMeshIO.write(mesh, to: meshURL(for: id))
    }

    public func loadMesh(for id: UUID) -> ReconstructedMesh? {
        BinaryMeshIO.read(from: meshURL(for: id))
    }

    public func saveMeshTexture(_ jpegData: Data, for id: UUID) throws {
        let dir = bundleURL(for: id)
        guard FileManager.default.fileExists(atPath: dir.path) else {
            throw ScanStorageError.scanNotFound(id)
        }
        try jpegData.write(to: meshTextureURL(for: id), options: .atomic)
    }

    public func loadMeshTexture(for id: UUID) -> Data? {
        try? Data(contentsOf: meshTextureURL(for: id))
    }

    public func saveRoomPlanPriors(_ priors: [RoomPlanPriorObject], for id: UUID) throws {
        let dir = bundleURL(for: id)
        guard FileManager.default.fileExists(atPath: dir.path) else {
            throw ScanStorageError.scanNotFound(id)
        }
        let data = try makeEncoder().encode(priors)
        try data.write(to: roomPlanPriorsURL(for: id), options: .atomic)
    }

    public func loadRoomPlanPriors(for id: UUID) -> [RoomPlanPriorObject] {
        let url = roomPlanPriorsURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url),
              let decoded = try? makeDecoder().decode([RoomPlanPriorObject].self, from: data) else {
            return []
        }
        return decoded
    }

    public func saveWorldMapData(_ data: Data, for id: UUID) throws {
        let dir = bundleURL(for: id)
        guard FileManager.default.fileExists(atPath: dir.path) else {
            throw ScanStorageError.scanNotFound(id)
        }
        try data.write(to: worldMapURL(for: id), options: .atomic)
    }

    public func loadWorldMapData(for id: UUID) -> Data? {
        try? Data(contentsOf: worldMapURL(for: id))
    }

    public func hasWorldMap(for id: UUID) -> Bool {
        FileManager.default.fileExists(atPath: worldMapURL(for: id).path)
    }

    public func deleteScan(id: UUID) throws {
        let url = bundleURL(for: id)
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
    }

    // MARK: - Reusable IFC Schema Template Library

    public func ifcTemplatesDirectoryURL() -> URL {
        rootDirectory.appendingPathComponent("ifc_templates", isDirectory: true)
    }

    private func activeIFCTemplateIDURL() -> URL {
        rootDirectory.appendingPathComponent("active_ifc_template.txt")
    }

    public func loadIFCTemplates() -> [IFCSchemaTemplate] {
        let dir = ifcTemplatesDirectoryURL()
        guard let urls = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else {
            return []
        }
        let decoder = makeDecoder()
        return urls.filter { $0.pathExtension == "json" }.compactMap { url in
            guard let data = try? Data(contentsOf: url) else { return nil }
            return try? decoder.decode(IFCSchemaTemplate.self, from: data)
        }.sorted { $0.createdAt > $1.createdAt }
    }

    public func saveIFCTemplate(_ template: IFCSchemaTemplate) throws {
        let dir = ifcTemplatesDirectoryURL()
        if !FileManager.default.fileExists(atPath: dir.path) {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        let data = try makeEncoder().encode(template)
        try data.write(to: dir.appendingPathComponent("\(template.id.uuidString).json"), options: .atomic)
    }

    public func deleteIFCTemplate(id: UUID) throws {
        let url = ifcTemplatesDirectoryURL().appendingPathComponent("\(id.uuidString).json")
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
    }

    public func loadActiveIFCTemplateID() -> UUID? {
        let url = activeIFCTemplateIDURL()
        guard let data = try? Data(contentsOf: url),
              let str = String(bytes: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
              let id = UUID(uuidString: str) else {
            return nil
        }
        return id
    }

    public func saveActiveIFCTemplateID(_ id: UUID?) throws {
        let url = activeIFCTemplateIDURL()
        if let id {
            try ensureRootExists()
            try Data(id.uuidString.utf8).write(to: url, options: .atomic)
        } else if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
    }

    // MARK: - Reference 3D BIM & Scan-vs-BIM QA Persistence

    public func referenceBIMURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("reference_bim.json")
    }

    public func qaReportURL(for id: UUID) -> URL {
        bundleURL(for: id).appendingPathComponent("qa_report.json")
    }

    public func saveReferenceBIM(_ model: ReferenceBIMModel, for id: UUID) throws {
        let data = try makeEncoder().encode(model)
        try data.write(to: referenceBIMURL(for: id), options: .atomic)
    }

    public func loadReferenceBIM(for id: UUID) -> ReferenceBIMModel? {
        let url = referenceBIMURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        return try? makeDecoder().decode(ReferenceBIMModel.self, from: data)
    }

    public func saveQAReport(_ report: ScanToBIMQAReport, for id: UUID) throws {
        let data = try makeEncoder().encode(report)
        try data.write(to: qaReportURL(for: id), options: .atomic)
    }

    public func loadQAReport(for id: UUID) -> ScanToBIMQAReport? {
        let url = qaReportURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        return try? makeDecoder().decode(ScanToBIMQAReport.self, from: data)
    }
}
