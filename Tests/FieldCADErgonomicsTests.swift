import CoreGraphics
@testable import PointCloudScanner
import RealityGeometryCore
import simd
import XCTest

final class FieldCADErgonomicsTests: XCTestCase {
    func testOrthographicProjectionAndParallelRays() {
        var camera = OrbitCameraController(
            target: SIMD3<Float>(0, 1, 0),
            yaw: 0.4,
            pitch: 0.35,
            distance: 5.0
        )
        camera.isOrthographic = true
        let viewport = CGSize(width: 1024, height: 768)

        let r1 = camera.ray(fromScreenPoint: CGPoint(x: 200, y: 200), viewportSize: viewport)
        let r2 = camera.ray(fromScreenPoint: CGPoint(x: 800, y: 600), viewportSize: viewport)
        XCTAssertGreaterThan(simd_dot(r1.direction, r2.direction), 0.9999)

        let projected = camera.project(worldPoint: camera.target, viewportSize: viewport)
        XCTAssertNotNil(projected)
        if let projected {
            XCTAssertEqual(projected.x, viewport.width * 0.5, accuracy: 2.0)
            XCTAssertEqual(projected.y, viewport.height * 0.5, accuracy: 2.0)
        }

        // Verify polar plan views (`TOP` & `BOTTOM`) never produce NaNs in viewMatrix
        for preset in [CameraViewPreset.top, .bottom] {
            var planCam = camera
            planCam.setStandardView(preset, autoOrtho: true)
            XCTAssertTrue(planCam.isOrthographic)
            let m = planCam.viewMatrix
            for c in 0 ..< 4 {
                for r in 0 ..< 4 {
                    XCTAssertFalse(m[c][r].isNaN, "NaN in \(preset) viewMatrix[\(c)][\(r)]")
                    XCTAssertFalse(m[c][r].isInfinite, "Inf in \(preset) viewMatrix[\(c)][\(r)]")
                }
            }
        }
    }

    func testCameraStandardViewPresetsAndAutoOrtho() {
        var camera = OrbitCameraController()
        let box = BoundingBox3D(min: SIMD3(-2, 0, -2), max: SIMD3(2, 3, 2))

        camera.setStandardView(.front, bounds: box, autoOrtho: true)
        XCTAssertTrue(camera.isOrthographic)
        XCTAssertEqual(camera.yaw, 0.0, accuracy: 0.001)
        XCTAssertEqual(camera.pitch, 0.0, accuracy: 0.001)

        camera.setStandardView(.right, bounds: box, autoOrtho: true)
        XCTAssertTrue(camera.isOrthographic)
        XCTAssertEqual(camera.yaw, .pi * 0.5, accuracy: 0.001)

        camera.setStandardView(.left, bounds: box, autoOrtho: true)
        XCTAssertTrue(camera.isOrthographic)
        XCTAssertEqual(camera.yaw, -.pi * 0.5, accuracy: 0.001)

        camera.setStandardView(.back, bounds: box, autoOrtho: true)
        XCTAssertTrue(camera.isOrthographic)
        XCTAssertEqual(camera.yaw, .pi, accuracy: 0.001)

        camera.setStandardView(.homeIso, bounds: box, autoOrtho: true)
        XCTAssertFalse(camera.isOrthographic)
        XCTAssertEqual(camera.target.x, 0, accuracy: 0.001)
        XCTAssertEqual(camera.target.y, 1.5, accuracy: 0.001)
    }

    func testCropBoxGripHitTestAndAxisDragClamping() {
        let box = BoundingBox3D(min: SIMD3(-2, 0, -2), max: SIMD3(2, 3, 2))
        let scanBounds = BoundingBox3D(min: SIMD3(-3, -0.2, -3), max: SIMD3(3, 3.2, 3))
        var camera = OrbitCameraController()
        camera.fit(bounds: box)
        let viewport = CGSize(width: 1024, height: 768)

        let plusXPos = CropBoxFaceHandle.maxX.handleWorldPosition(in: box)
        let plusXScreen = camera.project(worldPoint: plusXPos, viewportSize: viewport)
        XCTAssertNotNil(plusXScreen)
        if let plusXScreen {
            let hit = CropBoxGripMath.hitTestHandle(
                screenPoint: plusXScreen,
                viewportSize: viewport,
                camera: camera,
                box: box
            )
            XCTAssertEqual(hit, .maxX)
        }

        // Ray-to-axis drag recovery along +X
        let targetWorldX = plusXPos + SIMD3<Float>(0.75, 0, 0)
        let t = CropBoxGripMath.projectRayOntoAxis(
            rayOrigin: SIMD3<Float>(targetWorldX.x, 1.5, 6.0),
            rayDirection: SIMD3<Float>(0, 0, -1),
            axisOrigin: plusXPos,
            axisDirection: CropBoxFaceHandle.maxX.axisDirection
        )
        XCTAssertNotNil(t)
        XCTAssertEqual(t ?? 0, 0.75, accuracy: 0.001)

        // Ensure minSpan prevents box inversion and clampBounds caps extreme drags
        let shrunk = CropBoxGripMath.updatedBox(box, moving: .maxX, toAxisCoordinate: -10.0, clampBounds: scanBounds, minSpan: 0.25)
        XCTAssertEqual(shrunk.maxX, box.minX + 0.25, accuracy: 0.001)
        let expanded = CropBoxGripMath.updatedBox(box, moving: .maxX, toAxisCoordinate: 50.0, clampBounds: scanBounds, minSpan: 0.25)
        XCTAssertEqual(expanded.maxX, scanBounds.maxX + 0.1, accuracy: 0.001)
    }

    func testHPSThemePaletteAndClearColor() {
        XCTAssertEqual(AppAppearanceTheme.hpsDark.preferredColorScheme, .dark)
        XCTAssertEqual(AppAppearanceTheme.daylightHighContrast.preferredColorScheme, .light)
        XCTAssertNil(AppAppearanceTheme.systemAuto.preferredColorScheme)

        let darkClear = AppAppearanceTheme.hpsDark.viewportClearColor(systemColorScheme: .light)
        let lightClear = AppAppearanceTheme.daylightHighContrast.viewportClearColor(systemColorScheme: .dark)
        XCTAssertLessThan(darkClear.x, 0.15)
        XCTAssertGreaterThan(lightClear.x, 0.80)

        XCTAssertEqual(AppAppearanceTheme.hpsDark.nextTheme, .daylightHighContrast)
        XCTAssertEqual(AppAppearanceTheme.daylightHighContrast.nextTheme, .systemAuto)
        XCTAssertEqual(AppAppearanceTheme.systemAuto.nextTheme, .hpsDark)
    }

    func testSonosThemeTokensAndNeutralIsolation() {
        let lightTokens = AppAppearanceTheme.systemAuto.tokens(for: .light)
        let darkTokens = AppAppearanceTheme.systemAuto.tokens(for: .dark)
        XCTAssertFalse(lightTokens.isDark)
        XCTAssertTrue(darkTokens.isDark)

        let autoLightClear = AppAppearanceTheme.systemAuto.viewportClearColor(systemColorScheme: .light)
        let autoDarkClear = AppAppearanceTheme.systemAuto.viewportClearColor(systemColorScheme: .dark)
        XCTAssertGreaterThan(autoLightClear.x, 0.90)
        XCTAssertLessThan(autoDarkClear.x, 0.12)
        // Strict neutral studio backdrop (R == G == B within 0.03)
        XCTAssertEqual(autoLightClear.x, autoLightClear.y, accuracy: 0.02)
        XCTAssertEqual(autoDarkClear.x, autoDarkClear.y, accuracy: 0.03)

        XCTAssertEqual(ViewerCanvasLayoutMode.allCases, [.threeD, .split, .twoD])

        // Neutral measurement & crop overlays should not carry amber tint bleed
        var snapshot = RenderSceneSnapshot()
        snapshot.cropPreviewBox = BoundingBox3D(min: SIMD3(-1, 0, -1), max: SIMD3(1, 2, 1))
        snapshot.activeCropHandle = .maxX
        snapshot.measurements = [
            Measurement3D(
                start: SIMD3(0, 0, 0),
                end: SIMD3(1, 0, 0)
            ),
        ]
        let buffers = SceneOverlayGeometryBuilder.buildOverlays(from: snapshot)
        XCTAssertFalse(buffers.lines.isEmpty)
        for v in buffers.lines {
            XCTAssertFalse(v.x.isNaN || v.y.isNaN || v.z.isNaN)
        }
        // Highlighted crop grip should use cyan (b > r), not amber
        let hasHighlightedCyan = buffers.triangles.contains { $0.b > $0.r && $0.g > 180 && $0.b > 200 }
        XCTAssertTrue(hasHighlightedCyan)
    }
}
