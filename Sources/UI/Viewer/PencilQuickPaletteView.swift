import SwiftUI

/// Compact floating quick-palette triggered by Apple Pencil Pro Squeeze or the iPad Pencil CAD button.
struct PencilQuickPaletteView: View {
    let activeTheme: AppAppearanceTheme
    let isQuickRulerActive: Bool
    let isCropEnabled: Bool
    let isOrthographic: Bool
    let pencilPrecisionMode: Bool
    let canUndo: Bool
    let canRedo: Bool
    let onToggleRuler: () -> Void
    let onLaunchPlanePick: (PlanarPickMode) -> Void
    let onToggleCropBox: () -> Void
    let onToggleOrthographic: () -> Void
    let onHomeFit: () -> Void
    let onTogglePencilPrecision: () -> Void
    let onUndo: () -> Void
    let onRedo: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "applepencil.tip")
                    .font(.caption.bold())
                    .foregroundStyle(activeTheme.accentColor)
                Text("Pencil Quick Palette")
                    .font(.caption.bold())
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 6) {
                paletteButton("Ruler", icon: "ruler", active: isQuickRulerActive, action: onToggleRuler)
                paletteButton("Crop 3D", icon: "crop", active: isCropEnabled, action: onToggleCropBox)
                paletteButton(isOrthographic ? "Ortho" : "Persp", icon: "cube.transparent", active: isOrthographic, action: onToggleOrthographic)
                paletteButton("Home", icon: "house.fill", active: false, action: onHomeFit)
            }

            HStack(spacing: 6) {
                paletteButton("3-Pt", icon: "dot.squareshape.split.2x2", active: false) { onLaunchPlanePick(.threePoint) }
                paletteButton("5-Pt", icon: "square.grid.3x3.middle.filled", active: false) { onLaunchPlanePick(.fivePoint) }
                paletteButton("7-Pt", icon: "cube.transparent.fill", active: false) { onLaunchPlanePick(.sevenPoint) }
                Button(action: onUndo) {
                    Image(systemName: "arrow.uturn.backward")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity, minHeight: 30)
                        .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .disabled(!canUndo)
                Button(action: onRedo) {
                    Image(systemName: "arrow.uturn.forward")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity, minHeight: 30)
                        .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .disabled(!canRedo)
            }

            Button(action: onTogglePencilPrecision) {
                HStack(spacing: 6) {
                    Image(systemName: pencilPrecisionMode ? "hand.draw.fill" : "hand.point.up.left.fill")
                        .font(.caption2.bold())
                    Text(pencilPrecisionMode ? "CAD Mode: Finger = Orbit • Pencil = Pick / Crop" : "Standard Mode: Pencil & Finger Orbit")
                        .font(.caption2.weight(.semibold))
                        .lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(
                    pencilPrecisionMode ? FieldPalette.laserCyan.opacity(0.18) : Color.primary.opacity(0.08),
                    in: RoundedRectangle(cornerRadius: 8)
                )
                .foregroundStyle(pencilPrecisionMode ? FieldPalette.laserCyan : .primary)
            }
            .buttonStyle(.plain)
        }
        .padding(10)
        .frame(width: 288)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(activeTheme.accentColor.opacity(0.38), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.32), radius: 10, y: 4)
    }

    private func paletteButton(_ title: String, icon: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: icon)
                    .font(.caption.bold())
                Text(title)
                    .font(.system(size: 9, weight: .bold))
            }
            .frame(maxWidth: .infinity, minHeight: 38)
            .background(
                active ? activeTheme.accentColor : Color.primary.opacity(0.08),
                in: RoundedRectangle(cornerRadius: 8)
            )
            .foregroundStyle(active ? activeTheme.accentForegroundColor : .primary)
        }
        .buttonStyle(.plain)
        .hoverEffect(.highlight)
    }
}
