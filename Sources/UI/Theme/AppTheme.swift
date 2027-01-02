import simd
import SwiftUI

/// Semantic field-CAD color palette tuned for High-Pressure Sodium (`~2100K`) dark mode
/// and high-contrast sunlit drafting daylight mode.
public struct FieldPalette: Sendable {
    public static let sodiumAmber = Color(red: 0.961, green: 0.620, blue: 0.043) // #F59E0B
    public static let sodiumAmberDeep = Color(red: 0.706, green: 0.325, blue: 0.035) // #B45309
    public static let sodiumGlow = Color(red: 1.000, green: 0.702, blue: 0.000) // #FFB300
    public static let obsidianBackground = Color(red: 0.051, green: 0.059, blue: 0.078) // #0D0F14
    public static let obsidianSurface = Color(red: 0.086, green: 0.098, blue: 0.133) // #161922
    public static let laserCyan = Color(red: 0.133, green: 0.827, blue: 0.933) // #22D3EE
    public static let laserEmerald = Color(red: 0.133, green: 0.773, blue: 0.369) // #22C55E
    public static let safetyVermilion = Color(red: 1.000, green: 0.302, blue: 0.176) // #FF4D2D

    public static let darkClearColor = SIMD4<Float>(0.071, 0.078, 0.090, 1.0) // #121417 neutral studio charcoal
    public static let daylightClearColor = SIMD4<Float>(0.957, 0.961, 0.965, 1.0) // #F4F5F6 neutral off-white drafting paper
}

/// Swiss-industrial Sonos-inspired design tokens resolving cleanly between Daylight (matte off-white
/// + high-contrast ink) and Night HPS (`~2100K` Sodium Amber UI chrome over matte charcoal).
/// Point clouds, textured meshes, thumbnails, and photos remain strictly isolated from these tints.
public struct SonosThemeTokens: Sendable {
    public let isDark: Bool
    public let pageBackground: Color
    public let cardBackground: Color
    public let elevatedSurface: Color
    public let sheetBackground: Color
    public let hairline: Color
    public let primaryInk: Color
    public let secondaryInk: Color
    public let tertiaryInk: Color
    public let accent: Color
    public let primaryFill: Color
    public let primaryFillText: Color
    public let floatingBarBackground: Color
    public let floatingBarBorder: Color
    public let floatingBarPrimaryInk: Color
    public let floatingBarSecondaryInk: Color
    public let floatingBarActionCircle: Color
    public let floatingBarActionInk: Color
    public let pillTrackBackground: Color
    public let cardShadowOpacity: Double

    public static let light = SonosThemeTokens(
        isDark: false,
        pageBackground: Color(red: 0.969, green: 0.969, blue: 0.969), // #F7F7F7
        cardBackground: .white,
        elevatedSurface: .white,
        sheetBackground: .white,
        hairline: Color(red: 0.898, green: 0.898, blue: 0.898), // #E5E5E5
        primaryInk: Color(red: 0.067, green: 0.067, blue: 0.067), // #111111
        secondaryInk: Color(red: 0.431, green: 0.431, blue: 0.451), // #6E6E73
        tertiaryInk: Color(red: 0.557, green: 0.557, blue: 0.576), // #8E8E93
        accent: Color(red: 0.067, green: 0.067, blue: 0.067), // #111111
        primaryFill: Color(red: 0.067, green: 0.067, blue: 0.067), // #111111
        primaryFillText: .white,
        floatingBarBackground: Color(red: 0.067, green: 0.067, blue: 0.067), // #111111
        floatingBarBorder: .clear,
        floatingBarPrimaryInk: .white,
        floatingBarSecondaryInk: Color(red: 0.631, green: 0.631, blue: 0.651), // #A1A1A6
        floatingBarActionCircle: .white,
        floatingBarActionInk: Color(red: 0.067, green: 0.067, blue: 0.067), // #111111
        pillTrackBackground: .white,
        cardShadowOpacity: 0.04
    )

    public static let darkHPS = SonosThemeTokens(
        isDark: true,
        pageBackground: Color(red: 0.043, green: 0.047, blue: 0.055), // #0B0C0E
        cardBackground: Color(red: 0.082, green: 0.090, blue: 0.106), // #15171B
        elevatedSurface: Color(red: 0.110, green: 0.122, blue: 0.145), // #1C1F25
        sheetBackground: Color(red: 0.071, green: 0.078, blue: 0.094), // #121418
        hairline: Color(red: 0.149, green: 0.161, blue: 0.188), // #262930
        primaryInk: Color(red: 0.949, green: 0.937, blue: 0.914), // #F2EFE9
        secondaryInk: Color(red: 0.580, green: 0.565, blue: 0.533), // #949088
        tertiaryInk: Color(red: 0.420, green: 0.408, blue: 0.384), // #6B6862
        accent: FieldPalette.sodiumAmber,
        primaryFill: FieldPalette.sodiumAmber,
        primaryFillText: Color(red: 0.043, green: 0.047, blue: 0.055), // #0B0C0E
        floatingBarBackground: Color(red: 0.090, green: 0.086, blue: 0.078), // #171614
        floatingBarBorder: FieldPalette.sodiumAmber.opacity(0.45),
        floatingBarPrimaryInk: Color(red: 0.949, green: 0.937, blue: 0.914), // #F2EFE9
        floatingBarSecondaryInk: Color(red: 0.659, green: 0.635, blue: 0.596), // #A8A298
        floatingBarActionCircle: FieldPalette.sodiumAmber,
        floatingBarActionInk: Color(red: 0.043, green: 0.047, blue: 0.055), // #0B0C0E
        pillTrackBackground: Color(red: 0.082, green: 0.090, blue: 0.106), // #15171B
        cardShadowOpacity: 0.0
    )
}

/// Appearance themes selectable by field technicians in low-light mechanical rooms or direct sun.
public enum AppAppearanceTheme: String, CaseIterable, Identifiable, Sendable {
    case hpsDark
    case daylightHighContrast
    case systemAuto

    public static let storageKey = "appAppearanceTheme"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .hpsDark: "HPS Dark"
        case .daylightHighContrast: "Daylight"
        case .systemAuto: "Auto"
        }
    }

    public var shortBadge: String {
        switch self {
        case .hpsDark: "HPS"
        case .daylightHighContrast: "DAY"
        case .systemAuto: "AUTO"
        }
    }

    public var systemImage: String {
        switch self {
        case .hpsDark: "sun.haze.fill"
        case .daylightHighContrast: "sun.max.fill"
        case .systemAuto: "circle.lefthalf.filled"
        }
    }

    public var nextTheme: AppAppearanceTheme {
        switch self {
        case .hpsDark: .daylightHighContrast
        case .daylightHighContrast: .systemAuto
        case .systemAuto: .hpsDark
        }
    }

    public var preferredColorScheme: ColorScheme? {
        switch self {
        case .hpsDark: .dark
        case .daylightHighContrast: .light
        case .systemAuto: nil
        }
    }

    public var accentColor: Color {
        switch self {
        case .hpsDark: FieldPalette.sodiumAmber
        case .daylightHighContrast: Color(red: 0.067, green: 0.067, blue: 0.067)
        case .systemAuto: FieldPalette.sodiumAmber
        }
    }

    public var accentForegroundColor: Color {
        switch self {
        case .hpsDark: Color(red: 0.043, green: 0.047, blue: 0.055)
        case .daylightHighContrast: .white
        case .systemAuto: Color(red: 0.043, green: 0.047, blue: 0.055)
        }
    }

    public func isDarkViewport(systemColorScheme: ColorScheme) -> Bool {
        switch self {
        case .hpsDark: true
        case .daylightHighContrast: false
        case .systemAuto: systemColorScheme == .dark
        }
    }

    public func tokens(for systemColorScheme: ColorScheme) -> SonosThemeTokens {
        isDarkViewport(systemColorScheme: systemColorScheme) ? .darkHPS : .light
    }

    public func accentColor(for systemColorScheme: ColorScheme) -> Color {
        tokens(for: systemColorScheme).accent
    }

    public func accentForegroundColor(for systemColorScheme: ColorScheme) -> Color {
        tokens(for: systemColorScheme).primaryFillText
    }

    public func viewportClearColor(systemColorScheme: ColorScheme) -> SIMD4<Float> {
        isDarkViewport(systemColorScheme: systemColorScheme)
            ? FieldPalette.darkClearColor
            : FieldPalette.daylightClearColor
    }
}
