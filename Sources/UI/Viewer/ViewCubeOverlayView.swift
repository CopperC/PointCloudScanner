import simd
import SwiftUI

/// Interactive 3D CAD ViewCube with OGC WKT2 True North compass ring (iPad) and ultra-compact
/// phone mini-cube cluster (iPhone), paired with Home Fit and Orthographic / Perspective toggle.
struct ViewCubeOverlayView: View {
    let orientation: CameraOrientationState
    let trueNorthAzimuthDegrees: Double
    let isCompact: Bool
    let activeTheme: AppAppearanceTheme
    let onSelectPreset: (CameraViewPreset) -> Void
    let onOrbitDelta: (Float, Float) -> Void
    let onToggleOrthographic: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var lastDragLocation: CGPoint?

    private var tokens: SonosThemeTokens {
        activeTheme.tokens(for: colorScheme)
    }

    var body: some View {
        if isCompact {
            compactPhoneCluster
        } else {
            regularPadCluster
        }
    }

    private var regularPadCluster: some View {
        VStack(spacing: 6) {
            ZStack {
                compassRing(size: 86)
                interactiveCubeCanvas(size: 58, showFaceLabels: true)
                    .contentShape(Rectangle())
                    .gesture(orbitAndTapGesture(canvasSize: 58))
            }
            .frame(width: 86, height: 86)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("3D ViewCube Navigation")
            .accessibilityHint("Drag to orbit or tap a face to snap to an orthographic view.")

            HStack(spacing: 4) {
                Button {
                    onSelectPreset(.homeIso)
                } label: {
                    Image(systemName: "house.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(minWidth: 44, minHeight: 40)
                        .contentShape(Rectangle())
                }
                .hoverEffect(.highlight)
                .accessibilityLabel("Home Isometric View")

                Divider()
                    .frame(height: 18)

                Button(action: onToggleOrthographic) {
                    Text(orientation.isOrthographic ? "ORTHO" : "PERSP")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 8)
                        .frame(minWidth: 44, minHeight: 40)
                        .contentShape(Rectangle())
                        .background(
                            orientation.isOrthographic ? activeTheme.accentColor.opacity(0.26) : Color.clear,
                            in: Capsule()
                        )
                        .foregroundStyle(orientation.isOrthographic ? activeTheme.accentColor : .primary)
                }
                .hoverEffect(.highlight)
                .accessibilityLabel(orientation.isOrthographic ? "Switch to Perspective projection" : "Switch to Orthographic projection")
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .background(tokens.cardBackground.opacity(0.92), in: Capsule())
            .overlay(
                Capsule()
                    .stroke(tokens.hairline, lineWidth: 1)
            )
        }
    }

    private var compactPhoneCluster: some View {
        HStack(spacing: 6) {
            Menu {
                Section("Standard Views") {
                    ForEach(CameraViewPreset.allCases) { preset in
                        Button {
                            onSelectPreset(preset)
                        } label: {
                            Label(
                                preset.displayName,
                                systemImage: preset == .homeIso ? "house.fill" : "view.3d"
                            )
                        }
                    }
                }
                Divider()
                Button(action: onToggleOrthographic) {
                    Label(
                        orientation.isOrthographic ? "Switch to Perspective" : "Switch to Orthographic",
                        systemImage: orientation.isOrthographic ? "camera.aperture" : "cube.transparent"
                    )
                }
            } label: {
                ZStack(alignment: .topTrailing) {
                    interactiveCubeCanvas(size: 44, showFaceLabels: false)
                        .frame(width: 44, height: 44)
                        .background(tokens.cardBackground.opacity(0.92), in: RoundedRectangle(cornerRadius: 12))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(
                                    orientation.isOrthographic ? tokens.accent : tokens.hairline,
                                    lineWidth: orientation.isOrthographic ? 1.5 : 1
                                )
                        )

                    if orientation.isOrthographic {
                        Circle()
                            .fill(tokens.accent)
                            .frame(width: 8, height: 8)
                            .offset(x: 2, y: -2)
                    }
                }
            }
            .highPriorityGesture(
                DragGesture(minimumDistance: 6)
                    .onChanged { value in
                        let prev = lastDragLocation ?? value.startLocation
                        let dx = Float(value.location.x - prev.x)
                        let dy = Float(value.location.y - prev.y)
                        lastDragLocation = value.location
                        onOrbitDelta(dx, dy)
                    }
                    .onEnded { _ in
                        lastDragLocation = nil
                    }
            )
            .accessibilityLabel("ViewCube Menu")

            Button {
                onSelectPreset(.homeIso)
            } label: {
                Image(systemName: "house.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .background(tokens.cardBackground.opacity(0.92), in: Circle())
                    .overlay(
                        Circle()
                            .stroke(tokens.hairline, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Home Isometric Fit")
        }
    }

    private func compassRing(size: CGFloat) -> some View {
        let radius = size * 0.44
        let baseNorthAngle = orientation.yaw + Float(trueNorthAzimuthDegrees * .pi / 180.0)
        let cardinals: [(String, Float, Color)] = [
            ("N", 0, tokens.accent),
            ("E", .pi * 0.5, tokens.secondaryInk),
            ("S", .pi, tokens.secondaryInk),
            ("W", -.pi * 0.5, tokens.secondaryInk),
        ]

        return ZStack {
            Circle()
                .fill(tokens.cardBackground.opacity(0.92))
            Circle()
                .stroke(tokens.hairline, lineWidth: 1)

            ForEach(cardinals, id: \.0) { label, offsetRad, color in
                let angle = baseNorthAngle + offsetRad
                let x = CGFloat(sin(angle)) * radius
                let y = CGFloat(-cos(angle)) * radius
                Text(label)
                    .font(.system(size: label == "N" ? 10 : 8, weight: label == "N" ? .heavy : .bold, design: .monospaced))
                    .foregroundStyle(color)
                    .offset(x: x, y: y)
            }
        }
        .frame(width: size, height: size)
        .allowsHitTesting(false)
    }

    private func interactiveCubeCanvas(size: CGFloat, showFaceLabels: Bool) -> some View {
        Canvas { context, canvasSize in
            let faces = ViewCubeGeometry.projectedFaces(
                orientation: orientation,
                canvasSize: canvasSize
            )
            let isDark = tokens.isDark
            for face in faces {
                var path = Path()
                path.move(to: face.corners[0])
                for pt in face.corners.dropFirst() {
                    path.addLine(to: pt)
                }
                path.closeSubpath()

                let shade = Double(max(0.35, min(1.0, 0.55 + face.viewNormalZ * 0.45)))
                let fillColor = if isDark {
                    Color(red: 0.10 * shade + 0.04, green: 0.11 * shade + 0.045, blue: 0.13 * shade + 0.055, opacity: 0.96)
                } else {
                    Color(red: 0.85 * shade + 0.12, green: 0.85 * shade + 0.12, blue: 0.86 * shade + 0.12, opacity: 0.96)
                }
                context.fill(path, with: .color(fillColor))

                let borderColor = face.viewNormalZ > 0.75
                    ? tokens.accent
                    : (isDark ? Color.white.opacity(0.28) : Color.black.opacity(0.24))
                context.stroke(path, with: .color(borderColor), lineWidth: face.viewNormalZ > 0.75 ? 1.5 : 1.0)

                if showFaceLabels, face.viewNormalZ > 0.15 {
                    let text = Text(face.preset.shortLabel)
                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(face.viewNormalZ > 0.75 ? tokens.accent : tokens.primaryInk.opacity(0.85))
                    context.draw(text, at: face.center, anchor: .center)
                }
            }
        }
        .frame(width: size, height: size)
    }

    private func orbitAndTapGesture(canvasSize: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let dist = hypot(value.translation.width, value.translation.height)
                guard dist > 5 else { return }
                let prev = lastDragLocation ?? value.startLocation
                let dx = Float(value.location.x - prev.x)
                let dy = Float(value.location.y - prev.y)
                lastDragLocation = value.location
                onOrbitDelta(dx, dy)
            }
            .onEnded { value in
                let dist = hypot(value.translation.width, value.translation.height)
                lastDragLocation = nil
                guard dist <= 5 else { return }
                let size = CGSize(width: canvasSize, height: canvasSize)
                if let hit = ViewCubeGeometry.hitTestFace(
                    at: value.location,
                    orientation: orientation,
                    canvasSize: size
                ) {
                    onSelectPreset(hit)
                }
            }
    }
}

private enum ViewCubeGeometry {
    struct ProjectedFace {
        let preset: CameraViewPreset
        let corners: [CGPoint]
        let center: CGPoint
        let viewNormalZ: Float
        let depthZ: Float
    }

    private struct CubeFaceDef {
        let preset: CameraViewPreset
        let normal: SIMD3<Float>
        let corners: [SIMD3<Float>]
    }

    private static let faceDefs: [CubeFaceDef] = [
        CubeFaceDef(preset: .front, normal: SIMD3(0, 0, 1), corners: [SIMD3(-1, -1, 1), SIMD3(1, -1, 1), SIMD3(1, 1, 1), SIMD3(-1, 1, 1)]),
        CubeFaceDef(preset: .back, normal: SIMD3(0, 0, -1), corners: [SIMD3(1, -1, -1), SIMD3(-1, -1, -1), SIMD3(-1, 1, -1), SIMD3(1, 1, -1)]),
        CubeFaceDef(preset: .right, normal: SIMD3(1, 0, 0), corners: [SIMD3(1, -1, 1), SIMD3(1, -1, -1), SIMD3(1, 1, -1), SIMD3(1, 1, 1)]),
        CubeFaceDef(preset: .left, normal: SIMD3(-1, 0, 0), corners: [SIMD3(-1, -1, -1), SIMD3(-1, -1, 1), SIMD3(-1, 1, 1), SIMD3(-1, 1, -1)]),
        CubeFaceDef(preset: .top, normal: SIMD3(0, 1, 0), corners: [SIMD3(-1, 1, 1), SIMD3(1, 1, 1), SIMD3(1, 1, -1), SIMD3(-1, 1, -1)]),
        CubeFaceDef(preset: .bottom, normal: SIMD3(0, -1, 0), corners: [SIMD3(-1, -1, -1), SIMD3(1, -1, -1), SIMD3(1, -1, 1), SIMD3(-1, -1, 1)]),
    ]

    static func projectedFaces(orientation: CameraOrientationState, canvasSize: CGSize) -> [ProjectedFace] {
        var cam = OrbitCameraController(
            target: .zero,
            yaw: orientation.yaw,
            pitch: orientation.pitch,
            distance: 4.0
        )
        cam.isOrthographic = true
        let view = cam.viewMatrix
        let rot = simd_float3x3(
            SIMD3(view.columns.0.x, view.columns.0.y, view.columns.0.z),
            SIMD3(view.columns.1.x, view.columns.1.y, view.columns.1.z),
            SIMD3(view.columns.2.x, view.columns.2.y, view.columns.2.z)
        )
        let centerX = canvasSize.width * 0.5
        let centerY = canvasSize.height * 0.5
        let scale = min(canvasSize.width, canvasSize.height) * 0.28

        var result: [ProjectedFace] = []
        for def in faceDefs {
            let vn = rot * def.normal
            guard vn.z > -0.02 else { continue }
            var pts: [CGPoint] = []
            var sumZ: Float = 0
            for corner in def.corners {
                let v = rot * corner
                sumZ += v.z
                pts.append(CGPoint(x: centerX + CGFloat(v.x) * scale, y: centerY - CGFloat(v.y) * scale))
            }
            let c3 = rot * def.normal
            let faceCenter = CGPoint(x: centerX + CGFloat(c3.x) * scale, y: centerY - CGFloat(c3.y) * scale)
            result.append(ProjectedFace(
                preset: def.preset,
                corners: pts,
                center: faceCenter,
                viewNormalZ: vn.z,
                depthZ: sumZ * 0.25
            ))
        }
        return result.sorted { $0.depthZ < $1.depthZ }
    }

    static func hitTestFace(at point: CGPoint, orientation: CameraOrientationState, canvasSize: CGSize) -> CameraViewPreset? {
        let faces = projectedFaces(orientation: orientation, canvasSize: canvasSize)
        for face in faces.reversed() where isPoint(point, insidePolygon: face.corners) {
            return face.preset
        }
        return nil
    }

    private static func isPoint(_ p: CGPoint, insidePolygon poly: [CGPoint]) -> Bool {
        guard poly.count >= 3 else { return false }
        var inside = false
        var j = poly.count - 1
        for i in 0 ..< poly.count {
            let pi = poly[i]
            let pj = poly[j]
            let intersects = ((pi.y > p.y) != (pj.y > p.y)) &&
                (p.x < (pj.x - pi.x) * (p.y - pi.y) / ((pj.y - pi.y) + 1e-9) + pi.x)
            if intersects { inside.toggle() }
            j = i
        }
        return inside
    }
}
