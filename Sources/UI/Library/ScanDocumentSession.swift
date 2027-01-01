import Foundation
import Observation
import simd
import UIKit

/// Self-contained per-scan `@Observable` workspace owning one open `.pcscan` bundle's
/// synchronized point/label/group-ID buffers and domain sessions (`hygiene`, `datum`, `bim`).
///
/// Designed for long-term multi-window iPadOS scenes, headless batch processing, and isolated
/// SwiftUI observation without back-pointers to `ScanLibraryViewModel`.
@MainActor
@Observable
public final class ScanDocumentSession: Identifiable {
    public nonisolated let id: UUID
    public let store: ScanBundleStore
    public let templateCatalog: IFCTemplateCatalogSession
    public let hygiene: HygieneConditioningSession
    public let datum: DatumAlignmentSession
    public let bim: BIMAuthoringSession
    public let undoController = DocumentUndoController()

    public var metadata: ScanMetadata
    public var activeKeyframes: [PosedKeyframe] = []
    public var activeMeasurements: [Measurement3D] = []
    public var statusMessage: String?
    public var errorMessage: String?

    public var onMetadataUpdated: ((ScanMetadata) -> Void)?
    public var onFeedback: ((_ status: String?, _ error: String?) -> Void)?

    public init(
        metadata: ScanMetadata,
        store: ScanBundleStore,
        templateCatalog: IFCTemplateCatalogSession
    ) throws {
        id = metadata.id
        self.metadata = metadata
        self.store = store
        self.templateCatalog = templateCatalog
        hygiene = HygieneConditioningSession()
        datum = DatumAlignmentSession()
        bim = BIMAuthoringSession()

        hygiene.document = self
        datum.document = self
        bim.document = self

        try loadFromDisk()
    }

    public func cancelBackgroundTasks() {
        hygiene.cancelBackgroundTasks()
    }

    public func undo() {
        undoController.undo(into: self)
    }

    public func redo() {
        undoController.redo(into: self)
    }

    public func publishStatus(_ message: String) {
        statusMessage = message
        errorMessage = nil
        onFeedback?(message, nil)
    }

    public func publishError(_ message: String) {
        errorMessage = message
        onFeedback?(nil, message)
    }

    public func updateMetadata(_ updated: ScanMetadata) {
        metadata = updated
        onMetadataUpdated?(updated)
    }

    public func keyframeImage(filename: String) -> UIImage? {
        let url = store.keyframeImageURL(for: metadata.id, filename: filename)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    public func addMeasurement(start: SIMD3<Float>, end: SIMD3<Float>) {
        let label = "Measure \(activeMeasurements.count + 1)"
        let measurement = Measurement3D(start: start, end: end, label: label)
        activeMeasurements.append(measurement)
        do {
            try store.saveMeasurements(activeMeasurements, for: metadata.id)
        } catch {
            publishError(error.localizedDescription)
        }
    }

    public func deleteMeasurement(id measurementID: UUID) {
        activeMeasurements.removeAll { $0.id == measurementID }
        do {
            try store.saveMeasurements(activeMeasurements, for: metadata.id)
        } catch {
            publishError(error.localizedDescription)
        }
    }

    // MARK: - Atomic Parallel-Buffer Spine (`points` <-> `labels` <-> `group_ids` <-> `groups`)

    /// Atomically commits a filtered/cleaned point subset while remapping 1:1 parallel `labels` and `groupIndices`,
    /// updating surviving `PointGroup.pointCount`s, applying `boundsPolicy` to partially cropped planar groups,
    /// and pruning any groups whose points were completely removed.
    public func commitPointSubset(
        points newPoints: [PointVertex],
        keptSourceIndices: [Int]?,
        boundsPolicy: PostCropBIMBoundsPolicy = .lockAuthoredIntent,
        status: String
    ) throws {
        undoController.recordPointStep("Point Filter / Crop", from: self)
        let scanID = metadata.id
        let newLabels: [UInt8]
        var newGroupIndices: [UInt16]
        var updatedGroups = bim.activeGroups
        var groupsModified = false

        if let kept = keptSourceIndices, kept.count == newPoints.count {
            let oldLabels = bim.activeLabels
            let oldGroupIDs = bim.activeGroupIndices
            newLabels = kept.map { idx in
                idx < oldLabels.count ? oldLabels[idx] : SemanticClass.unclassified.rawValue
            }
            let rawMappedGroupIDs = kept.map { idx in
                idx < oldGroupIDs.count ? oldGroupIDs[idx] : UInt16(0)
            }

            if !updatedGroups.isEmpty {
                var countsByEncoded = [UInt16: Int]()
                var pointsByEncoded = [UInt16: [PointVertex]]()
                for (newIdx, gid) in rawMappedGroupIDs.enumerated() where gid > 0 {
                    countsByEncoded[gid, default: 0] += 1
                    if boundsPolicy == .shrinkToSurvivingInliers {
                        pointsByEncoded[gid, default: []].append(newPoints[newIdx])
                    }
                }
                var remap: [UInt16: UInt16] = [0: 0]
                var survivingGroups: [PointGroup] = []
                for (offset, var grp) in updatedGroups.enumerated() {
                    let oldCode = UInt16(offset + 1)
                    let survivingCount = countsByEncoded[oldCode] ?? 0
                    if survivingCount > 0 || grp.planeSummary != nil && oldGroupIDs.allSatisfy({ $0 == 0 }) {
                        if survivingCount > 0 {
                            if grp.pointCount != survivingCount {
                                grp.pointCount = survivingCount
                                groupsModified = true
                            }
                            if boundsPolicy == .shrinkToSurvivingInliers,
                               let survivingPts = pointsByEncoded[oldCode],
                               !survivingPts.isEmpty {
                                let tightenedBounds = BoundingBox3D.compute(from: survivingPts)
                                if grp.bounds != tightenedBounds {
                                    grp.bounds = tightenedBounds
                                    groupsModified = true
                                }
                                if let plane = grp.planeSummary {
                                    let tightenedPlane = plane.tightened(
                                        toSurvivingPoints: survivingPts,
                                        fallbackBounds: tightenedBounds
                                    )
                                    if tightenedPlane != plane {
                                        grp.planeSummary = tightenedPlane
                                        if grp.semanticClass == .wall, var profile = grp.bimProfile {
                                            profile.refreshWallQuantities(
                                                from: tightenedPlane,
                                                deductedOpeningAreaSqM: bim.deductedOpeningArea(for: grp)
                                            )
                                            grp.bimProfile = profile
                                        }
                                        groupsModified = true
                                    }
                                }
                            }
                        }
                        survivingGroups.append(grp)
                        remap[oldCode] = UInt16(survivingGroups.count)
                    } else {
                        remap[oldCode] = 0
                        groupsModified = true
                    }
                }
                if groupsModified {
                    updatedGroups = survivingGroups
                    newGroupIndices = rawMappedGroupIDs.map { remap[$0] ?? 0 }
                } else {
                    newGroupIndices = rawMappedGroupIDs
                }
            } else {
                newGroupIndices = rawMappedGroupIDs
            }
        } else {
            newLabels = Array(repeating: SemanticClass.unclassified.rawValue, count: newPoints.count)
            newGroupIndices = Array(repeating: UInt16(0), count: newPoints.count)
            if !updatedGroups.isEmpty {
                updatedGroups = []
                groupsModified = true
            }
        }

        let updatedMeta = try store.saveEditedPoints(newPoints, for: scanID)
        try store.saveLabels(newLabels, for: scanID)
        try store.saveGroupIndices(newGroupIndices, for: scanID)
        if groupsModified {
            try store.saveGroups(updatedGroups, for: scanID)
        }

        updateMetadata(updatedMeta)
        hygiene.activePoints = newPoints
        bim.activeLabels = newLabels
        bim.activeGroupIndices = newGroupIndices
        if groupsModified {
            bim.activeGroups = updatedGroups
            if case let .group(selID) = bim.selectedBIMTarget,
               !updatedGroups.contains(where: { $0.id == selID }) {
                bim.selectedBIMTarget = nil
            }
            bim.recomputeStructuralTopology()
        }
        hygiene.activeScanRevision = UUID()
        store.deleteTopology(for: scanID)
        hygiene.rebuildActiveTopology(force: true)
        publishStatus(status)
    }

    /// Atomically commits an in-place coordinate transformation (such as Submap Loop-Closure Stitch or Scan-to-IFC ICP)
    /// where `transformedPoints.count == hygiene.activePoints.count`, preserving all parallel labels and group IDs.
    public func commitCoordinateTransform(
        points transformedPoints: [PointVertex],
        mutateMetadata: ((inout ScanMetadata) -> Void)? = nil,
        status: String
    ) throws {
        undoController.recordPointStep("Coordinate Alignment", from: self)
        let scanID = metadata.id
        var updatedMeta = try store.saveEditedPoints(transformedPoints, for: scanID)
        if let mutateMetadata {
            mutateMetadata(&updatedMeta)
            try store.saveMetadata(updatedMeta)
        }
        updateMetadata(updatedMeta)
        hygiene.activePoints = transformedPoints
        hygiene.activeScanRevision = UUID()
        store.deleteTopology(for: scanID)
        hygiene.rebuildActiveTopology(force: true)
        publishStatus(status)
    }

    private func loadFromDisk() throws {
        let id = metadata.id
        let points = try store.loadEditedPoints(for: id)
        let groups = try store.loadGroups(for: id)
        let openings = try store.loadOpenings(for: id)
        let mepRuns = try store.loadMEPRuns(for: id)
        let keyframes = try store.loadKeyframes(for: id)

        hygiene.activePoints = points
        hygiene.activeMesh = store.loadMesh(for: id)
        hygiene.activeMeshTextureJPEG = store.loadMeshTexture(for: id)
        hygiene.activeRoomPlanPriors = store.loadRoomPlanPriors(for: id)
        hygiene.hasSavedWorldMap = store.hasWorldMap(for: id)
        hygiene.meshRevision = UUID()
        hygiene.activeScanRevision = UUID()

        bim.activeLabels = store.loadLabels(for: id, expectedCount: points.count)
        bim.activeGroupIndices = store.loadGroupIndices(for: id, expectedCount: points.count)
        bim.activeGroups = groups
        bim.selectedBIMTarget = nil
        bim.activePenetrationProfiles = store.loadPenetrationProfiles(for: id)
        bim.suppressedPenetrationKeys = store.loadSuppressedPenetrations(for: id)
        bim.activeOpenings = openings
        bim.activeMEPRuns = mepRuns
        bim.activeRegularizationReport = nil
        bim.recomputeStructuralTopology()

        activeKeyframes = keyframes
        activeMeasurements = try store.loadMeasurements(for: id)

        datum.activeSpatialReference = store.loadSpatialReference(for: id, fallback: metadata.spatialReference)
        datum.activeReferenceBIM = store.loadReferenceBIM(for: id)
        datum.activeQAReport = store.loadQAReport(for: id)
        datum.lastAlignmentResult = nil

        hygiene.rebuildActiveTopology(force: false)
    }
}
