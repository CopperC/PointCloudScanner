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

    public static let darkClearColor = SIMD4<Float>(0.051, 0.059, 0.078, 1.0) // #0D0F14
    public static let daylightClearColor = SIMD4<Float>(0.882, 0.910, 0.941, 1.0) // #E1E8F0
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
        case .daylightHighContrast: FieldPalette.sodiumAmberDeep
        case .systemAuto: FieldPalette.sodiumAmber
        }
    }

    public var accentForegroundColor: Color {
        switch self {
        case .hpsDark: Color(red: 0.051, green: 0.059, blue: 0.078)
        case .daylightHighContrast: .white
        case .systemAuto: .black
        }
    }

    public func isDarkViewport(systemColorScheme: ColorScheme) -> Bool {
        switch self {
        case .hpsDark: true
        case .daylightHighContrast: false
        case .systemAuto: systemColorScheme == .dark
        }
    }

    public func viewportClearColor(systemColorScheme: ColorScheme) -> SIMD4<Float> {
        isDarkViewport(systemColorScheme: systemColorScheme)
            ? FieldPalette.darkClearColor
            : FieldPalette.daylightClearColor
    }
}
