import Foundation
import Observation

/// Compact run-length encoded buffer used to compress 488k+ parallel `labels` (`UInt8`) and `groupIndices` (`UInt16`)
/// down to a few kilobytes inside in-memory Undo/Redo snapshots.
struct RLEBuffer<Element: Equatable & Sendable>: Sendable {
    struct Run: Sendable {
        let value: Element
        let count: UInt32
    }

    let runs: [Run]
    let totalCount: Int

    init(encoding elements: [Element]) {
        totalCount = elements.count
        guard let first = elements.first else {
            runs = []
            return
        }
        var encoded: [Run] = []
        var currentVal = first
        var currentLen: UInt32 = 1
        for el in elements.dropFirst() {
            if el == currentVal, currentLen < UInt32.max {
                currentLen += 1
            } else {
                encoded.append(Run(value: currentVal, count: currentLen))
                currentVal = el
                currentLen = 1
            }
        }
        encoded.append(Run(value: currentVal, count: currentLen))
        runs = encoded
    }

    func decoded() -> [Element] {
        guard totalCount > 0 else { return [] }
        var out: [Element] = []
        out.reserveCapacity(totalCount)
        for run in runs {
            out.append(contentsOf: repeatElement(run.value, count: Int(run.count)))
        }
        return out
    }
}

/// Memory-bounded, delta-compressed per-document Undo/Redo stack (`⌘Z` / `⇧⌘Z`) for `ScanDocumentSession`.
///
/// - **BIM / CRS Deltas:** RLE-encodes parallel `labels` and `groupIndices` alongside authored IFC metadata
///   (`groups`, `openings`, `mepRuns`, `penetrationProfiles`, `suppressedPenetrationKeys`, `spatialReference`)
///   so each BIM step uses `<50 KB` (retained up to `maxBIMSteps`, default `20`).
/// - **Point-Buffer Snapshots:** Strictly caps full `[PointVertex]` snapshots across both Undo and Redo stacks
///   to `maxPointBufferSteps` (default `3`) so 500k-point scans never risk iOS memory pressure.
@MainActor
@Observable
public final class DocumentUndoController {
    struct BIMSnapshot: Sendable {
        let groups: [PointGroup]
        let openings: [WallOpening3D]
        let mepRuns: [MEPRunPrimitive3D]
        let penetrationProfiles: [String: IFCBIMProfile]
        let suppressedPenetrationKeys: Set<String>
        let selectedBIMTarget: SelectableBIMTarget?
        let spatialReference: SpatialReferenceSystem
        let rleLabels: RLEBuffer<UInt8>
        let rleGroupIndices: RLEBuffer<UInt16>
    }

    struct PointAndBIMSnapshot: Sendable {
        let points: [PointVertex]
        let metadata: ScanMetadata
        let bim: BIMSnapshot
    }

    enum Payload: Sendable {
        case bim(BIMSnapshot)
        case pointsAndBIM(PointAndBIMSnapshot)

        var holdsPointBuffer: Bool {
            switch self {
            case .bim: false
            case .pointsAndBIM: true
            }
        }
    }

    struct Entry: Sendable {
        let actionName: String
        let payload: Payload
    }

    public let maxBIMSteps: Int
    public let maxPointBufferSteps: Int

    public private(set) var canUndo = false
    public private(set) var canRedo = false
    public private(set) var undoActionName: String?
    public private(set) var redoActionName: String?

    private var undoStack: [Entry] = []
    private var redoStack: [Entry] = []
    private var isRestoring = false
    private var transactionDepth = 0

    public init(maxBIMSteps: Int = 20, maxPointBufferSteps: Int = 3) {
        self.maxBIMSteps = max(1, maxBIMSteps)
        self.maxPointBufferSteps = max(1, maxPointBufferSteps)
    }

    public var undoCount: Int { undoStack.count }
    public var redoCount: Int { redoStack.count }

    public var pointBufferSnapshotCount: Int {
        undoStack.filter(\.payload.holdsPointBuffer).count +
            redoStack.filter(\.payload.holdsPointBuffer).count
    }

    /// Groups nested mutations into a single atomic Undo entry.
    public func withUndoTransaction(
        _ actionName: String,
        on document: ScanDocumentSession,
        includePoints: Bool = false,
        perform: () -> Void
    ) {
        if !isRestoring, transactionDepth == 0 {
            if includePoints {
                pushUndoEntry(Entry(actionName: actionName, payload: .pointsAndBIM(capturePointsAndBIM(from: document))))
            } else {
                pushUndoEntry(Entry(actionName: actionName, payload: .bim(captureBIM(from: document))))
            }
        }
        transactionDepth += 1
        defer { transactionDepth = max(0, transactionDepth - 1) }
        perform()
    }

    public func recordBIMStep(_ actionName: String, from document: ScanDocumentSession) {
        guard !isRestoring, transactionDepth == 0 else { return }
        pushUndoEntry(Entry(actionName: actionName, payload: .bim(captureBIM(from: document))))
    }

    public func recordPointStep(_ actionName: String, from document: ScanDocumentSession) {
        guard !isRestoring, transactionDepth == 0 else { return }
        pushUndoEntry(Entry(actionName: actionName, payload: .pointsAndBIM(capturePointsAndBIM(from: document))))
    }

    public func clear() {
        undoStack.removeAll()
        redoStack.removeAll()
        refreshPublishedFlags()
    }

    public func undo(into document: ScanDocumentSession) {
        guard !isRestoring, let entry = undoStack.popLast() else { return }
        isRestoring = true
        defer {
            isRestoring = false
            refreshPublishedFlags()
        }

        let redoEntry = switch entry.payload {
        case .bim:
            Entry(actionName: entry.actionName, payload: .bim(captureBIM(from: document)))
        case .pointsAndBIM:
            Entry(actionName: entry.actionName, payload: .pointsAndBIM(capturePointsAndBIM(from: document)))
        }
        redoStack.append(redoEntry)
        enforceMemoryCaps()

        apply(payload: entry.payload, to: document)
        document.publishStatus("Undid \(entry.actionName)")
    }

    public func redo(into document: ScanDocumentSession) {
        guard !isRestoring, let entry = redoStack.popLast() else { return }
        isRestoring = true
        defer {
            isRestoring = false
            refreshPublishedFlags()
        }

        let undoEntry = switch entry.payload {
        case .bim:
            Entry(actionName: entry.actionName, payload: .bim(captureBIM(from: document)))
        case .pointsAndBIM:
            Entry(actionName: entry.actionName, payload: .pointsAndBIM(capturePointsAndBIM(from: document)))
        }
        undoStack.append(undoEntry)
        enforceMemoryCaps()

        apply(payload: entry.payload, to: document)
        document.publishStatus("Redid \(entry.actionName)")
    }

    // MARK: - Private Snapshot & Persistence Helpers

    private func pushUndoEntry(_ entry: Entry) {
        redoStack.removeAll()
        undoStack.append(entry)
        enforceMemoryCaps()
        refreshPublishedFlags()
    }

    private func enforceMemoryCaps() {
        while undoStack.count > maxBIMSteps {
            undoStack.removeFirst()
        }
        while pointBufferSnapshotCount > maxPointBufferSteps {
            if let undoIdx = undoStack.firstIndex(where: \.payload.holdsPointBuffer) {
                undoStack.remove(at: undoIdx)
            } else if let redoIdx = redoStack.firstIndex(where: \.payload.holdsPointBuffer) {
                redoStack.remove(at: redoIdx)
            } else {
                break
            }
        }
    }

    private func refreshPublishedFlags() {
        canUndo = !undoStack.isEmpty
        canRedo = !redoStack.isEmpty
        undoActionName = undoStack.last?.actionName
        redoActionName = redoStack.last?.actionName
    }

    private func captureBIM(from document: ScanDocumentSession) -> BIMSnapshot {
        let bim = document.bim
        return BIMSnapshot(
            groups: bim.activeGroups,
            openings: bim.activeOpenings,
            mepRuns: bim.activeMEPRuns,
            penetrationProfiles: bim.activePenetrationProfiles,
            suppressedPenetrationKeys: bim.suppressedPenetrationKeys,
            selectedBIMTarget: bim.selectedBIMTarget,
            spatialReference: document.datum.activeSpatialReference,
            rleLabels: RLEBuffer(encoding: bim.activeLabels),
            rleGroupIndices: RLEBuffer(encoding: bim.activeGroupIndices)
        )
    }

    private func capturePointsAndBIM(from document: ScanDocumentSession) -> PointAndBIMSnapshot {
        PointAndBIMSnapshot(
            points: document.hygiene.activePoints,
            metadata: document.metadata,
            bim: captureBIM(from: document)
        )
    }

    private func apply(payload: Payload, to document: ScanDocumentSession) {
        switch payload {
        case let .bim(bimSnap):
            applyBIMSnapshot(bimSnap, to: document, persistCRSOnMetadata: true)
        case let .pointsAndBIM(fullSnap):
            let scanID = document.id
            do {
                var savedMeta = try document.store.saveEditedPoints(fullSnap.points, for: scanID)
                savedMeta.captureQuality = fullSnap.metadata.captureQuality
                savedMeta.spatialReference = fullSnap.bim.spatialReference
                try document.store.saveMetadata(savedMeta)
                document.updateMetadata(savedMeta)
            } catch {
                document.publishError(error.localizedDescription)
            }
            document.hygiene.activePoints = fullSnap.points
            applyBIMSnapshot(fullSnap.bim, to: document, persistCRSOnMetadata: false)
            document.hygiene.activeScanRevision = UUID()
            document.store.deleteTopology(for: scanID)
            document.hygiene.rebuildActiveTopology(force: true)
        }
    }

    private func applyBIMSnapshot(
        _ snap: BIMSnapshot,
        to document: ScanDocumentSession,
        persistCRSOnMetadata: Bool
    ) {
        let scanID = document.id
        let labels = snap.rleLabels.decoded()
        let groupIDs = snap.rleGroupIndices.decoded()

        document.bim.activeLabels = labels
        document.bim.activeGroupIndices = groupIDs
        document.bim.activeGroups = snap.groups
        document.bim.activeOpenings = snap.openings
        document.bim.activeMEPRuns = snap.mepRuns
        document.bim.activePenetrationProfiles = snap.penetrationProfiles
        document.bim.suppressedPenetrationKeys = snap.suppressedPenetrationKeys
        document.bim.selectedBIMTarget = snap.selectedBIMTarget
        document.bim.activeRegularizationReport = nil
        document.bim.recomputeStructuralTopology()

        let crsChanged = document.datum.activeSpatialReference != snap.spatialReference
        document.datum.activeSpatialReference = snap.spatialReference

        do {
            try document.store.saveLabels(labels, for: scanID)
            try document.store.saveGroupIndices(groupIDs, for: scanID)
            try document.store.saveGroups(snap.groups, for: scanID)
            try document.store.saveOpenings(snap.openings, for: scanID)
            try document.store.saveMEPRuns(snap.mepRuns, for: scanID)
            try document.store.savePenetrationProfiles(snap.penetrationProfiles, for: scanID)
            try document.store.saveSuppressedPenetrations(snap.suppressedPenetrationKeys, for: scanID)
            if crsChanged {
                try document.store.saveSpatialReference(snap.spatialReference, for: scanID)
                if persistCRSOnMetadata {
                    var meta = document.metadata
                    meta.spatialReference = snap.spatialReference
                    meta.updatedAt = Date()
                    try document.store.saveMetadata(meta)
                    document.updateMetadata(meta)
                }
            }
        } catch {
            document.publishError(error.localizedDescription)
        }
    }
}
