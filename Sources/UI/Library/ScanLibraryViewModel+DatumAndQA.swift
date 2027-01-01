import Foundation
import simd

public extension ScanLibraryViewModel {
    // MARK: - Reusable IFC Schema Templates

    @discardableResult
    func importIFCSchemaTemplate(from url: URL) -> IFCSchemaTemplate? {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed { url.stopAccessingSecurityScopedResource() }
        }
        do {
            let template = try IFCSchemaTemplateImporter.importTemplate(from: url)
            try store.saveIFCTemplate(template)
            ifcTemplates = store.loadIFCTemplates()
            setActiveIFCTemplate(id: template.id)
            statusMessage = "Imported template '\(template.name)' (\(template.propertyRules.count) rules)"
            return template
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    func saveIFCTemplate(_ template: IFCSchemaTemplate) {
        do {
            try store.saveIFCTemplate(template)
            ifcTemplates = store.loadIFCTemplates()
            statusMessage = "Saved IFC template '\(template.name)'"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func deleteIFCTemplate(id: UUID) {
        do {
            try store.deleteIFCTemplate(id: id)
            ifcTemplates.removeAll { $0.id == id }
            if activeIFCTemplateID == id {
                setActiveIFCTemplate(id: nil)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func setActiveIFCTemplate(id: UUID?) {
        activeIFCTemplateID = id
        do {
            try store.saveActiveIFCTemplateID(id)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func applyIFCTemplate(_ template: IFCSchemaTemplate, overwriteExisting: Bool = false) {
        guard let scanID = selectedScanID else { return }
        let jobsite = selectedScan?.jobsite ?? JobsiteMetadata()
        let floorY = StructuralIntersectionEngine.finishedFloorElevation(from: activeGroups, fallbackMinY: selectedScan?.bounds.minY)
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
           activeSpatialReference.loGeoRefLevel == .loGeoRef10 {
            updateSpatialReference(templateCRS)
        }

        do {
            if modifiedGroups { try store.saveGroups(activeGroups, for: scanID) }
            if modifiedOpenings { try store.saveOpenings(activeOpenings, for: scanID) }
            if modifiedMEP { try store.saveMEPRuns(activeMEPRuns, for: scanID) }
            if modifiedPens { try store.savePenetrationProfiles(activePenetrationProfiles, for: scanID) }
            recomputeStructuralTopology()
            statusMessage = "Applied IFC template '\(template.name)' to scan"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Phase C: Unified Reference IFC, Scan-to-IFC Alignment & USIBD LOA QA

    func importUnifiedReferenceIFC(from url: URL) {
        guard let id = selectedScanID else { return }
        let didAccess = url.startAccessingSecurityScopedResource()
        defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            let (template, model) = try ReferenceIFCGeometryParser.importUnified(
                from: data,
                sourceFilename: url.lastPathComponent
            )
            try store.saveIFCTemplate(template)
            activeIFCTemplateID = template.id
            try store.saveActiveIFCTemplateID(template.id)
            if !ifcTemplates.contains(where: { $0.id == template.id }) {
                ifcTemplates.insert(template, at: 0)
            }
            if !model.isEmpty {
                try store.saveReferenceBIM(model, for: id)
                activeReferenceBIM = model
                activeQAReport = nil
                lastAlignmentResult = nil
                statusMessage = "Loaded '\(url.lastPathComponent)': \(model.elements.count) 3D IFC elements (\(model.totalTriangleCount) tris) + schema template."
            } else {
                statusMessage = "Imported schema template '\(template.name)' (0 3D solids found)."
            }
        } catch {
            errorMessage = "IFC import failed: \(error.localizedDescription)"
        }
    }

    @discardableResult
    func runScanToBIMAutoAlignment() -> ScanToBIMAlignmentResult? {
        guard let id = selectedScanID, let refModel = activeReferenceBIM, !refModel.isEmpty, !activePoints.isEmpty else {
            return nil
        }
        let result = ScanToBIMAlignmentEngine.align(scanPoints: activePoints, to: refModel)
        lastAlignmentResult = result
        guard result.didImprove else {
            statusMessage = String(format: "Scan already aligned to IFC (RMS %.1f mm).", result.beforeRMSmm)
            return result
        }
        let alignedPoints = ScanToBIMAlignmentEngine.apply(transform: result.transform, to: activePoints)
        do {
            let updatedMeta = try store.saveEditedPoints(alignedPoints, for: id)
            replaceMetadata(updatedMeta)
            activePoints = alignedPoints
            activeScanRevision = UUID()
            store.deleteTopology(for: id)
            rebuildActiveTopology(force: true)
            statusMessage = String(
                format: "Aligned scan to IFC: %.1f → %.1f mm RMS (yaw %.1f°, shift %.2f m)",
                result.beforeRMSmm,
                result.afterRMSmm,
                result.yawDeltaDegrees,
                result.translationDeltaMeters
            )
            return result
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    @discardableResult
    func runScanToBIMDeviationQA(customToleranceMeters: Float? = nil) -> ScanToBIMQAReport? {
        guard let id = selectedScanID, let refModel = activeReferenceBIM, !refModel.isEmpty else {
            return nil
        }
        let cfg = DeviationLOAConfig(customToleranceMeters: customToleranceMeters)
        let report = DeviationLOAEngine.evaluate(
            scanPoints: activePoints,
            reference: refModel,
            keyframes: activeKeyframes,
            config: cfg
        )
        activeQAReport = report
        do {
            try store.saveQAReport(report, for: id)
        } catch {
            errorMessage = error.localizedDescription
        }
        statusMessage = String(
            format: "QA Complete: %@ • RMS %.1f mm • PoC %.0f%% (%d verified, %d occluded, %d missing)",
            report.overallLOA.rawValue,
            report.globalRMSMeters * 1000.0,
            report.overallCoveragePercentage * 100.0,
            report.verifiedCount,
            report.occludedCount,
            report.missingCount
        )
        return report
    }

    func updateSpatialReference(_ updated: SpatialReferenceSystem) {
        guard let scanID = selectedScanID,
              var meta = scans.first(where: { $0.id == scanID }) else {
            return
        }
        activeSpatialReference = updated
        meta.spatialReference = updated
        meta.updatedAt = Date()
        replaceMetadata(meta)
        do {
            try store.saveMetadata(meta)
            try store.saveSpatialReference(updated, for: scanID)
            statusMessage = "Saved CRS: \(updated.shortBadge)"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @discardableResult
    func appendControlPoint(at arkitPosition: SIMD3<Float>) -> SurveyControlPoint {
        let target = activeSpatialReference.transformARKitToTarget(arkitPosition)
        let cp = SurveyControlPoint(
            label: "CP-\(activeSpatialReference.controlPoints.count + 1)",
            localARKit: arkitPosition,
            targetEasting: target.x,
            targetNorthing: target.y,
            targetElevation: target.z
        )
        var updated = activeSpatialReference
        updated.controlPoints.append(cp)
        updateSpatialReference(updated)
        return cp
    }
}
