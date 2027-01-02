import SwiftUI

/// Rounded top-grabber 3-detent bottom drawer modeled after Mockup #2 (`Peek` / `Half` / `Expanded`).
/// Vertical drags attach solely to the grabber and header bar so inner `ScrollView` scrolling
/// and 3D canvas orbiting never conflict.
struct SonosBottomSheetContainer<Header: View, Content: View>: View {
    @Binding var detent: SonosSheetDetent
    let containerHeight: CGFloat
    let tokens: SonosThemeTokens
    @ViewBuilder let header: () -> Header
    @ViewBuilder let content: () -> Content

    @GestureState private var dragTranslation: CGFloat = 0

    private var baseHeight: CGFloat {
        switch detent {
        case .peek:
            min(156, containerHeight * 0.28)
        case .half:
            min(410, max(288, containerHeight * 0.45))
        case .expanded:
            max(420, containerHeight * 0.80)
        }
    }

    private var effectiveHeight: CGFloat {
        let minH = min(140, containerHeight * 0.24)
        let maxH = max(minH + 40, containerHeight * 0.86)
        return min(maxH, max(minH, baseHeight - dragTranslation))
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 10) {
                Capsule()
                    .fill(tokens.tertiaryInk.opacity(0.45))
                    .frame(width: 38, height: 4)
                    .padding(.top, 9)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        withAnimation(.snappy(duration: 0.26)) {
                            detent = nextDetent(from: detent)
                        }
                    }

                header()
                    .padding(.horizontal, 14)
                    .padding(.bottom, 10)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 6, coordinateSpace: .global)
                    .updating($dragTranslation) { value, state, _ in
                        state = value.translation.height
                    }
                    .onEnded { value in
                        let predictedH = baseHeight - value.predictedEndTranslation.height
                        withAnimation(.snappy(duration: 0.28)) {
                            detent = nearestDetent(to: predictedH)
                        }
                    }
            )

            if detent != .peek {
                Rectangle()
                    .fill(tokens.hairline)
                    .frame(height: 1)

                ScrollView {
                    content()
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .frame(height: effectiveHeight, alignment: .top)
        .frame(maxWidth: .infinity)
        .background(
            UnevenRoundedRectangle(
                topLeadingRadius: 24,
                bottomLeadingRadius: 0,
                bottomTrailingRadius: 0,
                topTrailingRadius: 24,
                style: .continuous
            )
            .fill(tokens.sheetBackground)
        )
        .overlay(alignment: .top) {
            UnevenRoundedRectangle(
                topLeadingRadius: 24,
                bottomLeadingRadius: 0,
                bottomTrailingRadius: 0,
                topTrailingRadius: 24,
                style: .continuous
            )
            .stroke(tokens.hairline, lineWidth: 1)
            .allowsHitTesting(false)
        }
        .shadow(
            color: .black.opacity(tokens.isDark ? 0.45 : 0.08),
            radius: 18,
            x: 0,
            y: -4
        )
    }

    private func nextDetent(from current: SonosSheetDetent) -> SonosSheetDetent {
        switch current {
        case .peek: .half
        case .half: .expanded
        case .expanded: .peek
        }
    }

    private func nearestDetent(to height: CGFloat) -> SonosSheetDetent {
        let peekH = min(156, containerHeight * 0.28)
        let halfH = min(410, max(288, containerHeight * 0.45))
        let expH = max(420, containerHeight * 0.80)
        let candidates: [(SonosSheetDetent, CGFloat)] = [
            (.peek, abs(height - peekH)),
            (.half, abs(height - halfH)),
            (.expanded, abs(height - expH)),
        ]
        return candidates.min(by: { $0.1 < $1.1 })?.0 ?? .half
    }
}

/// Swiss technical corner micro-label (`3D POINT CLOUD`, `2D ORTHO PLAN`) matching Mockup #2.
struct SonosCanvasCornerTag: View {
    let text: String
    let tokens: SonosThemeTokens

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
            .tracking(0.9)
            .foregroundStyle(tokens.secondaryInk)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(tokens.pageBackground.opacity(0.65), in: RoundedRectangle(cornerRadius: 4))
            .allowsHitTesting(false)
    }
}

/// Hairline split separator with centered tracked uppercase readiness/point readout.
struct SonosSplitMetricDivider: View {
    let text: String
    let tokens: SonosThemeTokens

    var body: some View {
        HStack(spacing: 10) {
            Rectangle()
                .fill(tokens.hairline)
                .frame(height: 1)

            Text(text.uppercased())
                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                .tracking(0.9)
                .foregroundStyle(tokens.secondaryInk)
                .lineLimit(1)
                .fixedSize()

            Rectangle()
                .fill(tokens.hairline)
                .frame(height: 1)
        }
        .padding(.horizontal, 12)
        .frame(height: 22)
        .background(tokens.pageBackground)
    }
}
