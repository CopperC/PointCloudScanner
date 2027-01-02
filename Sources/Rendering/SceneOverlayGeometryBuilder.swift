import Foundation
import simd

struct OverlayLineVertex {
    var x: Float
    var y: Float
    var z: Float
    var r: UInt8
    var g: UInt8
    var b: UInt8
    var a: UInt8
}

struct OverlayGeometryBuffers {
    var lines: [OverlayLineVertex] = []
    var triangles: [OverlayLineVertex] = []
}

/// Stateless CPU builder producing 3D wireframe and translucent quad vertex buffers from a `RenderSceneSnapshot`.
enum SceneOverlayGeometryBuilder {
    static func buildFloorGrid(halfExtent: Int = 5, isDarkViewport: Bool = true) -> [OverlayLineVertex] {
        var lines: [OverlayLineVertex] = []
        let y: Float = -0.01
        let axisColor: (UInt8, UInt8, UInt8, UInt8) = isDarkViewport ? (86, 94, 108, 115) : (148, 154, 164, 95)
        let minorColor: (UInt8, UInt8, UInt8, UInt8) = isDarkViewport ? (58, 64, 76, 62) : (186, 192, 200, 52)
        for i in -halfExtent ... halfExtent {
            let f = Float(i)
            let c = i == 0 ? axisColor : minorColor
            appendSegment(from: SIMD3<Float>(f, y, Float(-halfExtent)), to: SIMD3<Float>(f, y, Float(halfExtent)), color: c, to: &lines)
            appendSegment(from: SIMD3<Float>(Float(-halfExtent), y, f), to: SIMD3<Float>(Float(halfExtent), y, f), color: c, to: &lines)
        }
        appendSegment(from: SIMD3<Float>(0, 0, 0), to: SIMD3<Float>(0.5, 0, 0), color: (255, 70, 70, 220), to: &lines)
        appendSegment(from: SIMD3<Float>(0, 0, 0), to: SIMD3<Float>(0, 0.5, 0), color: (56, 200, 92, 220), to: &lines)
        appendSegment(from: SIMD3<Float>(0, 0, 0), to: SIMD3<Float>(0, 0, 0.5), color: (56, 140, 245, 220), to: &lines)
        return lines
    }

    static func buildOverlays(from scene: RenderSceneSnapshot) -> OverlayGeometryBuffers {
        var lines: [OverlayLineVertex] = []
        var triangles: [OverlayLineVertex] = []

        if let box = scene.cropPreviewBox {
            appendBoxWireframe(box, color: (56, 214, 255, 235), to: &lines)
            appendCropBoxGrips(
                box,
                active: scene.activeCropHandle,
                hovered: scene.hoveredCropHandle,
                lines: &lines,
                triangles: &triangles
            )
        }

        let measureTickColor: (UInt8, UInt8, UInt8, UInt8) = scene.isDarkViewport ? (235, 240, 248, 255) : (26, 30, 36, 255)
        for m in scene.measurements {
            appendSegment(from: m.start, to: m.end, color: (36, 166, 224, 255), to: &lines)
            appendCrosshair(at: m.start, radius: 0.045, color: measureTickColor, to: &lines)
            appendCrosshair(at: m.end, radius: 0.045, color: measureTickColor, to: &lines)
        }

        if let pending = scene.pendingMeasurementStart {
            appendCrosshair(at: pending, radius: 0.06, color: (48, 209, 88, 255), to: &lines)
        }

        if scene.showBIMObjects {
            appendBIMOverlays(from: scene, lines: &lines, triangles: &triangles)
        }

        for kf in scene.keyframes {
            appendCameraFrustum(kf, color: (180, 242, 255, 220), to: &lines)
        }

        for cp in scene.controlPoints where cp.isEnabled {
            let p = cp.localARKit
            let beaconTop = p + SIMD3<Float>(0, 0.28, 0)
            let beaconColor: (UInt8, UInt8, UInt8, UInt8) = (255, 76, 220, 255)
            appendCrosshair(at: p, radius: 0.08, color: beaconColor, to: &lines)
            appendSegment(from: p, to: beaconTop, color: (255, 255, 255, 240), to: &lines)
            appendCrosshair(at: beaconTop, radius: 0.055, color: (255, 232, 72, 255), to: &lines)
        }

        if scene.showTopologyOverlay, let topology = scene.sceneTopology {
            for edge in topology.edges {
                let color: (UInt8, UInt8, UInt8, UInt8) = switch edge.kind {
                case .concaveInterior: (64, 232, 148, 235)
                case .convexExterior: (255, 168, 48, 245)
                case .freeSilhouette: (186, 134, 255, 225)
                }
                appendSegment(from: edge.start, to: edge.end, color: color, to: &lines)
                appendCrosshair(at: edge.start, radius: 0.035, color: color, to: &lines)
                appendCrosshair(at: edge.end, radius: 0.035, color: color, to: &lines)
            }
        }

        if scene.showFloorGrid {
            let rad = Float(scene.trueNorthAzimuthDegrees * .pi / 180.0)
            let northDir = SIMD3<Float>(-sin(rad), 0, -cos(rad))
            let eastDir = SIMD3<Float>(cos(rad), 0, -sin(rad))
            let compassOrigin = SIMD3<Float>(0, 0.02, 0)
            let tip = compassOrigin + northDir * 1.15
            let headBase = compassOrigin + northDir * 0.88
            let northColor: (UInt8, UInt8, UInt8, UInt8) = (56, 238, 178, 255)
            appendSegment(from: compassOrigin, to: tip, color: northColor, to: &lines)
            appendSegment(from: tip, to: headBase + eastDir * 0.14, color: northColor, to: &lines)
            appendSegment(from: tip, to: headBase - eastDir * 0.14, color: northColor, to: &lines)
        }

        if let plane = scene.planarSelection {
            for pt in plane.innerPickedPoints {
                appendCrosshair(at: pt, radius: 0.06, color: (64, 240, 255, 255), to: &lines)
            }
            for pt in plane.primaryAuxPickedPoints {
                appendCrosshair(at: pt, radius: 0.065, color: (116, 160, 255, 255), to: &lines)
            }
            for pt in plane.secondaryAuxPickedPoints {
                appendCrosshair(at: pt, radius: 0.065, color: (244, 92, 198, 255), to: &lines)
            }
            appendPlanarSelectionVisuals(
                plane,
                scene: scene,
                lines: &lines,
                triangles: &triangles
            )
        } else {
            for seed in scene.planarSeedPicks {
                appendCrosshair(at: seed, radius: 0.055, color: (56, 240, 255, 255), to: &lines)
            }
        }

        return OverlayGeometryBuffers(lines: lines, triangles: triangles)
    }

    private static func appendBIMOverlays(
        from scene: RenderSceneSnapshot,
        lines: inout [OverlayLineVertex],
        triangles: inout [OverlayLineVertex]
    ) {
        for edge in scene.structuralEdges {
            appendSegment(from: edge.start, to: edge.end, color: (64, 232, 134, 245), to: &lines)
        }
        for corner in scene.structuralCorners {
            appendCrosshair(at: corner.position, radius: 0.085, color: (255, 244, 168, 255), to: &lines)
        }
        for opening in scene.wallOpenings where opening.corners.count == 4 {
            let isSelectedOpening = scene.isTargetSelected(.opening(opening.id))
            let baseColor: (UInt8, UInt8, UInt8, UInt8)
            let baseFill: (UInt8, UInt8, UInt8, UInt8)
            switch opening.openingClass {
            case .door:
                baseColor = (255, 160, 56, 255)
                baseFill = (255, 160, 56, isSelectedOpening ? 96 : 48)
            case .window:
                baseColor = (64, 224, 240, 255)
                baseFill = (64, 224, 240, isSelectedOpening ? 96 : 48)
            default:
                baseColor = (255, 82, 148, 255)
                baseFill = (255, 82, 148, isSelectedOpening ? 96 : 48)
            }
            let outlineColor: (UInt8, UInt8, UInt8, UInt8) = isSelectedOpening ? (255, 255, 210, 255) : baseColor
            appendQuadFill(opening.corners, color: baseFill, to: &triangles)
            appendQuadOutline(opening.corners, color: outlineColor, dashed: false, to: &lines)
            appendSegment(from: opening.corners[0], to: opening.corners[2], color: (outlineColor.0, outlineColor.1, outlineColor.2, isSelectedOpening ? 220 : 145), to: &lines)
            appendSegment(from: opening.corners[1], to: opening.corners[3], color: (outlineColor.0, outlineColor.1, outlineColor.2, isSelectedOpening ? 220 : 145), to: &lines)
        }

        for run in scene.mepRuns {
            let isSelectedRun = scene.isTargetSelected(.mepRun(run.id))
            let color: (UInt8, UInt8, UInt8, UInt8) = if isSelectedRun {
                (110, 255, 255, 255)
            } else {
                switch run.semanticClass {
                case .pipe: (242, 86, 86, 255)
                case .conduit: (252, 214, 52, 255)
                case .duct: (146, 220, 244, 255)
                default: (200, 210, 225, 240)
                }
            }
            appendSegment(from: run.start, to: run.end, color: (color.0, color.1, color.2, isSelectedRun ? 255 : 180), to: &lines)
            if run.kind == .cylinder {
                appendCylinderWireframe(run, color: color, to: &lines)
            } else {
                appendDuctWireframe(run, color: color, to: &lines)
            }
        }

        for pen in scene.penetrations {
            let isSelectedPen = scene.isTargetSelected(.penetration(pen.id))
            let pColor: (UInt8, UInt8, UInt8, UInt8) = isSelectedPen ? (110, 255, 255, 255) : (255, 68, 140, 255)
            let r = max(0.055, pen.openingDiameterOrWidthMeters * 0.65)
            appendCircle(center: pen.position, normal: pen.hostNormal, radius: r, color: pColor, to: &lines)
            if isSelectedPen {
                appendCircle(center: pen.position, normal: pen.hostNormal, radius: r * 1.4, color: (255, 255, 255, 240), to: &lines)
            }
            appendCrosshair(at: pen.position, radius: isSelectedPen ? 0.12 : 0.08, color: pColor, to: &lines)
        }

        if scene.planarSelection == nil {
            let isIFCPreviewOnly = !scene.showPointCloud
            for group in scene.classifiedGroups {
                let isSelected = scene.isTargetSelected(.group(group.id))
                let c = group.semanticClass.rgbColor
                guard let summary = group.planeSummary else {
                    // Non-planar 3D objects (RoomPlan casework/fixtures/appliances/TVs & Auto-Classify volumes)
                    if let obb = group.orientedBox {
                        let wireColor: (UInt8, UInt8, UInt8, UInt8) = isSelected
                            ? (72, 220, 255, 255)
                            : (c.x, c.y, c.z, isIFCPreviewOnly ? 235 : 155)
                        appendOrientedBoxWireframe(obb, color: wireColor, to: &lines)
                        if isSelected || isIFCPreviewOnly {
                            let fillAlpha: UInt8 = isSelected ? 64 : 42
                            let fillColor: (UInt8, UInt8, UInt8, UInt8) = isSelected
                                ? (56, 208, 255, fillAlpha)
                                : (c.x, c.y, c.z, fillAlpha)
                            appendQuadFill(obb.topQuadCorners(), color: fillColor, to: &triangles)
                            appendQuadFill(obb.frontQuadCorners(), color: fillColor, to: &triangles)
                        }
                        continue
                    }
                    guard let b = group.bounds else { continue }
                    let wireColor: (UInt8, UInt8, UInt8, UInt8) = isSelected
                        ? (72, 220, 255, 255)
                        : (c.x, c.y, c.z, isIFCPreviewOnly ? 235 : 155)
                    appendBoxWireframe(b, color: wireColor, to: &lines)
                    if isSelected || isIFCPreviewOnly {
                        let fillAlpha: UInt8 = isSelected ? 64 : 42
                        let fillColor: (UInt8, UInt8, UInt8, UInt8) = isSelected
                            ? (56, 208, 255, fillAlpha)
                            : (c.x, c.y, c.z, fillAlpha)
                        let topQuad = [
                            SIMD3<Float>(b.minX, b.maxY, b.minZ),
                            SIMD3<Float>(b.maxX, b.maxY, b.minZ),
                            SIMD3<Float>(b.maxX, b.maxY, b.maxZ),
                            SIMD3<Float>(b.minX, b.maxY, b.maxZ),
                        ]
                        let frontQuad = [
                            SIMD3<Float>(b.minX, b.minY, b.maxZ),
                            SIMD3<Float>(b.maxX, b.minY, b.maxZ),
                            SIMD3<Float>(b.maxX, b.maxY, b.maxZ),
                            SIMD3<Float>(b.minX, b.maxY, b.maxZ),
                        ]
                        appendQuadFill(topQuad, color: fillColor, to: &triangles)
                        appendQuadFill(frontQuad, color: fillColor, to: &triangles)
                    }
                    continue
                }
                let quad = summary.worldQuadCorners(atNormalOffset: 0, fallbackBounds: group.bounds)

                if isSelected {
                    appendQuadFill(quad, color: (56, 208, 255, isIFCPreviewOnly ? 92 : 58), to: &triangles)
                    appendQuadOutline(quad, color: (72, 220, 255, 255), dashed: false, to: &lines)
                    let center = (quad[0] + quad[2]) * 0.5
                    let n = simd_length(summary.normal) > 1e-5 ? simd_normalize(summary.normal) : SIMD3<Float>(0, 0, 1)
                    let frame = summary.resolvedLocalFrame(fallbackBounds: group.bounds)
                    let arrowLen = max(0.32, min(0.80, max(summary.widthMeters, summary.heightMeters) * 0.25))
                    let tip = center + n * arrowLen
                    let headBase = center + n * (arrowLen * 0.78)
                    let headR = arrowLen * 0.14
                    let arrowColor: (UInt8, UInt8, UInt8, UInt8) = (90, 255, 170, 255)
                    appendSegment(from: center, to: tip, color: arrowColor, to: &lines)
                    appendSegment(from: tip, to: headBase + frame.axisU * headR, color: arrowColor, to: &lines)
                    appendSegment(from: tip, to: headBase - frame.axisU * headR, color: arrowColor, to: &lines)
                    appendSegment(from: tip, to: headBase + frame.axisV * headR, color: arrowColor, to: &lines)
                    appendSegment(from: tip, to: headBase - frame.axisV * headR, color: arrowColor, to: &lines)
                } else if isIFCPreviewOnly {
                    appendQuadFill(quad, color: (c.x, c.y, c.z, 68), to: &triangles)
                    appendQuadOutline(quad, color: (c.x, c.y, c.z, 235), dashed: false, to: &lines)
                } else {
                    appendQuadOutline(quad, color: (c.x, c.y, c.z, 150), dashed: false, to: &lines)
                }

                if isSelected || isIFCPreviewOnly {
                    let minOff: Float
                    let maxOff: Float
                    if group.semanticClass == .wall {
                        let thickness = group.bimProfile?.revitWall?.nominalThicknessMeters ?? SemanticClass.wall.defaultExtrusionThicknessMeters
                        let locationLine = group.bimProfile?.revitWall?.locationLine ?? .finishFaceInterior
                        (minOff, maxOff) = locationLine.extrusionOffsets(thicknessMeters: thickness)
                    } else {
                        let fallbackT = summary.depthThicknessMeters > 0.01 ? summary.depthThicknessMeters : group.semanticClass.defaultExtrusionThicknessMeters
                        let thickness = group.bimProfile?.slabCovering?.nominalThicknessMeters ?? fallbackT
                        minOff = 0
                        maxOff = max(0.02, thickness)
                    }
                    let qMin = summary.worldQuadCorners(atNormalOffset: minOff, fallbackBounds: group.bounds)
                    let qMax = summary.worldQuadCorners(atNormalOffset: maxOff, fallbackBounds: group.bounds)
                    let prismColor: (UInt8, UInt8, UInt8, UInt8) = isSelected ? (64, 200, 245, 225) : (c.x, c.y, c.z, 155)
                    if abs(minOff) > 0.005 {
                        appendQuadOutline(qMin, color: prismColor, dashed: !isIFCPreviewOnly, to: &lines)
                    }
                    if abs(maxOff) > 0.005 {
                        appendQuadOutline(qMax, color: prismColor, dashed: !isIFCPreviewOnly, to: &lines)
                    }
                    for i in 0 ..< 4 {
                        appendSegment(from: qMin[i], to: qMax[i], color: prismColor, to: &lines)
                    }
                }
            }
        }
    }

    private static func appendPlanarSelectionVisuals(
        _ plane: PlanarSelectionModel,
        scene: RenderSceneSnapshot,
        lines: inout [OverlayLineVertex],
        triangles: inout [OverlayLineVertex]
    ) {
        let visibility = scene.planeVisibility
        if visibility.showSecondaryAP, let ap3 = plane.ap3Offset, let ap4 = plane.ap4Offset {
            let q3 = plane.quadCorners(atOffset: ap3)
            let q4 = plane.quadCorners(atOffset: ap4)
            appendQuadFill(q3, color: (244, 72, 188, 28), to: &triangles)
            appendQuadFill(q4, color: (244, 72, 188, 28), to: &triangles)
            appendQuadOutline(q3, color: (244, 92, 198, 210), dashed: true, to: &lines)
            appendQuadOutline(q4, color: (244, 92, 198, 210), dashed: true, to: &lines)
            for i in 0 ..< 4 {
                appendSegment(from: q3[i], to: q4[i], color: (244, 92, 198, 120), to: &lines)
            }
        }

        if visibility.showPrimaryAP, plane.coreThicknessMeters > 1e-4 {
            let q1 = plane.quadCorners(atOffset: plane.ap1Offset)
            let q2 = plane.quadCorners(atOffset: plane.ap2Offset)
            appendQuadFill(q1, color: (116, 160, 255, 36), to: &triangles)
            appendQuadFill(q2, color: (116, 160, 255, 36), to: &triangles)
            appendQuadOutline(q1, color: (116, 160, 255, 230), dashed: false, to: &lines)
            appendQuadOutline(q2, color: (116, 160, 255, 230), dashed: false, to: &lines)
            for i in 0 ..< 4 {
                appendSegment(from: q1[i], to: q2[i], color: (116, 160, 255, 175), to: &lines)
            }
        }

        if visibility.showCP {
            let qCP = plane.quadCorners(atOffset: 0)
            appendQuadFill(qCP, color: (40, 224, 255, 52), to: &triangles)
            appendQuadOutline(qCP, color: (64, 236, 255, 255), dashed: false, to: &lines)
            let midL = (qCP[0] + qCP[3]) * 0.5
            let midR = (qCP[1] + qCP[2]) * 0.5
            let midB = (qCP[0] + qCP[1]) * 0.5
            let midT = (qCP[3] + qCP[2]) * 0.5
            appendSegment(from: midL, to: midR, color: (64, 236, 255, 120), to: &lines)
            appendSegment(from: midB, to: midT, color: (64, 236, 255, 120), to: &lines)
        }

        if visibility.showNormal {
            let midU = (plane.minU + plane.maxU) * 0.5
            let midV = (plane.minV + plane.maxV) * 0.5
            let center = plane.origin + plane.axisU * midU + plane.axisV * midV
            let arrowLen = max(0.35, min(0.85, max(plane.widthMeters, plane.heightMeters) * 0.28))
            let tip = center + plane.normal * arrowLen
            let headBase = center + plane.normal * (arrowLen * 0.78)
            let headRadius = arrowLen * 0.14
            let arrowColor: (UInt8, UInt8, UInt8, UInt8) = (90, 255, 170, 255)
            appendSegment(from: center, to: tip, color: arrowColor, to: &lines)
            appendSegment(from: tip, to: headBase + plane.axisU * headRadius, color: arrowColor, to: &lines)
            appendSegment(from: tip, to: headBase - plane.axisU * headRadius, color: arrowColor, to: &lines)
            appendSegment(from: tip, to: headBase + plane.axisV * headRadius, color: arrowColor, to: &lines)
            appendSegment(from: tip, to: headBase - plane.axisV * headRadius, color: arrowColor, to: &lines)
        }

        if visibility.showExtrusionPreview, scene.previewExtrusionThicknessMeters > 0.005 {
            let (minOff, maxOff): (Float, Float) = scene.previewSemanticClass == .wall
                ? scene.previewLocationLine.extrusionOffsets(thicknessMeters: scene.previewExtrusionThicknessMeters)
                : (0, scene.previewExtrusionThicknessMeters)
            let qStart = plane.quadCorners(atOffset: minOff)
            let qEnd = plane.quadCorners(atOffset: maxOff)
            let edgeColor: (UInt8, UInt8, UInt8, UInt8) = (72, 245, 168, 225)
            let fillColor: (UInt8, UInt8, UInt8, UInt8) = (56, 225, 152, 34)
            appendQuadFill(qEnd, color: fillColor, to: &triangles)
            appendQuadOutline(qEnd, color: edgeColor, dashed: false, to: &lines)
            if abs(minOff) > 0.005 {
                appendQuadOutline(qStart, color: edgeColor, dashed: true, to: &lines)
            }
            for i in 0 ..< 4 {
                let next = (i + 1) % 4
                let sideQuad = [qStart[i], qStart[next], qEnd[next], qEnd[i]]
                appendQuadFill(sideQuad, color: fillColor, to: &triangles)
                appendSegment(from: qStart[i], to: qEnd[i], color: edgeColor, to: &lines)
            }
        }
    }

    private static func appendQuadFill(
        _ q: [SIMD3<Float>],
        color: (UInt8, UInt8, UInt8, UInt8),
        to triangles: inout [OverlayLineVertex]
    ) {
        guard q.count == 4 else { return }
        func vert(_ p: SIMD3<Float>) -> OverlayLineVertex {
            OverlayLineVertex(x: p.x, y: p.y, z: p.z, r: color.0, g: color.1, b: color.2, a: color.3)
        }
        triangles.append(vert(q[0]))
        triangles.append(vert(q[1]))
        triangles.append(vert(q[2]))
        triangles.append(vert(q[0]))
        triangles.append(vert(q[2]))
        triangles.append(vert(q[3]))
    }

    private static func appendQuadOutline(
        _ q: [SIMD3<Float>],
        color: (UInt8, UInt8, UInt8, UInt8),
        dashed: Bool,
        to lines: inout [OverlayLineVertex]
    ) {
        guard q.count == 4 else { return }
        let edges = [(q[0], q[1]), (q[1], q[2]), (q[2], q[3]), (q[3], q[0])]
        for (a, b) in edges {
            if !dashed {
                appendSegment(from: a, to: b, color: color, to: &lines)
            } else {
                let segments = 12
                for i in 0 ..< segments where i % 2 == 0 {
                    let t0 = Float(i) / Float(segments)
                    let t1 = Float(i + 1) / Float(segments)
                    appendSegment(from: a + (b - a) * t0, to: a + (b - a) * t1, color: color, to: &lines)
                }
            }
        }
    }

    private static func appendSegment(
        from a: SIMD3<Float>,
        to b: SIMD3<Float>,
        color: (UInt8, UInt8, UInt8, UInt8),
        to lines: inout [OverlayLineVertex]
    ) {
        lines.append(OverlayLineVertex(x: a.x, y: a.y, z: a.z, r: color.0, g: color.1, b: color.2, a: color.3))
        lines.append(OverlayLineVertex(x: b.x, y: b.y, z: b.z, r: color.0, g: color.1, b: color.2, a: color.3))
    }

    private static func appendCrosshair(
        at p: SIMD3<Float>,
        radius r: Float,
        color: (UInt8, UInt8, UInt8, UInt8),
        to lines: inout [OverlayLineVertex]
    ) {
        appendSegment(from: p - SIMD3<Float>(r, 0, 0), to: p + SIMD3<Float>(r, 0, 0), color: color, to: &lines)
        appendSegment(from: p - SIMD3<Float>(0, r, 0), to: p + SIMD3<Float>(0, r, 0), color: color, to: &lines)
        appendSegment(from: p - SIMD3<Float>(0, 0, r), to: p + SIMD3<Float>(0, 0, r), color: color, to: &lines)
    }

    private static func appendCircle(
        center: SIMD3<Float>,
        normal: SIMD3<Float>,
        radius: Float,
        color: (UInt8, UInt8, UInt8, UInt8),
        to lines: inout [OverlayLineVertex]
    ) {
        let segments = 16
        let n = simd_normalize(normal)
        let ref = abs(n.y) < 0.85 ? SIMD3<Float>(0, 1, 0) : SIMD3<Float>(1, 0, 0)
        let u = simd_normalize(simd_cross(n, ref))
        let v = simd_normalize(simd_cross(n, u))
        for i in 0 ..< segments {
            let a0 = (Float(i) / Float(segments)) * (.pi * 2)
            let a1 = (Float(i + 1) / Float(segments)) * (.pi * 2)
            let p0 = center + (u * cos(a0) + v * sin(a0)) * radius
            let p1 = center + (u * cos(a1) + v * sin(a1)) * radius
            appendSegment(from: p0, to: p1, color: color, to: &lines)
        }
    }

    private static func appendCylinderWireframe(
        _ run: MEPRunPrimitive3D,
        color: (UInt8, UInt8, UInt8, UInt8),
        to lines: inout [OverlayLineVertex]
    ) {
        let axis = run.axis
        let r = max(0.015, run.radiusMeters)
        let ref = abs(axis.y) < 0.85 ? SIMD3<Float>(0, 1, 0) : SIMD3<Float>(1, 0, 0)
        let u = simd_normalize(simd_cross(axis, ref))
        let v = simd_normalize(simd_cross(axis, u))
        appendCircle(center: run.start, normal: axis, radius: r, color: color, to: &lines)
        appendCircle(center: run.end, normal: axis, radius: r, color: color, to: &lines)
        for k in 0 ..< 4 {
            let ang = Float(k) * (.pi * 0.5)
            let offset = (u * cos(ang) + v * sin(ang)) * r
            appendSegment(from: run.start + offset, to: run.end + offset, color: color, to: &lines)
        }
    }

    private static func appendDuctWireframe(
        _ run: MEPRunPrimitive3D,
        color: (UInt8, UInt8, UInt8, UInt8),
        to lines: inout [OverlayLineVertex]
    ) {
        let axis = run.axis
        let worldUp = SIMD3<Float>(0, 1, 0)
        let u = abs(simd_dot(axis, worldUp)) < 0.85 ? simd_normalize(simd_cross(axis, worldUp)) : SIMD3<Float>(1, 0, 0)
        let v = abs(simd_dot(axis, worldUp)) < 0.85 ? simd_normalize(simd_cross(u, axis)) : SIMD3<Float>(0, 0, 1)
        let hw = run.widthMeters * 0.5
        let hh = run.heightMeters * 0.5
        let cornersOffset: [SIMD3<Float>] = [
            -u * hw - v * hh,
            u * hw - v * hh,
            u * hw + v * hh,
            -u * hw + v * hh,
        ]
        let s = cornersOffset.map { run.start + $0 }
        let e = cornersOffset.map { run.end + $0 }
        appendQuadOutline(s, color: color, dashed: false, to: &lines)
        appendQuadOutline(e, color: color, dashed: false, to: &lines)
        for i in 0 ..< 4 {
            appendSegment(from: s[i], to: e[i], color: color, to: &lines)
        }
    }

    private static func appendCameraFrustum(
        _ kf: PosedKeyframe,
        color: (UInt8, UInt8, UInt8, UInt8),
        to lines: inout [OverlayLineVertex]
    ) {
        let pos = kf.cameraPosition
        let fwd = kf.cameraForward
        let up = kf.cameraUp
        let right = simd_normalize(simd_cross(fwd, up))
        let correctedUp = simd_normalize(simd_cross(right, fwd))
        let depth: Float = 0.22
        let hw: Float = 0.14
        let hh: Float = 0.10
        let center = pos + fwd * depth
        let c0 = center - right * hw - correctedUp * hh
        let c1 = center + right * hw - correctedUp * hh
        let c2 = center + right * hw + correctedUp * hh
        let c3 = center - right * hw + correctedUp * hh
        appendQuadOutline([c0, c1, c2, c3], color: color, dashed: false, to: &lines)
        for c in [c0, c1, c2, c3] {
            appendSegment(from: pos, to: c, color: color, to: &lines)
        }
    }

    private static func appendOrientedBoxWireframe(
        _ obb: OrientedBoundingBox3D,
        color: (UInt8, UInt8, UInt8, UInt8),
        to lines: inout [OverlayLineVertex]
    ) {
        let c = obb.worldCorners()
        guard c.count == 8 else { return }
        let edges: [(Int, Int)] = [
            (0, 1), (1, 2), (2, 3), (3, 0),
            (4, 5), (5, 6), (6, 7), (7, 4),
            (0, 4), (1, 5), (2, 6), (3, 7),
        ]
        for (i, j) in edges {
            appendSegment(from: c[i], to: c[j], color: color, to: &lines)
        }
    }

    private static func appendBoxWireframe(
        _ box: BoundingBox3D,
        color: (UInt8, UInt8, UInt8, UInt8),
        to lines: inout [OverlayLineVertex]
    ) {
        let c000 = SIMD3<Float>(box.minX, box.minY, box.minZ)
        let c100 = SIMD3<Float>(box.maxX, box.minY, box.minZ)
        let c010 = SIMD3<Float>(box.minX, box.maxY, box.minZ)
        let c110 = SIMD3<Float>(box.maxX, box.maxY, box.minZ)
        let c001 = SIMD3<Float>(box.minX, box.minY, box.maxZ)
        let c101 = SIMD3<Float>(box.maxX, box.minY, box.maxZ)
        let c011 = SIMD3<Float>(box.minX, box.maxY, box.maxZ)
        let c111 = SIMD3<Float>(box.maxX, box.maxY, box.maxZ)

        let edges: [(SIMD3<Float>, SIMD3<Float>)] = [
            (c000, c100), (c100, c110), (c110, c010), (c010, c000),
            (c001, c101), (c101, c111), (c111, c011), (c011, c001),
            (c000, c001), (c100, c101), (c110, c111), (c010, c011),
        ]
        for (a, b) in edges {
            appendSegment(from: a, to: b, color: color, to: &lines)
        }
    }

    private static func appendCropBoxGrips(
        _ box: BoundingBox3D,
        active: CropBoxFaceHandle?,
        hovered: CropBoxFaceHandle?,
        lines: inout [OverlayLineVertex],
        triangles: inout [OverlayLineVertex]
    ) {
        let stem = CropBoxGripMath.stemLength(for: box)
        for handle in CropBoxFaceHandle.allCases {
            let isHighlighted = (handle == active || handle == hovered)
            let faceCenter = handle.faceCenter(in: box)
            let tip = faceCenter + handle.outwardNormal * stem
            let r = CropBoxGripMath.gripRadius(for: box, isHighlighted: isHighlighted)
            let color: (UInt8, UInt8, UInt8, UInt8) = isHighlighted
                ? (34, 211, 238, 255)
                : handle.baseColorRGBA
            let fillColor: (UInt8, UInt8, UInt8, UInt8) = (color.0, color.1, color.2, isHighlighted ? 235 : 185)

            appendSegment(from: faceCenter, to: tip, color: color, to: &lines)
            appendOctahedronHandle(
                center: tip,
                radius: r,
                colors: (line: color, fill: fillColor),
                lines: &lines,
                triangles: &triangles
            )

            if isHighlighted {
                let quad = handle.faceQuadCorners(in: box)
                appendQuadFill(quad, color: (34, 211, 238, 42), to: &triangles)
                appendQuadOutline(quad, color: (34, 211, 238, 245), dashed: false, to: &lines)
            }
        }
    }

    private static func appendOctahedronHandle(
        center c: SIMD3<Float>,
        radius r: Float,
        colors: (line: (UInt8, UInt8, UInt8, UInt8), fill: (UInt8, UInt8, UInt8, UInt8)),
        lines: inout [OverlayLineVertex],
        triangles: inout [OverlayLineVertex]
    ) {
        let lineColor = colors.line
        let fillColor = colors.fill
        let px = c + SIMD3<Float>(r, 0, 0)
        let nx = c - SIMD3<Float>(r, 0, 0)
        let py = c + SIMD3<Float>(0, r, 0)
        let ny = c - SIMD3<Float>(0, r, 0)
        let pz = c + SIMD3<Float>(0, 0, r)
        let nz = c - SIMD3<Float>(0, 0, r)

        let faces: [(SIMD3<Float>, SIMD3<Float>, SIMD3<Float>)] = [
            (py, px, pz), (py, pz, nx), (py, nx, nz), (py, nz, px),
            (ny, pz, px), (ny, nx, pz), (ny, nz, nx), (ny, px, nz),
        ]
        for (a, b, d) in faces {
            triangles.append(OverlayLineVertex(x: a.x, y: a.y, z: a.z, r: fillColor.0, g: fillColor.1, b: fillColor.2, a: fillColor.3))
            triangles.append(OverlayLineVertex(x: b.x, y: b.y, z: b.z, r: fillColor.0, g: fillColor.1, b: fillColor.2, a: fillColor.3))
            triangles.append(OverlayLineVertex(x: d.x, y: d.y, z: d.z, r: fillColor.0, g: fillColor.1, b: fillColor.2, a: fillColor.3))
        }
        let edges: [(SIMD3<Float>, SIMD3<Float>)] = [
            (px, pz), (pz, nx), (nx, nz), (nz, px),
            (py, px), (py, nx), (py, pz), (py, nz),
            (ny, px), (ny, nx), (ny, pz), (ny, nz),
        ]
        for (a, b) in edges {
            appendSegment(from: a, to: b, color: lineColor, to: &lines)
        }
    }
}
