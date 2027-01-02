import SwiftUI

/// Hairline-bordered rounded card surface aligned to the Sonos Swiss-industrial aesthetic.
struct SonosCardModifier: ViewModifier {
    let tokens: SonosThemeTokens
    let padding: CGFloat
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(tokens.cardBackground, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(tokens.hairline, lineWidth: 1)
            )
            .shadow(
                color: .black.opacity(tokens.cardShadowOpacity),
                radius: tokens.isDark ? 0 : 8,
                x: 0,
                y: tokens.isDark ? 0 : 2
            )
    }
}

extension View {
    func sonosCard(tokens: SonosThemeTokens, padding: CGFloat = 12, cornerRadius: CGFloat = 14) -> some View {
        modifier(SonosCardModifier(tokens: tokens, padding: padding, cornerRadius: cornerRadius))
    }

    /// Replaces legacy system-filled inspector cards with theme-aware Sonos hairline surfaces
    /// without altering existing inner padding.
    func sonosInspectorCard(cornerRadius: CGFloat = 12) -> some View {
        modifier(SonosInspectorSurfaceModifier(cornerRadius: cornerRadius))
    }
}

private struct SonosInspectorSurfaceModifier: ViewModifier {
    let cornerRadius: CGFloat
    @AppStorage(AppAppearanceTheme.storageKey) private var themeRaw = AppAppearanceTheme.systemAuto.rawValue
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let activeTheme = AppAppearanceTheme(rawValue: themeRaw) ?? .systemAuto
        let tokens = activeTheme.tokens(for: colorScheme)
        content
            .background(tokens.cardBackground, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(tokens.hairline, lineWidth: 1)
            )
    }
}

/// Tracked uppercase Swiss section header with a crisp hairline rule.
struct SonosSectionHeader: View {
    let title: String
    let count: Int?
    let tokens: SonosThemeTokens

    init(title: String, count: Int? = nil, tokens: SonosThemeTokens) {
        self.title = title
        self.count = count
        self.tokens = tokens
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Text(title.uppercased())
                    .tracking(0.8)
                if let count {
                    Text("(\(count))")
                        .monospacedDigit()
                }
                Spacer()
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(tokens.secondaryInk)

            Rectangle()
                .fill(tokens.hairline)
                .frame(height: 1)
        }
    }
}

/// Crisp action tile card with thin outline SF Symbol, bold title, and muted subtitle.
struct SonosActionTileCard: View {
    let icon: String
    let title: String
    let subtitle: String
    let tokens: SonosThemeTokens
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 22, weight: .light))
                    .foregroundStyle(tokens.isDark ? tokens.accent : tokens.primaryInk)
                    .frame(width: 28, height: 28, alignment: .leading)

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(tokens.primaryInk)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(tokens.secondaryInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 96, alignment: .leading)
            .sonosCard(tokens: tokens, padding: 14, cornerRadius: 16)
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .hoverEffect(.lift)
    }
}

/// Full-width high-contrast primary action pill (`#111111` in Daylight, `#F59E0B` in Night HPS).
struct SonosPrimaryButtonStyle: ButtonStyle {
    let tokens: SonosThemeTokens

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(tokens.primaryFillText)
            .frame(maxWidth: .infinity, minHeight: 46)
            .padding(.horizontal, 14)
            .background(
                tokens.primaryFill.opacity(configuration.isPressed ? 0.84 : 1.0),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .scaleEffect(configuration.isPressed ? 0.99 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Single-line key/value row with tabular right-aligned readout and subtle disclosure chevron.
struct SonosKeyValueRow: View {
    let label: String
    let value: String
    var showChevron: Bool = true
    let tokens: SonosThemeTokens
    var action: (() -> Void)?

    var body: some View {
        if let action {
            Button(action: action) {
                rowBody
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .hoverEffect(.highlight)
        } else {
            rowBody
                .frame(minHeight: 38)
        }
    }

    private var rowBody: some View {
        HStack(spacing: 10) {
            Text(label)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(tokens.primaryInk)
                .lineLimit(1)

            Spacer(minLength: 8)

            Text(value)
                .font(.system(size: 13, weight: .medium).monospacedDigit())
                .foregroundStyle(tokens.secondaryInk)
                .lineLimit(1)

            if showChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(tokens.tertiaryInk)
            }
        }
    }
}

/// Floating centered pill segmented switcher matching the `[3D | Split | 2D]` viewer control.
struct SonosSegmentedPill<Item: Identifiable & Hashable>: View {
    let items: [Item]
    @Binding var selection: Item
    let title: (Item) -> String
    let tokens: SonosThemeTokens

    @Namespace private var activeNamespace

    var body: some View {
        HStack(spacing: 2) {
            ForEach(items) { item in
                let isSelected = selection == item
                Button {
                    withAnimation(.snappy(duration: 0.22)) {
                        selection = item
                    }
                } label: {
                    Text(title(item))
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(isSelected ? tokens.primaryFillText : tokens.primaryInk)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(tokens.primaryFill)
                                    .matchedGeometryEffect(id: "sonosSegment", in: activeNamespace)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .hoverEffect(.highlight)
            }
        }
        .padding(4)
        .background(tokens.pillTrackBackground, in: Capsule())
        .overlay(
            Capsule()
                .stroke(tokens.hairline, lineWidth: 1)
        )
        .shadow(
            color: .black.opacity(tokens.isDark ? 0.35 : 0.08),
            radius: 12,
            x: 0,
            y: 4
        )
    }
}

/// Floating high-contrast bottom "Active Capture" pill bar (Sonos Now-Playing geometry).
struct SonosFloatingActiveBar: View {
    let title: String
    let metric: String
    let statusColor: Color
    let tokens: SonosThemeTokens
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 10) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)

                HStack(spacing: 5) {
                    Text(title)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(tokens.floatingBarPrimaryInk)
                        .lineLimit(1)
                    Text("•")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(tokens.floatingBarSecondaryInk)
                    Text(metric)
                        .font(.system(size: 12.5, weight: .medium).monospacedDigit())
                        .foregroundStyle(tokens.floatingBarSecondaryInk)
                        .lineLimit(1)
                }

                Spacer(minLength: 6)

                Text("Open")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(tokens.floatingBarSecondaryInk)

                Image(systemName: "arrow.up.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(tokens.floatingBarActionInk)
                    .frame(width: 30, height: 30)
                    .background(tokens.floatingBarActionCircle, in: Circle())
            }
            .padding(.leading, 16)
            .padding(.trailing, 8)
            .padding(.vertical, 8)
            .background(tokens.floatingBarBackground, in: Capsule())
            .overlay(
                Capsule()
                    .stroke(tokens.floatingBarBorder, lineWidth: tokens.isDark ? 1 : 0)
            )
            .shadow(
                color: .black.opacity(tokens.isDark ? 0.55 : 0.18),
                radius: 16,
                x: 0,
                y: 8
            )
        }
        .buttonStyle(.plain)
        .hoverEffect(.lift)
    }
}
