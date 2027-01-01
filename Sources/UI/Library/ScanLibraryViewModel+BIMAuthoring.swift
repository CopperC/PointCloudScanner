import Foundation
import Observation
import simd

/// Focused `@Observable` session isolating IFC4/STEP BIM authoring, structural intersections,
/// MEP primitives, Auto-Classify staging commit, Revit `<Varies>` bulk edits, and Phase E constraint solving.
@MainActor
@Observable
public final class BIMAuthoringSession {
    weak var library: ScanLibraryViewModel?

    public var activeLabels: [UInt8] = []
    public var activeGroupIndices: [UInt16] = []
    public var activeGroups: [PointGroup] = []
    public var selectedBIMTarget: SelectableBIMTarget?
    var activePenetrationProfiles: [String: IFCBIMProfile] = [:]
    public var suppressedPenetrationKeys: Set<String> = []
    public var activeRelationships: [SpatialRelationship] = []
    public var activeEdges: [StructuralEdge3D] = []
    public var activeCorners: [StructuralCorner3D] = []
    public var activeOpenings: [WallOpening3D] = []
    public var activeMEPRuns: [MEPRunPrimitive3D] = []
    public var activeBanks: [MEPBank3D] = []
    public var activePenetrations: [Penetration3D] = []
    public var activeRegularizationReport: IFCRegularizationReport?

    public init() {}

    public var selectedGroupID: UUID? {
        get {
            if case let .group(id) = selectedBIMTarget { return id }
            return nil
        }
        set {
            selectedBIMTarget = newValue.map { .group($0) }
        }
    }

    public var selectedGroup: PointGroup? {
        guard let selectedGroupID else { return nil }
        return activeGroups.first { $0.id == selectedGroupID }
    }

    public var bimReadinessSummary: (total: Int, apsReady: Int, needsInfill: Int) {
        let profiles: [IFCBIMProfile?] =
            activeGroups.map(\.bimProfile) +
            activeOpenings.map(\.bimProfile) +
            activeMEPRuns.map(\.bimProfile) +
            activePenetrations.map(\.bimProfile)
        let total = profiles.count
        let ready = profiles.filter { $0?.apsReadiness.infillStatus == .fieldVerifiedReady }.count
        return (total: total, apsReady: ready, needsInfill: total - ready)
    }

    public func reset() {
        activeLabels = []
        activeGroupIndices = []
        activeGroups = []
        selectedBIMTarget = nil
        activePenetrationProfiles = [:]
        suppressedPenetrationKeys = []
        activeRelationships = []
        activeEdges = []
        activeCorners = []
        activeOpenings = []
        activeMEPRuns = []
        activeBanks = []
        activePenetrations = []
        activeRegularizationReport = nil
    }

    public func nextDefaultGroupName(for semanticClass: SemanticClass, predefinedType: String? = nil) -> String {
        let mapping = IFCBIMProfile.ifcEntityMapping(for: semanticClass)
        let seq = activeGroups.filter { $0.semanticClass == semanticClass }.count + 1
        let mark = String(format: "%@-%02d", mapping.markPrefix, seq)
        return IFCBIMProfile.defaultGroupName(semanticClass: semanticClass, predefinedType: predefinedType, mark: mark)
    }

    public func recomputeStructuralTopology() {
        let fallbackMinY = library?.selectedScan?.bounds.minY
        let floorY = StructuralIntersectionEngine.finishedFloorElevation(from: activeGroups, fallbackMinY: fallbackMinY)
        activeEdges = StructuralIntersectionEngine.computeEdges(from: activeGroups)
        activeCorners = StructuralIntersectionEngine.computeCorners(from: activeGroups, floorElevationY: floorY)
        activeBanks = MEPPrimitiveEngine.detectParallelBanks(from: activeMEPRuns)
        let jobsite = library?.selectedScan?.jobsite ?? JobsiteMetadata()
        var computedPens = MEPPrimitiveEngine.detectPenetrations(
            runs: activeMEPRuns,
            hostGroups: activeGroups,
            floorElevationY: floorY
        ).filter { !suppressedPenetrationKeys.contains($0.persistenceKey) }
        for i in 0 ..< computedPens.count {
            let key = computedPens[i].persistenceKey
            if let saved = activePenetrationProfiles[key] {
                computedPens[i].bimProfile = saved
            } else {
                computedPens[i].bimProfile = IFCBIMProfile.makeForPenetration(computedPens[i], sequenceIndex: i + 1, jobsite: jobsite)
            }
        }
        activePenetrations = computedPens
        activeRelationships = SpatialRelationshipEngine.inferRelationships(
            between: activeGroups,
            mepRuns: activeMEPRuns,
            banks: activeBanks,
            penetrations: activePenetrations
        )
    }

    public func classifySelection(
        indices: [Int],
        as semanticClass: SemanticClass,
        groupName: String,
        planeSummary: PlanarObjectSummary?,
        flatnessRMSMeters: Float? = nil
    ) {
        guard let library, let id = library.selectedScanID, !indices.isEmpty else { return }
        let points = library.hygiene.activePoints
        var updatedLabels = activeLabels.count == points.count
            ? activeLabels
            : Array(repeating: SemanticClass.unclassified.rawValue, count: points.count)
        var updatedGroupIndices = activeGroupIndices.count == points.count
            ? activeGroupIndices
            : Array(repeating: UInt16(0), count: points.count)

        for i in 0 ..< updatedGroupIndices.count where updatedGroupIndices[i] > 0 {
            if updatedGroupIndices[i] < UInt16.max {
                updatedGroupIndices[i] += 1
            }
        }

        for idx in indices where idx < updatedLabels.count {
            updatedLabels[idx] = semanticClass.rawValue
            updatedGroupIndices[idx] = 1
        }

        let selectedPts = indices.compactMap { $0 < points.count ? points[$0] : nil }
        let groupBounds = BoundingBox3D.compute(from: selectedPts)

        let groupID = UUID()
        let seq = activeGroups.filter { $0.semanticClass == semanticClass }.count + 1
        let floorY = StructuralIntersectionEngine.finishedFloorElevation(from: activeGroups, fallbackMinY: library.selectedScan?.bounds.minY)
        var bimProfile = IFCBIMProfile.makeDefault(
            context: IFCBIMProfile.BuildContext(
                groupID: groupID,
                semanticClass: semanticClass,
                sequenceIndex: seq,
                planeSummary: planeSummary,
                jobsite: library.selectedScan?.jobsite ?? JobsiteMetadata(),
                floorElevationY: floorY,
                flatnessRMSMeters: flatnessRMSMeters
            )
        )
        if let template = library.datum.activeIFCTemplate {
            bimProfile = template.apply(to: bimProfile, semanticClass: semanticClass, overwriteExisting: false)
        }

        let trimmedName = groupName.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedName = trimmedName.isEmpty
            ? IFCBIMProfile.defaultGroupName(semanticClass: semanticClass, predefinedType: bimProfile.predefinedType, mark: bimProfile.tag)
            : trimmedName
        let group = PointGroup(
            id: groupID,
            name: resolvedName,
            semanticClass: semanticClass,
            primitiveKind: .plane,
            pointCount: indices.count,
            bounds: groupBounds,
            planeSummary: planeSummary,
            bimProfile: bimProfile
        )

        var updatedGroups = activeGroups
        updatedGroups.insert(group, at: 0)

        do {
            try library.store.saveLabels(updatedLabels, for: id)
            try library.store.saveGroupIndices(updatedGroupIndices, for: id)
            try library.store.saveGroups(updatedGroups, for: id)
            activeLabels = updatedLabels
            activeGroupIndices = updatedGroupIndices
            activeGroups = updatedGroups
            selectedGroupID = group.id
            recomputeStructuralTopology()
            library.statusMessage = "Classified \(indices.count.formatted()) points as \(resolvedName)"
        } catch {
            library.errorMessage = error.localizedDescription
        }
    }

    @discardableResult
    public func ensureBIMProfile(for groupID: UUID) -> PointGroup? {
        guard let idx = activeGroups.firstIndex(where: { $0.id == groupID }) else { return nil }
        var group = activeGroups[idx]
        let deductedArea = hostedOpeningArea(for: group)
        if var profile = group.bimProfile {
            profile.refreshWallQuantities(from: group.planeSummary, deductedOpeningAreaSqM: deductedArea)
            group.bimProfile = profile
        } else {
            let seq = activeGroups.filter { $0.semanticClass == group.semanticClass }.firstIndex(where: { $0.id == group.id }).map { $0 + 1 } ?? 1
            let floorY = StructuralIntersectionEngine.finishedFloorElevation(from: activeGroups, fallbackMinY: library?.selectedScan?.bounds.minY)
            group.bimProfile = IFCBIMProfile.makeDefault(
                context: IFCBIMProfile.BuildContext(
                    groupID: group.id,
                    semanticClass: group.semanticClass,
                    sequenceIndex: seq,
                    planeSummary: group.planeSummary,
                    jobsite: library?.selectedScan?.jobsite ?? JobsiteMetadata(),
                    floorElevationY: floorY,
                    deductedOpeningAreaSqM: deductedArea
                )
            )
        }
        updateGroup(group)
        return group
    }

    public func applyWallPreset(_ preset: RevitWallAssemblyPreset, to groupID: UUID) {
        guard let idx = activeGroups.firstIndex(where: { $0.id == groupID }) else { return }
        var group = activeGroups[idx]
        guard group.semanticClass == .wall, var profile = group.bimProfile else { return }
        profile.applyAssemblyPreset(preset)
        profile.refreshWallQuantities(from: group.planeSummary, deductedOpeningAreaSqM: hostedOpeningArea(for: group))
        group.bimProfile = profile
        updateGroup(group)
    }

    public func updateGroup(_ updated: PointGroup) {
        guard let library,
              let scanID = library.selectedScanID,
              let idx = activeGroups.firstIndex(where: { $0.id == updated.id }) else {
            return
        }
        var copy = updated
        if copy.semanticClass == .wall, var profile = copy.bimProfile {
            profile.refreshWallQuantities(from: copy.planeSummary, deductedOpeningAreaSqM: hostedOpeningArea(for: copy))
            copy.bimProfile = profile
        }
        activeGroups[idx] = copy
        recomputeStructuralTopology()
        do {
            try library.store.saveGroups(activeGroups, for: scanID)
            library.statusMessage = "Saved BIM data for \(copy.name)"
        } catch {
            library.errorMessage = error.localizedDescription
        }
    }

    public func hostedOpenings(for group: PointGroup) -> [WallOpening3D] {
        activeOpenings.filter { opening in
            opening.parentWallGroupID == group.id || opening.parentWallName == group.name
        }
    }

    public func hostedPenetrations(for group: PointGroup) -> [Penetration3D] {
        activePenetrations.filter { pen in
            pen.hostPlaneName == group.name
        }
    }

    private func hostedOpeningArea(for group: PointGroup) -> Float {
        let openingsArea = hostedOpenings(for: group).reduce(Float(0)) { $0 + $1.areaSquareMeters }
        let penArea = hostedPenetrations(for: group).reduce(Float(0)) { sum, pen in
            let r = max(0.01, pen.openingDiameterOrWidthMeters * 0.5)
            return sum + (.pi * r * r)
        }
        return openingsArea + penArea
    }

    public func saveMEPRun(_ run: MEPRunPrimitive3D) {
        guard let library, let id = library.selectedScanID else { return }
        var enriched = run
        if enriched.bimProfile == nil {
            let seq = activeMEPRuns.filter { $0.semanticClass == run.semanticClass }.count + 1
            var created = IFCBIMProfile.makeForMEPRun(enriched, sequenceIndex: seq, jobsite: library.selectedScan?.jobsite ?? JobsiteMetadata())
            if let template = library.datum.activeIFCTemplate {
                created = template.apply(to: created, semanticClass: run.semanticClass, overwriteExisting: false)
            }
            enriched.bimProfile = created
        }
        var updated = activeMEPRuns
        updated.append(enriched)
        do {
            try library.store.saveMEPRuns(updated, for: id)
            activeMEPRuns = updated
            selectedBIMTarget = .mepRun(enriched.id)
            recomputeStructuralTopology()
            library.statusMessage = "Added \(enriched.name) (\(enriched.tradeSizeLabel))"
        } catch {
            library.errorMessage = error.localizedDescription
        }
    }

    public func updateMEPRun(_ updated: MEPRunPrimitive3D) {
        guard let library,
              let scanID = library.selectedScanID,
              let idx = activeMEPRuns.firstIndex(where: { $0.id == updated.id }) else {
            return
        }
        activeMEPRuns[idx] = updated
        recomputeStructuralTopology()
        do {
            try library.store.saveMEPRuns(activeMEPRuns, for: scanID)
            library.statusMessage = "Saved IFC data for \(updated.name)"
        } catch {
            library.errorMessage = error.localizedDescription
        }
    }

    public func updateOpening(_ updated: WallOpening3D) {
        guard let library,
              let scanID = library.selectedScanID,
              let idx = activeOpenings.firstIndex(where: { $0.id == updated.id }) else {
            return
        }
        activeOpenings[idx] = updated
        if let wallIdx = activeGroups.firstIndex(where: { $0.id == updated.parentWallGroupID || $0.name == updated.parentWallName }),
           var profile = activeGroups[wallIdx].bimProfile {
            profile.refreshWallQuantities(
                from: activeGroups[wallIdx].planeSummary,
                deductedOpeningAreaSqM: hostedOpeningArea(for: activeGroups[wallIdx])
            )
            activeGroups[wallIdx].bimProfile = profile
            try? library.store.saveGroups(activeGroups, for: scanID)
        }
        do {
            try library.store.saveOpenings(activeOpenings, for: scanID)
            library.statusMessage = "Saved IFC data for \(updated.name)"
        } catch {
            library.errorMessage = error.localizedDescription
        }
    }

    public func updatePenetration(_ updated: Penetration3D) {
        guard let library,
              let scanID = library.selectedScanID,
              let idx = activePenetrations.firstIndex(where: { $0.id == updated.id }) else {
            return
        }
        activePenetrations[idx] = updated
        if let profile = updated.bimProfile {
            activePenetrationProfiles[updated.persistenceKey] = profile
        }
        do {
            try library.store.savePenetrationProfiles(activePenetrationProfiles, for: scanID)
            library.statusMessage = "Saved IFC data for penetration \(updated.mepRunName)"
        } catch {
            library.errorMessage = error.localizedDescription
        }
    }

    public func commitAutoClassifyCandidates(_ candidates: [AutoClassifyCandidate]) {
        guard let library, let scanID = library.selectedScanID else { return }
        let selected = candidates.filter(\.isSelected)
        guard !selected.isEmpty else { return }
        let template = library.datum.activeIFCTemplate
        let points = library.hygiene.activePoints

        var newGroups: [PointGroup] = []
        var newGroupPointIndices: [[Int]] = []
        var newOpenings: [WallOpening3D] = []
        var newMEPRuns: [MEPRunPrimitive3D] = []
        var newPenProfiles = activePenetrationProfiles

        for cand in selected {
            switch cand.payload {
            case let .planarGroup(group, indices):
                var resolvedGroup = group
                if let template, let p = resolvedGroup.bimProfile {
                    resolvedGroup.bimProfile = template.apply(to: p, semanticClass: resolvedGroup.semanticClass, overwriteExisting: false)
                }
                newGroups.append(resolvedGroup)
                newGroupPointIndices.append(indices)
            case var .opening(opening):
                if let template, let p = opening.bimProfile {
                    opening.bimProfile = template.apply(to: p, semanticClass: opening.openingClass, overwriteExisting: false)
                }
                newOpenings.append(opening)
            case var .mepRun(run, _):
                if let template, let p = run.bimProfile {
                    run.bimProfile = template.apply(to: p, semanticClass: run.semanticClass, overwriteExisting: false)
                }
                newMEPRuns.append(run)
            case let .penetration(pen):
                if var profile = pen.bimProfile {
                    if let template {
                        profile = template.apply(to: profile, semanticClass: .penetration, overwriteExisting: false)
                    }
                    newPenProfiles[pen.persistenceKey] = profile
                }
            }
        }

        var updatedLabels = activeLabels.count == points.count
            ? activeLabels
            : Array(repeating: SemanticClass.unclassified.rawValue, count: points.count)
        var updatedGroupIDs = activeGroupIndices.count == points.count
            ? activeGroupIndices
            : Array(repeating: UInt16(0), count: points.count)

        let shift = newGroups.count
        if shift > 0 {
            for i in 0 ..< updatedGroupIDs.count where updatedGroupIDs[i] > 0 {
                let bumped = Int(updatedGroupIDs[i]) + shift
                updatedGroupIDs[i] = UInt16(min(Int(UInt16.max), bumped))
            }
            for (offset, indices) in newGroupPointIndices.enumerated() {
                let encoded = UInt16(min(Int(UInt16.max), offset + 1))
                let semRaw = newGroups[offset].semanticClass.rawValue
                for idx in indices where idx >= 0 && idx < updatedLabels.count {
                    updatedLabels[idx] = semRaw
                    updatedGroupIDs[idx] = encoded
                }
            }
        }

        let updatedGroups = newGroups + activeGroups
        let updatedOpenings = activeOpenings + newOpenings
        let updatedMEPRuns = activeMEPRuns + newMEPRuns

        do {
            if shift > 0 {
                try library.store.saveLabels(updatedLabels, for: scanID)
                try library.store.saveGroupIndices(updatedGroupIDs, for: scanID)
                try library.store.saveGroups(updatedGroups, for: scanID)
                activeLabels = updatedLabels
                activeGroupIndices = updatedGroupIDs
                activeGroups = updatedGroups
            }
            if !newOpenings.isEmpty {
                try library.store.saveOpenings(updatedOpenings, for: scanID)
                activeOpenings = updatedOpenings
            }
            if !newMEPRuns.isEmpty {
                try library.store.saveMEPRuns(updatedMEPRuns, for: scanID)
                activeMEPRuns = updatedMEPRuns
            }
            if !newPenProfiles.isEmpty {
                try library.store.savePenetrationProfiles(newPenProfiles, for: scanID)
                activePenetrationProfiles = newPenProfiles
            }
            recomputeStructuralTopology()
            var refreshed = false
            for idx in activeGroups.indices where activeGroups[idx].semanticClass == .wall {
                if var profile = activeGroups[idx].bimProfile {
                    profile.refreshWallQuantities(
                        from: activeGroups[idx].planeSummary,
                        deductedOpeningAreaSqM: hostedOpeningArea(for: activeGroups[idx])
                    )
                    activeGroups[idx].bimProfile = profile
                    refreshed = true
                }
            }
            if refreshed {
                try library.store.saveGroups(activeGroups, for: scanID)
            }
            if let first = newGroups.first {
                selectedBIMTarget = .group(first.id)
            }
            library.statusMessage = "Committed \(selected.count) auto-classified object\(selected.count == 1 ? "" : "s")"
        } catch {
            library.errorMessage = error.localizedDescription
        }
    }

    public func applyBulkBIMPatch(_ patch: BIMBulkPatch, to targets: [SelectableBIMTarget]) {
        guard let library, let scanID = library.selectedScanID, !targets.isEmpty, patch.hasAnyChanges else { return }
        let targetSet = Set(targets)
        let jobsite = library.selectedScan?.jobsite ?? JobsiteMetadata()
        let floorY = StructuralIntersectionEngine.finishedFloorElevation(from: activeGroups, fallbackMinY: library.selectedScan?.bounds.minY)
        var modifiedGroups = false
        var modifiedOpenings = false
        var modifiedMEP = false
        var modifiedPens = false

        for idx in activeGroups.indices where targetSet.contains(.group(activeGroups[idx].id)) {
            var group = activeGroups[idx]
            let existing = group.bimProfile ?? IFCBIMProfile.makeDefault(
                context: IFCBIMProfile.BuildContext(
                    groupID: group.id,
                    semanticClass: group.semanticClass,
                    sequenceIndex: idx + 1,
                    planeSummary: group.planeSummary,
                    jobsite: jobsite,
                    floorElevationY: floorY
                )
            )
            var updatedProfile = BIMBulkEditEngine.apply(patch: patch, to: existing, semanticClass: group.semanticClass)
            if group.semanticClass == .wall {
                updatedProfile.refreshWallQuantities(from: group.planeSummary, deductedOpeningAreaSqM: hostedOpeningArea(for: group))
            }
            group.bimProfile = updatedProfile
            activeGroups[idx] = group
            modifiedGroups = true
        }

        for idx in activeOpenings.indices where targetSet.contains(.opening(activeOpenings[idx].id)) {
            var op = activeOpenings[idx]
            let existing = op.bimProfile ?? IFCBIMProfile.makeForOpening(op, sequenceIndex: idx + 1, jobsite: jobsite)
            op.bimProfile = BIMBulkEditEngine.apply(patch: patch, to: existing, semanticClass: op.openingClass)
            activeOpenings[idx] = op
            modifiedOpenings = true
        }

        for idx in activeMEPRuns.indices where targetSet.contains(.mepRun(activeMEPRuns[idx].id)) {
            var run = activeMEPRuns[idx]
            let existing = run.bimProfile ?? IFCBIMProfile.makeForMEPRun(run, sequenceIndex: idx + 1, jobsite: jobsite)
            run.bimProfile = BIMBulkEditEngine.apply(patch: patch, to: existing, semanticClass: run.semanticClass)
            activeMEPRuns[idx] = run
            modifiedMEP = true
        }

        for idx in activePenetrations.indices where targetSet.contains(.penetration(activePenetrations[idx].id)) {
            var pen = activePenetrations[idx]
            let existing = activePenetrationProfiles[pen.persistenceKey] ?? pen.bimProfile ?? IFCBIMProfile.makeForPenetration(pen, sequenceIndex: idx + 1, jobsite: jobsite)
            let updatedProfile = BIMBulkEditEngine.apply(patch: patch, to: existing, semanticClass: .penetration)
            pen.bimProfile = updatedProfile
            activePenetrationProfiles[pen.persistenceKey] = updatedProfile
            activePenetrations[idx] = pen
            modifiedPens = true
        }

        do {
            if modifiedGroups { try library.store.saveGroups(activeGroups, for: scanID) }
            if modifiedOpenings { try library.store.saveOpenings(activeOpenings, for: scanID) }
            if modifiedMEP { try library.store.saveMEPRuns(activeMEPRuns, for: scanID) }
            if modifiedPens { try library.store.savePenetrationProfiles(activePenetrationProfiles, for: scanID) }
            recomputeStructuralTopology()
            library.statusMessage = "Updated BIM data for \(targets.count) object\(targets.count == 1 ? "" : "s")"
        } catch {
            library.errorMessage = error.localizedDescription
        }
    }

    public func applyIFCTemplate(_ template: IFCSchemaTemplate, overwriteExisting: Bool = false) {
        guard let library, let scanID = library.selectedScanID else { return }
        let jobsite = library.selectedScan?.jobsite ?? JobsiteMetadata()
        let floorY = StructuralIntersectionEngine.finishedFloorElevation(from: activeGroups, fallbackMinY: library.selectedScan?.bounds.minY)
        var modifiedGroups = false
        var modifiedOpenings = false
        var modifiedMEP = false
        var modifiedPens = false

        for idx in activeGroups.indices {
            var group = activeGroups[idx]
            let existing = group.bimProfile ?? IFCBIMProfile.makeDefault(
                context: .init(groupID: group.id, semanticClass: group.semanticClass, sequenceIndex: idx + 1, planeSummary: group.planeSummary, jobsite: jobsite, floorElevationY: floorY)
            )
            group.bimProfile = template.apply(to: existing, semanticClass: group.semanticClass, overwriteExisting: overwriteExisting)
            activeGroups[idx] = group
            modifiedGroups = true
        }
        for idx in activeOpenings.indices {
            var op = activeOpenings[idx]
            let existing = op.bimProfile ?? IFCBIMProfile.makeForOpening(op, sequenceIndex: idx + 1, jobsite: jobsite)
            op.bimProfile = template.apply(to: existing, semanticClass: op.openingClass, overwriteExisting: overwriteExisting)
            activeOpenings[idx] = op
            modifiedOpenings = true
        }
        for idx in activeMEPRuns.indices {
            var run = activeMEPRuns[idx]
            let existing = run.bimProfile ?? IFCBIMProfile.makeForMEPRun(run, sequenceIndex: idx + 1, jobsite: jobsite)
            run.bimProfile = template.apply(to: existing, semanticClass: run.semanticClass, overwriteExisting: overwriteExisting)
            activeMEPRuns[idx] = run
            modifiedMEP = true
        }
        for idx in activePenetrations.indices {
            var pen = activePenetrations[idx]
            let existing = activePenetrationProfiles[pen.persistenceKey] ?? pen.bimProfile ?? IFCBIMProfile.makeForPenetration(pen, sequenceIndex: idx + 1, jobsite: jobsite)
            let updated = template.apply(to: existing, semanticClass: .penetration, overwriteExisting: overwriteExisting)
            pen.bimProfile = updated
            activePenetrationProfiles[pen.persistenceKey] = updated
            activePenetrations[idx] = pen
            modifiedPens = true
        }

        if let templateCRS = template.defaultSpatialReference,
           library.datum.activeSpatialReference.loGeoRefLevel == .loGeoRef10 {
            library.datum.updateSpatialReference(templateCRS)
        }

        do {
            if modifiedGroups { try library.store.saveGroups(activeGroups, for: scanID) }
            if modifiedOpenings { try library.store.saveOpenings(activeOpenings, for: scanID) }
            if modifiedMEP { try library.store.saveMEPRuns(activeMEPRuns, for: scanID) }
            if modifiedPens { try library.store.savePenetrationProfiles(activePenetrationProfiles, for: scanID) }
            recomputeStructuralTopology()
            library.statusMessage = "Applied IFC template '\(template.name)' to scan"
        } catch {
            library.errorMessage = error.localizedDescription
        }
    }

    public func deleteBIMTargets(_ targets: [SelectableBIMTarget]) {
        guard let library, let scanID = library.selectedScanID, !targets.isEmpty else { return }

        var removeGroupIDs = Set<UUID>()
        var removeOpeningIDs = Set<UUID>()
        var removeMEPIDs = Set<UUID>()
        var removePenIDs = Set<UUID>()

        for target in targets {
            switch target {
            case let .group(id): removeGroupIDs.insert(id)
            case let .opening(id): removeOpeningIDs.insert(id)
            case let .mepRun(id): removeMEPIDs.insert(id)
            case let .penetration(id): removePenIDs.insert(id)
            }
        }

        var removedCount = 0
        var modifiedGroups = false
        var modifiedOpenings = false
        var modifiedMEP = false
        var modifiedPens = false

        if !removeGroupIDs.isEmpty {
            var remap: [UInt16: UInt16] = [0: 0]
            var keptGroups: [PointGroup] = []
            for (idx, group) in activeGroups.enumerated() {
                let oldEncoded = UInt16(idx + 1)
                if removeGroupIDs.contains(group.id) {
                    remap[oldEncoded] = 0
                    removedCount += 1
                    modifiedGroups = true
                } else {
                    keptGroups.append(group)
                    remap[oldEncoded] = UInt16(keptGroups.count)
                }
            }
            if modifiedGroups {
                activeGroups = keptGroups
                let count = min(activeGroupIndices.count, activeLabels.count)
                for i in 0 ..< count {
                    let oldID = activeGroupIndices[i]
                    if oldID > 0 {
                        let newID = remap[oldID] ?? 0
                        activeGroupIndices[i] = newID
                        if newID == 0 {
                            activeLabels[i] = SemanticClass.unclassified.rawValue
                        }
                    }
                }
                if case let .group(selID) = selectedBIMTarget, removeGroupIDs.contains(selID) {
                    selectedBIMTarget = nil
                }
            }
        }

        if !removeOpeningIDs.isEmpty {
            let before = activeOpenings.count
            activeOpenings.removeAll { removeOpeningIDs.contains($0.id) }
            let delta = before - activeOpenings.count
            if delta > 0 {
                removedCount += delta
                modifiedOpenings = true
                if case let .opening(selID) = selectedBIMTarget, removeOpeningIDs.contains(selID) {
                    selectedBIMTarget = nil
                }
            }
        }

        if !removeMEPIDs.isEmpty {
            let before = activeMEPRuns.count
            activeMEPRuns.removeAll { removeMEPIDs.contains($0.id) }
            let delta = before - activeMEPRuns.count
            if delta > 0 {
                removedCount += delta
                modifiedMEP = true
                if case let .mepRun(selID) = selectedBIMTarget, removeMEPIDs.contains(selID) {
                    selectedBIMTarget = nil
                }
            }
        }

        if !removePenIDs.isEmpty {
            for pen in activePenetrations where removePenIDs.contains(pen.id) {
                suppressedPenetrationKeys.insert(pen.persistenceKey)
                activePenetrationProfiles.removeValue(forKey: pen.persistenceKey)
                removedCount += 1
                modifiedPens = true
                if case let .penetration(selID) = selectedBIMTarget, selID == pen.id {
                    selectedBIMTarget = nil
                }
            }
        }

        guard removedCount > 0 else { return }
        recomputeStructuralTopology()

        if modifiedOpenings || modifiedPens {
            for idx in activeGroups.indices where activeGroups[idx].semanticClass == .wall {
                if var profile = activeGroups[idx].bimProfile {
                    profile.refreshWallQuantities(
                        from: activeGroups[idx].planeSummary,
                        deductedOpeningAreaSqM: hostedOpeningArea(for: activeGroups[idx])
                    )
                    activeGroups[idx].bimProfile = profile
                    modifiedGroups = true
                }
            }
        }

        do {
            if modifiedGroups {
                try library.store.saveGroups(activeGroups, for: scanID)
                try library.store.saveGroupIndices(activeGroupIndices, for: scanID)
                try library.store.saveLabels(activeLabels, for: scanID)
            }
            if modifiedOpenings { try library.store.saveOpenings(activeOpenings, for: scanID) }
            if modifiedMEP { try library.store.saveMEPRuns(activeMEPRuns, for: scanID) }
            if modifiedPens {
                try library.store.saveSuppressedPenetrations(suppressedPenetrationKeys, for: scanID)
                try library.store.savePenetrationProfiles(activePenetrationProfiles, for: scanID)
            }
            library.statusMessage = "Removed \(removedCount) IFC object\(removedCount == 1 ? "" : "s") — all \(library.hygiene.activePoints.count.formatted()) scan points kept"
        } catch {
            library.errorMessage = error.localizedDescription
        }
    }

    public func clearAllIFCObjectsKeepingPoints() {
        var allTargets: [SelectableBIMTarget] = []
        allTargets.append(contentsOf: activeGroups.map { .group($0.id) })
        allTargets.append(contentsOf: activeOpenings.map { .opening($0.id) })
        allTargets.append(contentsOf: activeMEPRuns.map { .mepRun($0.id) })
        allTargets.append(contentsOf: activePenetrations.map { .penetration($0.id) })
        deleteBIMTargets(allTargets)
    }

    public func reclassifyGroup(id groupID: UUID, to newClass: SemanticClass) {
        guard let library,
              let scanID = library.selectedScanID,
              let idx = activeGroups.firstIndex(where: { $0.id == groupID }) else {
            return
        }
        let points = library.hygiene.activePoints
        var group = activeGroups[idx]
        group.semanticClass = newClass
        let encoded = UInt16(idx + 1)
        var updatedLabels = activeLabels.count == points.count
            ? activeLabels
            : Array(repeating: SemanticClass.unclassified.rawValue, count: points.count)
        if activeGroupIndices.count == points.count {
            for i in 0 ..< activeGroupIndices.count where activeGroupIndices[i] == encoded {
                updatedLabels[i] = newClass.rawValue
            }
        }
        let floorY = StructuralIntersectionEngine.finishedFloorElevation(from: activeGroups, fallbackMinY: library.selectedScan?.bounds.minY)
        let jobsite = library.selectedScan?.jobsite ?? JobsiteMetadata()
        if var profile = group.bimProfile {
            profile.reclassify(to: newClass, planeSummary: group.planeSummary, jobsite: jobsite, floorElevationY: floorY)
            group.bimProfile = profile
        } else {
            let seq = activeGroups.filter { $0.semanticClass == newClass }.count + 1
            group.bimProfile = IFCBIMProfile.makeDefault(
                context: IFCBIMProfile.BuildContext(
                    groupID: group.id,
                    semanticClass: newClass,
                    sequenceIndex: seq,
                    planeSummary: group.planeSummary,
                    jobsite: jobsite,
                    floorElevationY: floorY
                )
            )
        }
        activeGroups[idx] = group
        activeLabels = updatedLabels
        recomputeStructuralTopology()
        do {
            try library.store.saveLabels(updatedLabels, for: scanID)
            try library.store.saveGroups(activeGroups, for: scanID)
            library.statusMessage = "Reclassified \(group.name) to \(newClass.ifcDisplayTitle)"
        } catch {
            library.errorMessage = error.localizedDescription
        }
    }

    public func deleteMEPRun(id runID: UUID) {
        guard let library, let scanID = library.selectedScanID else { return }
        if case let .mepRun(selID) = selectedBIMTarget, selID == runID {
            selectedBIMTarget = nil
        }
        activeMEPRuns.removeAll { $0.id == runID }
        recomputeStructuralTopology()
        do {
            try library.store.saveMEPRuns(activeMEPRuns, for: scanID)
        } catch {
            library.errorMessage = error.localizedDescription
        }
    }

    public func runDemoMEPExtraction() {
        guard let library, let id = library.selectedScanID else { return }
        let points = library.hygiene.activePoints
        let floorY = StructuralIntersectionEngine.finishedFloorElevation(from: activeGroups, fallbackMinY: library.selectedScan?.bounds.minY) ?? 0.0
        var newRuns: [MEPRunPrimitive3D] = []

        for (i, cx) in [Float(-0.36), Float(-0.24), Float(-0.12)].enumerated() {
            let seeds: [SIMD3<Float>] = [
                SIMD3<Float>(cx, 2.05 + 0.022, -1.2),
                SIMD3<Float>(cx + 0.022, 2.05, -0.4),
                SIMD3<Float>(cx, 2.05 - 0.022, 0.3),
                SIMD3<Float>(cx - 0.022, 2.05, 0.9),
            ]
            if let run = try? MEPPrimitiveEngine.fitCylinder(
                pickedPoints: seeds,
                in: points,
                semanticClass: .conduit,
                name: "Conduit C\(i + 1)",
                floorElevationY: floorY
            ) {
                newRuns.append(run)
            }
        }

        let pipeSeeds: [SIMD3<Float>] = [
            SIMD3<Float>(-1.6, 2.25 + 0.057, -0.75),
            SIMD3<Float>(-0.8, 2.25, -0.75 + 0.057),
            SIMD3<Float>(0.0, 2.25 - 0.057, -0.75),
            SIMD3<Float>(0.9, 2.25, -0.75 - 0.057),
        ]
        if let pipe = try? MEPPrimitiveEngine.fitCylinder(
            pickedPoints: pipeSeeds,
            in: points,
            semanticClass: .pipe,
            name: "Main 4\" Pipe",
            floorElevationY: floorY
        ) {
            newRuns.append(pipe)
        }

        let ductSeeds: [SIMD3<Float>] = [
            SIMD3<Float>(-0.9, 2.35, 0.45),
            SIMD3<Float>(0.0, 2.05, 0.45),
            SIMD3<Float>(0.8, 2.20, 0.675),
            SIMD3<Float>(1.5, 2.20, 0.225),
        ]
        if let duct = try? MEPPrimitiveEngine.fitRectangularDuct(
            pickedPoints: ductSeeds,
            in: points,
            name: "Supply Duct",
            floorElevationY: floorY
        ) {
            newRuns.append(duct)
        }

        let jobsite = library.selectedScan?.jobsite ?? JobsiteMetadata()
        for idx in 0 ..< newRuns.count {
            let seq = newRuns[0 ... idx].filter { $0.semanticClass == newRuns[idx].semanticClass }.count
            newRuns[idx].bimProfile = IFCBIMProfile.makeForMEPRun(newRuns[idx], sequenceIndex: seq, jobsite: jobsite)
        }

        var updatedGroups = activeGroups
        if !updatedGroups.contains(where: { $0.semanticClass == .wall }) {
            let halfW: Float = 2.2
            let halfD: Float = 1.8
            let wallSpecs: [(String, BoundingBox3D, PlanarObjectSummary)] = [
                (
                    "IfcWall [STANDARD] - W-01",
                    BoundingBox3D(min: SIMD3(-halfW, 0, -halfD - 0.05), max: SIMD3(halfW, 2.65, -halfD + 0.05)),
                    {
                        var s = PlanarObjectSummary(origin: SIMD3(0, 1.325, -halfD), normal: SIMD3(0, 0, 1), widthMeters: 4.4, heightMeters: 2.65, depthThicknessMeters: 0.03)
                        s.setLocalFrame(axisU: SIMD3(1, 0, 0), axisV: SIMD3(0, 1, 0), uRange: -halfW ... halfW, vRange: -1.325 ... 1.325)
                        return s
                    }()
                ),
                (
                    "IfcWall [STANDARD] - W-02",
                    BoundingBox3D(min: SIMD3(-halfW - 0.05, 0, -halfD), max: SIMD3(-halfW + 0.05, 2.65, halfD)),
                    {
                        var s = PlanarObjectSummary(origin: SIMD3(-halfW, 1.325, 0), normal: SIMD3(1, 0, 0), widthMeters: 3.6, heightMeters: 2.65, depthThicknessMeters: 0.03)
                        s.setLocalFrame(axisU: SIMD3(0, 0, -1), axisV: SIMD3(0, 1, 0), uRange: -halfD ... halfD, vRange: -1.325 ... 1.325)
                        return s
                    }()
                ),
                (
                    "IfcWall [STANDARD] - W-03",
                    BoundingBox3D(min: SIMD3(halfW - 0.05, 0, -halfD), max: SIMD3(halfW + 0.05, 2.65, halfD)),
                    {
                        var s = PlanarObjectSummary(origin: SIMD3(halfW, 1.325, 0), normal: SIMD3(-1, 0, 0), widthMeters: 3.6, heightMeters: 2.65, depthThicknessMeters: 0.03)
                        s.setLocalFrame(axisU: SIMD3(0, 0, 1), axisV: SIMD3(0, 1, 0), uRange: -halfD ... halfD, vRange: -1.325 ... 1.325)
                        return s
                    }()
                ),
            ]
            for (idx, spec) in wallSpecs.enumerated() {
                let gID = UUID()
                let profile = IFCBIMProfile.makeDefault(
                    context: IFCBIMProfile.BuildContext(
                        groupID: gID,
                        semanticClass: .wall,
                        sequenceIndex: idx + 1,
                        planeSummary: spec.2,
                        jobsite: jobsite,
                        floorElevationY: floorY
                    )
                )
                updatedGroups.append(PointGroup(
                    id: gID,
                    name: spec.0,
                    semanticClass: .wall,
                    pointCount: 1,
                    bounds: spec.1,
                    planeSummary: spec.2,
                    bimProfile: profile
                ))
            }
        }

        do {
            try library.store.saveGroups(updatedGroups, for: id)
            try library.store.saveMEPRuns(newRuns, for: id)
            activeGroups = updatedGroups
            activeMEPRuns = newRuns
            recomputeStructuralTopology()
            library.statusMessage = "Extracted \(newRuns.count) MEP runs, \(activeBanks.count) bank(s), \(activePenetrations.count) penetration(s)"
        } catch {
            library.errorMessage = error.localizedDescription
        }
    }

    @discardableResult
    public func detectAndSaveOpenings(
        on plane: PlanarSelectionModel,
        wallName: String,
        wallGroupID: UUID? = nil
    ) -> [WallOpening3D] {
        guard let library, let id = library.selectedScanID else { return [] }
        let fallbackMinY = library.selectedScan?.bounds.minY
        let floorY = StructuralIntersectionEngine.finishedFloorElevation(from: activeGroups, fallbackMinY: fallbackMinY)
        let detected = WallOpeningDetector.detectOpenings(
            on: plane,
            in: library.hygiene.activePoints,
            wallName: wallName,
            wallGroupID: wallGroupID,
            floorElevationY: floorY
        )
        guard !detected.isEmpty else {
            library.statusMessage = "No Door or Window openings detected on this wall."
            return []
        }

        var merged = activeOpenings
        let jobsite = library.selectedScan?.jobsite ?? JobsiteMetadata()
        for var opening in detected {
            let newCenter = opening.corners.reduce(SIMD3<Float>.zero, +) / Float(max(opening.corners.count, 1))
            let exists = merged.contains { existing in
                let c = existing.corners.reduce(SIMD3<Float>.zero, +) / Float(max(existing.corners.count, 1))
                return simd_distance(c, newCenter) < 0.25
            }
            if !exists {
                let seq = merged.filter { $0.openingClass == opening.openingClass }.count + 1
                let profile = IFCBIMProfile.makeForOpening(opening, sequenceIndex: seq, jobsite: jobsite)
                opening.name = IFCBIMProfile.defaultGroupName(semanticClass: opening.openingClass, predefinedType: profile.predefinedType, mark: profile.tag)
                opening.bimProfile = profile
                merged.append(opening)
            }
        }

        do {
            try library.store.saveOpenings(merged, for: id)
            activeOpenings = merged
            library.statusMessage = "Detected \(detected.count) opening(s) on \(wallName)"
        } catch {
            library.errorMessage = error.localizedDescription
        }
        return detected
    }

    public func deleteOpening(id openingID: UUID) {
        guard let library, let scanID = library.selectedScanID else { return }
        if case let .opening(selID) = selectedBIMTarget, selID == openingID {
            selectedBIMTarget = nil
        }
        activeOpenings.removeAll { $0.id == openingID }
        do {
            try library.store.saveOpenings(activeOpenings, for: scanID)
        } catch {
            library.errorMessage = error.localizedDescription
        }
    }

    public func deleteGroup(id groupID: UUID) {
        deleteBIMTargets([.group(groupID)])
    }

    @discardableResult
    public func analyzeIFCConstraints(config: IFCConstraintConfig = IFCConstraintConfig()) -> IFCRegularizationReport {
        let report = IFCConstraintSolver.analyze(
            groups: activeGroups,
            scanPoints: library?.hygiene.activePoints ?? [],
            config: config
        )
        activeRegularizationReport = report
        library?.statusMessage = "Phase E: \(report.verifiedCount) verified snaps, \(report.varianceCount) variances, \(report.relationships.count) IFC links"
        return report
    }

    public func applyIFCConstraintProposals(acceptedIDs: Set<UUID>) {
        guard let library, let scanID = library.selectedScanID, let report = activeRegularizationReport else { return }
        activeGroups = report.applyAccepted(to: activeGroups, acceptedIDs: acceptedIDs)
        recomputeStructuralTopology()
        activeRegularizationReport = IFCConstraintSolver.analyze(
            groups: activeGroups,
            scanPoints: library.hygiene.activePoints
        )
        do {
            try library.store.saveGroups(activeGroups, for: scanID)
            library.statusMessage = "Applied \(acceptedIDs.count) verified IFC constraint snap(s)"
        } catch {
            library.errorMessage = error.localizedDescription
        }
    }
}
