import SwiftUI

/// Compact 5-tab workflow bar showing live operational health dots/spinners for
/// `Hygiene` -> `Datum` -> `Model` -> `Verify` -> `Deliver`.
struct WorkflowTabBarView: View {
    @Binding var selectedTool: ViewerToolTab
    let status: ScanOperationalStatus
    let showLabels: Bool

    var body: some View {
        HStack(spacing: 4) {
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
                                .font(.system(size: 10, weight: isSelected ? .bold : .medium))
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .padding(.vertical, 4)
                    .padding(.horizontal, 4)
                    .background(
                        isSelected ? Color.accentColor.opacity(0.18) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 8)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(isSelected ? Color.accentColor.opacity(0.5) : Color.clear, lineWidth: 1)
                    )
                    .foregroundStyle(isSelected ? Color.accentColor : .primary)
                }
                .buttonStyle(.plain)
                .hoverEffect(.highlight)
                .accessibilityLabel("\(tab.rawValue) — \(tabState?.summary ?? "")")
            }
        }
        .padding(4)
        .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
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
                .fill(Color.secondary.opacity(0.35))
                .frame(width: 5, height: 5)
        }
    }
}

/// One-line operational status ribbon pairing capture stage, live background activity,
/// BIM readiness, and a 1-tap contextual next-action pill.
struct OperationalStatusStripView: View {
    @AppStorage(AppAppearanceTheme.storageKey) private var themeRaw = AppAppearanceTheme.hpsDark.rawValue
    let status: ScanOperationalStatus
    let onNextAction: (RecommendedNextAction) -> Void

    var body: some View {
        let activeTheme = AppAppearanceTheme(rawValue: themeRaw) ?? .hpsDark
        HStack(spacing: 6) {
            Text(status.stage.shortBadge)
                .font(.system(size: 10, weight: .bold))
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(stageColor.opacity(0.18), in: Capsule())
                .foregroundStyle(stageColor)
                .lineLimit(1)

            if let op = status.activeOperationLabel {
                HStack(spacing: 4) {
                    ProgressView()
                        .scaleEffect(0.55)
                    Text(op)
                        .font(.system(size: 10, weight: .semibold))
                        .lineLimit(1)
                }
                .foregroundStyle(FieldPalette.laserCyan)
            } else {
                Text("\(status.bimReadyCount)/\(status.bimTotalCount) BIM Ready")
                    .font(.system(size: 10, weight: .medium).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Button {
                onNextAction(status.nextAction)
            } label: {
                Label(status.nextAction.title, systemImage: status.nextAction.systemImage)
                    .font(.system(size: 10, weight: .bold))
                    .lineLimit(1)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(activeTheme.accentColor, in: Capsule())
                    .foregroundStyle(activeTheme.accentForegroundColor)
            }
            .buttonStyle(.plain)
            .hoverEffect(.highlight)
        }
    }

    private var stageColor: Color {
        switch status.stage {
        case .envelopeOnly: .purple
        case .envelopePlusMEP: .teal
        case .lidarCloud: .green
        case .imported: .indigo
        case .demo: .blue
        }
    }
}
