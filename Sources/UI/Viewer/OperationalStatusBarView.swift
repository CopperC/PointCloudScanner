import SwiftUI

/// Compact 5-tab workflow bar showing live operational health dots/spinners for
/// `Hygiene` -> `Datum` -> `Model` -> `Verify` -> `Deliver`.
struct WorkflowTabBarView: View {
    @Binding var selectedTool: ViewerToolTab
    let status: ScanOperationalStatus
    let showLabels: Bool
    var tokens: SonosThemeTokens = .light

    var body: some View {
        HStack(spacing: 3) {
            ForEach(ViewerToolTab.allCases) { tab in
                let isSelected = selectedTool == tab
                let tabState = status.state(for: tab)
                Button {
                    selectedTool = tab
                } label: {
                    VStack(spacing: 2) {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: tab.systemImage)
                                .font(.system(size: showLabels ? 13 : 14, weight: isSelected ? .semibold : .regular))
                                .frame(height: 18)

                            statusDot(for: tabState?.health ?? .pending)
                                .offset(x: 6, y: -3)
                        }
                        if showLabels {
                            Text(tab.rawValue)
                                .font(.system(size: 10, weight: isSelected ? .semibold : .medium))
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .padding(.vertical, 3)
                    .padding(.horizontal, 3)
                    .background(
                        isSelected
                            ? (tokens.isDark ? tokens.accent.opacity(0.18) : tokens.cardBackground)
                            : Color.clear,
                        in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .stroke(
                                isSelected ? (tokens.isDark ? tokens.accent.opacity(0.55) : tokens.hairline) : Color.clear,
                                lineWidth: 1
                            )
                    )
                    .foregroundStyle(isSelected ? (tokens.isDark ? tokens.accent : tokens.primaryInk) : tokens.secondaryInk)
                }
                .buttonStyle(.plain)
                .hoverEffect(.highlight)
                .accessibilityLabel("\(tab.rawValue) — \(tabState?.summary ?? "")")
            }
        }
        .padding(3)
        .background(tokens.pageBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(tokens.hairline, lineWidth: 1)
        )
    }

    @ViewBuilder
    private func statusDot(for health: OperationalHealth) -> some View {
        switch health {
        case .busy:
            ProgressView()
                .scaleEffect(0.42)
                .frame(width: 8, height: 8)
        case .ready:
            Circle()
                .fill(FieldPalette.laserEmerald)
                .frame(width: 6, height: 6)
        case .inProgress:
            Circle()
                .fill(FieldPalette.laserCyan)
                .frame(width: 6, height: 6)
        case .attention:
            Circle()
                .fill(FieldPalette.safetyVermilion)
                .frame(width: 6, height: 6)
        case .pending:
            Circle()
                .fill(tokens.tertiaryInk.opacity(0.45))
                .frame(width: 5, height: 5)
        }
    }
}

/// Sonos-style inspector header: status dot + bold summary + tabular readiness +
/// full-width high-contrast primary action pill (`#111111` in Daylight, `#F59E0B` in Night HPS).
struct SonosOperationalHeaderView: View {
    let status: ScanOperationalStatus
    let tokens: SonosThemeTokens
    let onNextAction: (RecommendedNextAction) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Circle()
                    .fill(statusDotColor)
                    .frame(width: 8, height: 8)

                if let op = status.activeOperationLabel {
                    HStack(spacing: 6) {
                        ProgressView()
                            .scaleEffect(0.62)
                        Text(op)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(tokens.primaryInk)
                            .lineLimit(1)
                    }
                } else {
                    Text(status.stage.shortBadge)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(tokens.primaryInk)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Text(readinessText)
                    .font(.system(size: 12.5, weight: .medium).monospacedDigit())
                    .foregroundStyle(tokens.secondaryInk)
                    .lineLimit(1)
            }

            Button {
                onNextAction(status.nextAction)
            } label: {
                Label(status.nextAction.title, systemImage: status.nextAction.systemImage)
            }
            .buttonStyle(SonosPrimaryButtonStyle(tokens: tokens))
            .hoverEffect(.lift)
        }
    }

    private var statusDotColor: Color {
        if status.activeOperationLabel != nil {
            return FieldPalette.laserCyan
        }
        if status.bimTotalCount > 0, status.bimReadyCount == status.bimTotalCount {
            return FieldPalette.laserEmerald
        }
        switch status.stage {
        case .envelopeOnly:
            return tokens.accent
        case .envelopePlusMEP, .lidarCloud:
            return FieldPalette.laserEmerald
        case .imported, .demo:
            return tokens.secondaryInk
        }
    }

    private var readinessText: String {
        guard status.bimTotalCount > 0 else { return "No IFC Yet" }
        let pct = Int((Double(status.bimReadyCount) / Double(status.bimTotalCount) * 100.0).rounded())
        return "\(pct)% BIM Ready"
    }
}

/// One-line operational status ribbon pairing capture stage, live background activity,
/// BIM readiness, and a 1-tap contextual next-action pill.
struct OperationalStatusStripView: View {
    @AppStorage(AppAppearanceTheme.storageKey) private var themeRaw = AppAppearanceTheme.systemAuto.rawValue
    @Environment(\.colorScheme) private var colorScheme
    let status: ScanOperationalStatus
    let onNextAction: (RecommendedNextAction) -> Void

    var body: some View {
        let activeTheme = AppAppearanceTheme(rawValue: themeRaw) ?? .systemAuto
        let tokens = activeTheme.tokens(for: colorScheme)
        SonosOperationalHeaderView(status: status, tokens: tokens, onNextAction: onNextAction)
    }
}
