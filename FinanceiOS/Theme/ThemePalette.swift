import SwiftUI

// MARK: - Color Hex & Shade Utilities

public extension Color {
    /// Initializes a SwiftUI `Color` from a `#RRGGBB` or `#RRGGBBAA` hex string.
    init(hex: String, alpha overrideAlpha: Double? = nil) {
        let cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)

        let r, g, b, a: Double
        switch cleaned.count {
        case 8:
            r = Double((value >> 24) & 0xFF) / 255.0
            g = Double((value >> 16) & 0xFF) / 255.0
            b = Double((value >> 8) & 0xFF) / 255.0
            a = overrideAlpha ?? (Double(value & 0xFF) / 255.0)
        case 6:
            r = Double((value >> 16) & 0xFF) / 255.0
            g = Double((value >> 8) & 0xFF) / 255.0
            b = Double(value & 0xFF) / 255.0
            a = overrideAlpha ?? 1.0
        case 3:
            r = Double(((value >> 8) & 0xF) * 17) / 255.0
            g = Double(((value >> 4) & 0xF) * 17) / 255.0
            b = Double((value & 0xF) * 17) / 255.0
            a = overrideAlpha ?? 1.0
        default:
            r = 0.5; g = 0.5; b = 0.5; a = overrideAlpha ?? 1.0
        }
        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }

    /// Darkens a hex color toward black by `factor` (default `0.38`, matching `shade()` in `js/theme.js`)
    /// so tinted icon chips remain crisp on light backgrounds.
    static func shaded(hex: String, by factor: Double = 0.38) -> Color {
        let cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let keep = max(0.0, min(1.0, 1.0 - factor))
        let r = Double((value >> 16) & 0xFF) * keep / 255.0
        let g = Double((value >> 8) & 0xFF) * keep / 255.0
        let b = Double(value & 0xFF) * keep / 255.0
        return Color(.sRGB, red: r, green: g, blue: b, opacity: 1.0)
    }
}

// MARK: - Static Semantic & Chart Color Tables (js/theme.js)

/// Donut & flow legend colors shared across Classic Home, Reports, and Loan Plan.
public enum FlowColors {
    public static let income            = Color(hex: "#4FCBA4")
    public static let savingsWithdrawal = Color(hex: "#7FA7E0")
    public static let expense           = Color(hex: "#F08A7E")
    public static let installments      = Color(hex: "#E3C06A")
    public static let carry             = Color(hex: "#C7CED6")
}

/// Classic Home category bar colors by rank (index 5 reserved for "Others").
public enum BarColors {
    public static let hexes: [String] = [
        "#F08A7E", "#E3C06A", "#7FA7E0", "#4FCBA4", "#B39DDB", "#9AA3AE"
    ]

    public static let colors: [Color] = hexes.map { Color(hex: $0) }

    public static func hex(at rank: Int, isOther: Bool = false) -> String {
        isOther ? hexes[5] : hexes[rank % 5]
    }

    public static func color(at rank: Int, isOther: Bool = false) -> Color {
        Color(hex: hex(at: rank, isOther: isOther))
    }

    public static func chipBackground(at rank: Int, isOther: Bool = false, isDark: Bool) -> Color {
        Color(hex: hex(at: rank, isOther: isOther), alpha: isDark ? 0.22 : 0.20)
    }

    public static func chipInk(at rank: Int, isOther: Bool = false, isDark: Bool) -> Color {
        let h = hex(at: rank, isOther: isOther)
        return isDark ? Color(hex: h) : Color.shaded(hex: h)
    }
}

/// Loan color marks (light rim for dark mode / deeper tone for light mode), indexed by `loanId % 6`.
public enum LoanOrbs {
    private static let pairs: [(dark: String, light: String)] = [
        ("#E3E7EC", "#9AA3AE"),
        ("#6FE0BD", "#2F9C7A"),
        ("#F59E92", "#C2574A"),
        ("#EBCB7A", "#B08A35"),
        ("#94B2EC", "#4E6FB0"),
        ("#C4A6EC", "#7E5BB0")
    ]

    public static func color(for loanId: Int64, isDark: Bool) -> Color {
        let idx = Int(abs(loanId)) % pairs.count
        let pair = pairs[idx]
        return Color(hex: isDark ? pair.dark : pair.light)
    }

    public static func color(for loanId: Int, isDark: Bool) -> Color {
        color(for: Int64(loanId), isDark: isDark)
    }
}

/// Asset group & kind colors plus the portfolio line chart stroke (`CHART_LINE`).
public enum AssetColors {
    public static let chartLine = Color(hex: "#8FB0EA")

    public static func hex(for kind: AssetKind) -> String {
        switch kind {
        case .gold:       return "#E3C06A"
        case .coin:       return "#D9A84E"
        case .currency:   return "#4FCBA4"
        case .crypto:     return "#7FA7E0"
        case .savings:    return "#9AA3AE"
        case .bank:       return "#7FA7E0"
        case .cash:       return "#4FCBA4"
        case .property:   return "#B39DDB"
        case .investment: return "#F08A7E"
        case .other:      return "#9AA3AE"
        }
    }

    public static func hex(for group: MarketGroup) -> String {
        switch group {
        case .gold:     return "#E3C06A"
        case .coin:     return "#D9A84E"
        case .currency: return "#4FCBA4"
        case .crypto:   return "#7FA7E0"
        }
    }

    public static func color(for kind: AssetKind) -> Color { Color(hex: hex(for: kind)) }
    public static func color(for group: MarketGroup) -> Color { Color(hex: hex(for: group)) }

    public static func chipBackground(for kind: AssetKind, isDark: Bool) -> Color {
        Color(hex: hex(for: kind), alpha: isDark ? 0.22 : 0.20)
    }

    public static func chipInk(for kind: AssetKind, isDark: Bool) -> Color {
        let h = hex(for: kind)
        return isDark ? Color(hex: h) : Color.shaded(hex: h)
    }
}

// MARK: - Skin Preview Swatches (Settings Appearance Picker)

public struct SkinPreviewSwatches {
    public let pageStart: Color
    public let pageEnd: Color
    public let hero: Color
    public let card: Color
    public let accent: Color
    public let isGradientPage: Bool
    public let hasHardBorder: Bool
    public let isNeumorphic: Bool

    public init(
        pageStart: Color,
        pageEnd: Color? = nil,
        hero: Color,
        card: Color,
        accent: Color,
        hasHardBorder: Bool = false,
        isNeumorphic: Bool = false
    ) {
        self.pageStart = pageStart
        self.pageEnd = pageEnd ?? pageStart
        self.hero = hero
        self.card = card
        self.accent = accent
        self.isGradientPage = (pageEnd != nil)
        self.hasHardBorder = hasHardBorder
        self.isNeumorphic = isNeumorphic
    }
}

// MARK: - Radii & Palette Tokens

public struct ThemeRadii {
    public let card: CGFloat
    public let hero: CGFloat
    public let tile: CGFloat
    public let sheet: CGFloat
    public let dialog: CGFloat
    public let field: CGFloat
    public let pill: CGFloat
    public let item: CGFloat
    public let navBar: CGFloat
    public let fab: CGFloat

    public static let standard = ThemeRadii(
        card: 26, hero: 28, tile: 22, sheet: 30, dialog: 28,
        field: 19, pill: 20, item: 16, navBar: 26, fab: 28
    )

    public static let glass = ThemeRadii(
        card: 26, hero: 30, tile: 22, sheet: 30, dialog: 28,
        field: 19, pill: 20, item: 18, navBar: 34, fab: 28
    )

    public static let brutal = ThemeRadii(
        card: 16, hero: 16, tile: 16, sheet: 20, dialog: 16,
        field: 12, pill: 12, item: 12, navBar: 18, fab: 16
    )

    public static let soft = ThemeRadii(
        card: 28, hero: 32, tile: 24, sheet: 30, dialog: 28,
        field: 19, pill: 20, item: 16, navBar: 34, fab: 28
    )
}

public struct ThemePalette {
    // Base surfaces & ink
    public let background: Color
    public let card: Color
    public let itemSurface: Color
    public let text: Color
    public let textSecondary: Color
    public let muted: Color
    public let hairline: Color
    public let divider: Color
    public let field: Color
    public let track: Color

    // Accent
    public let accent: Color
    public let accentTop: Color
    public let onAccent: Color

    // Hero headline card
    public let heroBackground: Color
    public let heroEdge: Color
    public let heroInk: Color
    public let heroMuted: Color
    public let heroLine: Color
    public let heroTint: Color

    // Semantic money colors
    public let positive: Color
    public let negative: Color
    public let gold: Color
    public let positiveBg: Color
    public let negativeBg: Color
    public let goldBg: Color

    // Navigation & FAB
    public let navBackground: Color
    public let navActive: Color
    public let fabTop: Color
    public let fabBottom: Color
    public let fabIcon: Color

    // Overlays & Toasts
    public let scrim: Color
    public let toastBg: Color
    public let toastText: Color

    // Progress pill
    public let pillBgTop: Color
    public let pillBgBottom: Color
    public let pillTrackOnDark: Color
    public let pillFillStart: Color
    public let pillFillEnd: Color
    public let pillPercentOnDark: Color

    // Loan debt strip
    public let stripBgStart: Color
    public let stripBgEnd: Color
    public let stripGlow: Color?
    public let stripInk: Color
    public let stripMuted: Color
    public let stripLine: Color
    public let stripTint: Color

    // Month chip
    public let monthChipBg: Color
    public let monthChipBorder: Color

    // Glass surface tokens (used by glassNight, glassGraphite, glassSnow)
    public let glassTop: Color
    public let glassBottom: Color
    public let glassSoft: Color
    public let glassLine: Color
    public let glassHighlight: Color
    public let glassShadow: Color

    // Stacked expense bar palette (5 slices: --cat1 .. --cat5)
    public let catColors: [Color]

    // Shape, Borders & Shadows
    public let radii: ThemeRadii
    public let cardBorderWidth: CGFloat
    public let cardBorderColor: Color
    public let controlBorderWidth: CGFloat
    public let controlBorderColor: Color
    public let shadowColor: Color
    public let shadowRadius: CGFloat
    public let shadowX: CGFloat
    public let shadowY: CGFloat
    public let navShadowColor: Color
    public let navShadowRadius: CGFloat
    public let navShadowX: CGFloat
    public let navShadowY: CGFloat

    // Neumorphic dual-shadow helpers (used by .soft)
    public let softDarkShadow: Color
    public let softLightShadow: Color
    public let softButtonDarkShadow: Color

    // MARK: - 7 Skin Palettes

    /// 1. Platinum Light (`css/tokens.css` :root)
    public static let light = ThemePalette(
        background: Color(hex: "#ECEDEF"),
        card: Color(hex: "#FFFFFF"),
        itemSurface: Color(hex: "#FFFFFF"),
        text: Color(hex: "#1E2330"),
        textSecondary: Color(hex: "#596273"),
        muted: Color(hex: "#79818F"),
        hairline: Color(hex: "#D3D8DE"),
        divider: Color(hex: "#EEF0F3"),
        field: Color(hex: "#F3F4F6"),
        track: Color(hex: "#F1F2F4"),
        accent: Color(hex: "#2E3440"),
        accentTop: Color(hex: "#3A414F"),
        onAccent: Color(hex: "#FFFFFF"),
        heroBackground: Color(hex: "#1B1F26"),
        heroEdge: .clear,
        heroInk: Color(hex: "#FFFFFF"),
        heroMuted: Color(hex: "#A2ABB6"),
        heroLine: Color.white.opacity(0.28),
        heroTint: Color.white.opacity(0.10),
        positive: Color(hex: "#2F7D64"),
        negative: Color(hex: "#A8443A"),
        gold: Color(hex: "#9A7A22"),
        positiveBg: Color(hex: "#E6F0EB"),
        negativeBg: Color(hex: "#F6E9E7"),
        goldBg: Color(hex: "#F6F0E0"),
        navBackground: Color(hex: "#FFFFFF"),
        navActive: Color(hex: "#2E3440"),
        fabTop: Color(hex: "#3A414F"),
        fabBottom: Color(hex: "#2E3440"),
        fabIcon: Color(hex: "#FFFFFF"),
        scrim: Color(hex: "#14171E", alpha: 0.38),
        toastBg: Color(hex: "#1B1F26"),
        toastText: Color(hex: "#FFFFFF"),
        pillBgTop: Color(hex: "#3A414F"),
        pillBgBottom: Color(hex: "#2E3440"),
        pillTrackOnDark: Color.black.opacity(0.28),
        pillFillStart: Color(hex: "#9AA3AE"),
        pillFillEnd: Color(hex: "#E3E7EC"),
        pillPercentOnDark: Color(hex: "#FFFFFF"),
        stripBgStart: Color(hex: "#3A3F4B"),
        stripBgEnd: Color(hex: "#1B1E25"),
        stripGlow: Color(hex: "#788FD2", alpha: 0.45),
        stripInk: Color(hex: "#FFFFFF"),
        stripMuted: Color.white.opacity(0.65),
        stripLine: Color.white.opacity(0.22),
        stripTint: Color.white.opacity(0.10),
        monthChipBg: Color(hex: "#F3F4F6"),
        monthChipBorder: Color(hex: "#FFFFFF"),
        glassTop: .clear, glassBottom: .clear, glassSoft: .clear,
        glassLine: .clear, glassHighlight: .clear, glassShadow: .clear,
        catColors: BarColors.colors.prefix(5).map { $0 },
        radii: .standard,
        cardBorderWidth: 0,
        cardBorderColor: .clear,
        controlBorderWidth: 1,
        controlBorderColor: Color(hex: "#D3D8DE"),
        shadowColor: Color(hex: "#323848", alpha: 0.08),
        shadowRadius: 13, shadowX: 0, shadowY: 8,
        navShadowColor: Color(hex: "#1E2330", alpha: 0.07),
        navShadowRadius: 12, navShadowX: 0, navShadowY: -6,
        softDarkShadow: .clear, softLightShadow: .clear, softButtonDarkShadow: .clear
    )

    /// 2. Platinum Dark (`css/tokens.css` html[data-theme=dark])
    public static let dark = ThemePalette(
        background: Color(hex: "#121419"),
        card: Color(hex: "#1D2027"),
        itemSurface: Color(hex: "#1D2027"),
        text: Color(hex: "#E6E9EE"),
        textSecondary: Color(hex: "#9AA3AE"),
        muted: Color(hex: "#8C94A1"),
        hairline: Color(hex: "#3A3F49"),
        divider: Color(hex: "#2A2E36"),
        field: Color(hex: "#262A32"),
        track: Color(hex: "#272B33"),
        accent: Color(hex: "#E6E9EE"),
        accentTop: Color(hex: "#E8EBEF"),
        onAccent: Color(hex: "#1B1F26"),
        heroBackground: Color(hex: "#0B0D11"),
        heroEdge: Color(hex: "#262A32"),
        heroInk: Color(hex: "#FFFFFF"),
        heroMuted: Color(hex: "#A2ABB6"),
        heroLine: Color.white.opacity(0.28),
        heroTint: Color.white.opacity(0.10),
        positive: Color(hex: "#4FCBA4"),
        negative: Color(hex: "#F08A7E"),
        gold: Color(hex: "#E3C06A"),
        positiveBg: Color(hex: "#1F3A31"),
        negativeBg: Color(hex: "#3E2522"),
        goldBg: Color(hex: "#3A3220"),
        navBackground: Color(hex: "#1D2027"),
        navActive: Color(hex: "#FFFFFF"),
        fabTop: Color(hex: "#E8EBEF"),
        fabBottom: Color(hex: "#C7CED6"),
        fabIcon: Color(hex: "#1B1F26"),
        scrim: Color.black.opacity(0.60),
        toastBg: Color(hex: "#1B1F26"),
        toastText: Color(hex: "#FFFFFF"),
        pillBgTop: Color(hex: "#2C313B"),
        pillBgBottom: Color(hex: "#252932"),
        pillTrackOnDark: Color.black.opacity(0.28),
        pillFillStart: Color(hex: "#9AA3AE"),
        pillFillEnd: Color(hex: "#E3E7EC"),
        pillPercentOnDark: Color(hex: "#FFFFFF"),
        stripBgStart: Color(hex: "#3A3F4B"),
        stripBgEnd: Color(hex: "#1B1E25"),
        stripGlow: Color(hex: "#788FD2", alpha: 0.45),
        stripInk: Color(hex: "#FFFFFF"),
        stripMuted: Color.white.opacity(0.65),
        stripLine: Color.white.opacity(0.22),
        stripTint: Color.white.opacity(0.10),
        monthChipBg: Color(hex: "#1D2027"),
        monthChipBorder: Color(hex: "#2A2E36"),
        glassTop: .clear, glassBottom: .clear, glassSoft: .clear,
        glassLine: .clear, glassHighlight: .clear, glassShadow: .clear,
        catColors: BarColors.colors.prefix(5).map { $0 },
        radii: .standard,
        cardBorderWidth: 0,
        cardBorderColor: .clear,
        controlBorderWidth: 1,
        controlBorderColor: Color(hex: "#3A3F49"),
        shadowColor: .clear,
        shadowRadius: 0, shadowX: 0, shadowY: 0,
        navShadowColor: Color.black.opacity(0.25),
        navShadowRadius: 12, navShadowX: 0, navShadowY: -4,
        softDarkShadow: .clear, softLightShadow: .clear, softButtonDarkShadow: .clear
    )

    /// 3. Liquid Glass · Night (`css/skins.css` html[data-skin=glass-night])
    public static let glassNight = ThemePalette(
        background: Color(hex: "#0B1220"),
        card: Color(hex: "#141C2E"),
        itemSurface: Color(hex: "#141C2E"),
        text: Color(hex: "#EEF2FA"),
        textSecondary: Color(hex: "#A8B3C7"),
        muted: Color(hex: "#8792A8"),
        hairline: Color.white.opacity(0.16),
        divider: Color.white.opacity(0.08),
        field: Color.white.opacity(0.07),
        track: Color.white.opacity(0.09),
        accent: Color(hex: "#8FB4FF"),
        accentTop: Color(hex: "#A4C2FF"),
        onAccent: Color(hex: "#0B1220"),
        heroBackground: Color.white.opacity(0.09),
        heroEdge: Color.white.opacity(0.16),
        heroInk: Color(hex: "#FFFFFF"),
        heroMuted: Color(hex: "#A8B3C7"),
        heroLine: Color.white.opacity(0.26),
        heroTint: Color.white.opacity(0.09),
        positive: Color(hex: "#7FD8B6"),
        negative: Color(hex: "#FF9A9A"),
        gold: Color(hex: "#F2CF86"),
        positiveBg: Color(hex: "#7FD8B6", alpha: 0.14),
        negativeBg: Color(hex: "#FF9A9A", alpha: 0.14),
        goldBg: Color(hex: "#F2CF86", alpha: 0.14),
        navBackground: Color(hex: "#141C2E"),
        navActive: Color(hex: "#8FB4FF"),
        fabTop: Color(hex: "#F4F7FD"),
        fabBottom: Color(hex: "#C9D6EE"),
        fabIcon: Color(hex: "#0B1220"),
        scrim: Color.black.opacity(0.55),
        toastBg: Color(hex: "#1B1F26"),
        toastText: Color(hex: "#FFFFFF"),
        pillBgTop: Color.white.opacity(0.12),
        pillBgBottom: Color.white.opacity(0.08),
        pillTrackOnDark: Color.black.opacity(0.25),
        pillFillStart: Color(hex: "#5F86D9"),
        pillFillEnd: Color(hex: "#8FB4FF"),
        pillPercentOnDark: Color(hex: "#FFFFFF"),
        stripBgStart: Color.white.opacity(0.12),
        stripBgEnd: Color.white.opacity(0.04),
        stripGlow: nil,
        stripInk: Color(hex: "#FFFFFF"),
        stripMuted: Color.white.opacity(0.68),
        stripLine: Color.white.opacity(0.22),
        stripTint: Color.white.opacity(0.09),
        monthChipBg: Color.white.opacity(0.10),
        monthChipBorder: Color.white.opacity(0.16),
        glassTop: Color.white.opacity(0.12),
        glassBottom: Color.white.opacity(0.04),
        glassSoft: Color.white.opacity(0.06),
        glassLine: Color.white.opacity(0.16),
        glassHighlight: Color.white.opacity(0.22),
        glassShadow: Color.black.opacity(0.35),
        catColors: [
            Color(hex: "#8FB4FF"),
            Color(hex: "#6A8BD6"),
            Color(hex: "#4C68A8"),
            Color(hex: "#3A507F"),
            Color.white.opacity(0.25)
        ],
        radii: .glass,
        cardBorderWidth: 1,
        cardBorderColor: Color.white.opacity(0.16),
        controlBorderWidth: 1,
        controlBorderColor: Color.white.opacity(0.16),
        shadowColor: Color.black.opacity(0.35),
        shadowRadius: 17, shadowX: 0, shadowY: 10,
        navShadowColor: Color.black.opacity(0.35),
        navShadowRadius: 17, navShadowX: 0, navShadowY: 10,
        softDarkShadow: .clear, softLightShadow: .clear, softButtonDarkShadow: .clear
    )

    /// 4. Liquid Glass · Graphite (`css/skins.css` html[data-skin=glass-graphite])
    public static let glassGraphite = ThemePalette(
        background: Color(hex: "#141517"),
        card: Color(hex: "#1E1F22"),
        itemSurface: Color(hex: "#1E1F22"),
        text: Color(hex: "#F2F2F3"),
        textSecondary: Color(hex: "#ADAEB3"),
        muted: Color(hex: "#8E8F95"),
        hairline: Color.white.opacity(0.16),
        divider: Color.white.opacity(0.08),
        field: Color.white.opacity(0.07),
        track: Color.white.opacity(0.09),
        accent: Color(hex: "#FFFFFF"),
        accentTop: Color(hex: "#FFFFFF"),
        onAccent: Color(hex: "#141517"),
        heroBackground: Color.white.opacity(0.09),
        heroEdge: Color.white.opacity(0.16),
        heroInk: Color(hex: "#FFFFFF"),
        heroMuted: Color(hex: "#ADAEB3"),
        heroLine: Color.white.opacity(0.26),
        heroTint: Color.white.opacity(0.09),
        positive: Color(hex: "#8EDCB0"),
        negative: Color(hex: "#FF8F8F"),
        gold: Color(hex: "#E8C77A"),
        positiveBg: Color(hex: "#8EDCB0", alpha: 0.13),
        negativeBg: Color(hex: "#FF8F8F", alpha: 0.13),
        goldBg: Color(hex: "#E8C77A", alpha: 0.13),
        navBackground: Color(hex: "#1E1F22"),
        navActive: Color(hex: "#FFFFFF"),
        fabTop: Color(hex: "#FFFFFF"),
        fabBottom: Color(hex: "#D6D7DA"),
        fabIcon: Color(hex: "#141517"),
        scrim: Color.black.opacity(0.55),
        toastBg: Color(hex: "#1B1F26"),
        toastText: Color(hex: "#FFFFFF"),
        pillBgTop: Color.white.opacity(0.12),
        pillBgBottom: Color.white.opacity(0.08),
        pillTrackOnDark: Color.black.opacity(0.30),
        pillFillStart: Color(hex: "#BDBEC2"),
        pillFillEnd: Color(hex: "#FFFFFF"),
        pillPercentOnDark: Color(hex: "#FFFFFF"),
        stripBgStart: Color.white.opacity(0.12),
        stripBgEnd: Color.white.opacity(0.04),
        stripGlow: nil,
        stripInk: Color(hex: "#FFFFFF"),
        stripMuted: Color.white.opacity(0.68),
        stripLine: Color.white.opacity(0.22),
        stripTint: Color.white.opacity(0.09),
        monthChipBg: Color.white.opacity(0.10),
        monthChipBorder: Color.white.opacity(0.16),
        glassTop: Color.white.opacity(0.12),
        glassBottom: Color.white.opacity(0.04),
        glassSoft: Color.white.opacity(0.06),
        glassLine: Color.white.opacity(0.16),
        glassHighlight: Color.white.opacity(0.22),
        glassShadow: Color.black.opacity(0.35),
        catColors: [
            Color(hex: "#F2F2F3"),
            Color(hex: "#BDBEC2"),
            Color(hex: "#8A8B90"),
            Color(hex: "#5E5F64"),
            Color(hex: "#3E3F43")
        ],
        radii: .glass,
        cardBorderWidth: 1,
        cardBorderColor: Color.white.opacity(0.16),
        controlBorderWidth: 1,
        controlBorderColor: Color.white.opacity(0.16),
        shadowColor: Color.black.opacity(0.35),
        shadowRadius: 17, shadowX: 0, shadowY: 10,
        navShadowColor: Color.black.opacity(0.35),
        navShadowRadius: 17, navShadowX: 0, navShadowY: 10,
        softDarkShadow: .clear, softLightShadow: .clear, softButtonDarkShadow: .clear
    )

    /// 5. Liquid Glass · Snow (`css/skins.css` html[data-skin=glass-snow])
    public static let glassSnow = ThemePalette(
        background: Color(hex: "#EEF2F8"),
        card: Color(hex: "#FFFFFF"),
        itemSurface: Color(hex: "#FFFFFF"),
        text: Color(hex: "#101828"),
        textSecondary: Color(hex: "#4A5468"),
        muted: Color(hex: "#6B7488"),
        hairline: Color(hex: "#141E3C", alpha: 0.13),
        divider: Color(hex: "#141E3C", alpha: 0.07),
        field: Color(hex: "#141E3C", alpha: 0.05),
        track: Color(hex: "#141E3C", alpha: 0.07),
        accent: Color(hex: "#0A84FF"),
        accentTop: Color(hex: "#2B95FF"),
        onAccent: Color(hex: "#FFFFFF"),
        heroBackground: Color.white.opacity(0.72),
        heroEdge: Color.white.opacity(0.95),
        heroInk: Color(hex: "#101828"),
        heroMuted: Color(hex: "#5B6575"),
        heroLine: Color(hex: "#141E3C", alpha: 0.16),
        heroTint: Color(hex: "#141E3C", alpha: 0.06),
        positive: Color(hex: "#1E9A5A"),
        negative: Color(hex: "#E5484D"),
        gold: Color(hex: "#B7790A"),
        positiveBg: Color(hex: "#E3F4EA"),
        negativeBg: Color(hex: "#FDE8E8"),
        goldBg: Color(hex: "#FBF1DC"),
        navBackground: Color.white.opacity(0.72),
        navActive: Color(hex: "#0A84FF"),
        fabTop: Color(hex: "#2B95FF"),
        fabBottom: Color(hex: "#0A74E6"),
        fabIcon: Color(hex: "#FFFFFF"),
        scrim: Color(hex: "#141E3C", alpha: 0.30),
        toastBg: Color(hex: "#101828"),
        toastText: Color(hex: "#FFFFFF"),
        pillBgTop: Color(hex: "#2B95FF"),
        pillBgBottom: Color(hex: "#0A84FF"),
        pillTrackOnDark: Color(hex: "#141E3C", alpha: 0.08),
        pillFillStart: Color(hex: "#0A84FF"),
        pillFillEnd: Color(hex: "#5AA9FF"),
        pillPercentOnDark: Color(hex: "#101828"),
        stripBgStart: Color.white.opacity(0.80),
        stripBgEnd: Color.white.opacity(0.52),
        stripGlow: nil,
        stripInk: Color(hex: "#101828"),
        stripMuted: Color(hex: "#5B6575"),
        stripLine: Color(hex: "#141E3C", alpha: 0.14),
        stripTint: Color(hex: "#141E3C", alpha: 0.06),
        monthChipBg: Color.white.opacity(0.72),
        monthChipBorder: Color.white.opacity(0.95),
        glassTop: Color.white.opacity(0.80),
        glassBottom: Color.white.opacity(0.52),
        glassSoft: Color.white.opacity(0.55),
        glassLine: Color.white.opacity(0.95),
        glassHighlight: Color.white,
        glassShadow: Color(hex: "#1E2846", alpha: 0.10),
        catColors: [
            Color(hex: "#0A84FF"),
            Color(hex: "#5AA9FF"),
            Color(hex: "#9CCBFF"),
            Color(hex: "#C9E2FF"),
            Color(hex: "#D5DCE6")
        ],
        radii: .glass,
        cardBorderWidth: 1,
        cardBorderColor: Color.white.opacity(0.95),
        controlBorderWidth: 1,
        controlBorderColor: Color(hex: "#141E3C", alpha: 0.13),
        shadowColor: Color(hex: "#1E2846", alpha: 0.10),
        shadowRadius: 17, shadowX: 0, shadowY: 10,
        navShadowColor: Color(hex: "#1E2846", alpha: 0.10),
        navShadowRadius: 17, navShadowX: 0, navShadowY: 10,
        softDarkShadow: .clear, softLightShadow: .clear, softButtonDarkShadow: .clear
    )

    /// 6. Neo-Brutal / Bold (`css/skins.css` html[data-skin=brutal])
    public static let brutal = ThemePalette(
        background: Color(hex: "#FAFAF7"),
        card: Color(hex: "#FFFFFF"),
        itemSurface: Color(hex: "#FFFFFF"),
        text: Color(hex: "#111111"),
        textSecondary: Color(hex: "#333333"),
        muted: Color(hex: "#5A5A5A"),
        hairline: Color(hex: "#111111"),
        divider: Color(hex: "#111111", alpha: 0.14),
        field: Color(hex: "#F1F0EA"),
        track: Color(hex: "#ECEBE4"),
        accent: Color(hex: "#111111"),
        accentTop: Color(hex: "#111111"),
        onAccent: Color(hex: "#FFD43B"),
        heroBackground: Color(hex: "#FFD43B"),
        heroEdge: Color(hex: "#111111"),
        heroInk: Color(hex: "#111111"),
        heroMuted: Color(hex: "#111111", alpha: 0.68),
        heroLine: Color(hex: "#111111", alpha: 0.55),
        heroTint: Color(hex: "#111111", alpha: 0.09),
        positive: Color(hex: "#0B8457"),
        negative: Color(hex: "#D6336C"),
        gold: Color(hex: "#7A5F00"),
        positiveBg: Color(hex: "#C9F2DF"),
        negativeBg: Color(hex: "#FFD3E6"),
        goldBg: Color(hex: "#FFEFB0"),
        navBackground: Color(hex: "#FFFFFF"),
        navActive: Color(hex: "#111111"),
        fabTop: Color(hex: "#3D5AFE"),
        fabBottom: Color(hex: "#3D5AFE"),
        fabIcon: Color(hex: "#FFFFFF"),
        scrim: Color(hex: "#111111", alpha: 0.45),
        toastBg: Color(hex: "#111111"),
        toastText: Color(hex: "#FFD43B"),
        pillBgTop: Color(hex: "#111111"),
        pillBgBottom: Color(hex: "#111111"),
        pillTrackOnDark: Color(hex: "#FFFFFF"),
        pillFillStart: Color(hex: "#FFD43B"),
        pillFillEnd: Color(hex: "#FFD43B"),
        pillPercentOnDark: Color(hex: "#FFFFFF"),
        stripBgStart: Color(hex: "#3D5AFE"),
        stripBgEnd: Color(hex: "#3D5AFE"),
        stripGlow: nil,
        stripInk: Color(hex: "#FFFFFF"),
        stripMuted: Color.white.opacity(0.82),
        stripLine: Color(hex: "#111111"),
        stripTint: Color(hex: "#111111"),
        monthChipBg: Color(hex: "#7CE0B5"),
        monthChipBorder: Color(hex: "#111111"),
        glassTop: .clear, glassBottom: .clear, glassSoft: .clear,
        glassLine: .clear, glassHighlight: .clear, glassShadow: .clear,
        catColors: [
            Color(hex: "#FF7AB6"),
            Color(hex: "#7CE0B5"),
            Color(hex: "#FFD43B"),
            Color(hex: "#3D5AFE"),
            Color(hex: "#CFCFC8")
        ],
        radii: .brutal,
        cardBorderWidth: 2.5,
        cardBorderColor: Color(hex: "#111111"),
        controlBorderWidth: 2.0,
        controlBorderColor: Color(hex: "#111111"),
        shadowColor: Color(hex: "#111111"),
        shadowRadius: 0, shadowX: 4, shadowY: 4,
        navShadowColor: Color(hex: "#111111"),
        navShadowRadius: 0, navShadowX: 4, navShadowY: 4,
        softDarkShadow: .clear, softLightShadow: .clear, softButtonDarkShadow: .clear
    )

    /// 7. Soft / Neumorphism (`css/skins.css` html[data-skin=soft])
    public static let soft = ThemePalette(
        background: Color(hex: "#E7EAF0"),
        card: Color(hex: "#E7EAF0"),
        itemSurface: Color(hex: "#ECEFF4"),
        text: Color(hex: "#2F3648"),
        textSecondary: Color(hex: "#5C6478"),
        muted: Color(hex: "#7A8296"),
        hairline: Color(hex: "#CDD2DC"),
        divider: Color(hex: "#2F3648", alpha: 0.07),
        field: Color(hex: "#E7EAF0"),
        track: Color(hex: "#DCE0E8"),
        accent: Color(hex: "#5361D9"),
        accentTop: Color(hex: "#6B78F0"),
        onAccent: Color(hex: "#FFFFFF"),
        heroBackground: Color(hex: "#E7EAF0"),
        heroEdge: .clear,
        heroInk: Color(hex: "#2F3648"),
        heroMuted: Color(hex: "#5C6478"),
        heroLine: Color(hex: "#2F3648", alpha: 0.18),
        heroTint: Color(hex: "#D9DDE6"),
        positive: Color(hex: "#23845F"),
        negative: Color(hex: "#C4513E"),
        gold: Color(hex: "#9A6E12"),
        positiveBg: Color(hex: "#D5ECE3"),
        negativeBg: Color(hex: "#F3DAD4"),
        goldBg: Color(hex: "#F1E6CB"),
        navBackground: Color(hex: "#E7EAF0"),
        navActive: Color(hex: "#5361D9"),
        fabTop: Color(hex: "#6B78F0"),
        fabBottom: Color(hex: "#4653CC"),
        fabIcon: Color(hex: "#FFFFFF"),
        scrim: Color(hex: "#2F3648", alpha: 0.32),
        toastBg: Color(hex: "#2F3648"),
        toastText: Color(hex: "#FFFFFF"),
        pillBgTop: Color(hex: "#6B78F0"),
        pillBgBottom: Color(hex: "#5361D9"),
        pillTrackOnDark: Color(hex: "#141850", alpha: 0.25),
        pillFillStart: Color(hex: "#DDE1FF"),
        pillFillEnd: Color(hex: "#FFFFFF"),
        pillPercentOnDark: Color(hex: "#FFFFFF"),
        stripBgStart: Color(hex: "#7C88F5"),
        stripBgEnd: Color(hex: "#4653CC"),
        stripGlow: nil,
        stripInk: Color(hex: "#FFFFFF"),
        stripMuted: Color.white.opacity(0.78),
        stripLine: Color.white.opacity(0.30),
        stripTint: Color.white.opacity(0.14),
        monthChipBg: Color(hex: "#E7EAF0"),
        monthChipBorder: .clear,
        glassTop: .clear, glassBottom: .clear, glassSoft: .clear,
        glassLine: .clear, glassHighlight: .clear, glassShadow: .clear,
        catColors: [
            Color(hex: "#5361D9"),
            Color(hex: "#7C88F5"),
            Color(hex: "#A5AEF7"),
            Color(hex: "#CDD2FB"),
            Color(hex: "#C9CED8")
        ],
        radii: .soft,
        cardBorderWidth: 0,
        cardBorderColor: .clear,
        controlBorderWidth: 0,
        controlBorderColor: .clear,
        shadowColor: Color(hex: "#C5CAD4"),
        shadowRadius: 10, shadowX: 6, shadowY: 6,
        navShadowColor: Color(hex: "#C5CAD4"),
        navShadowRadius: 10, navShadowX: 6, navShadowY: 6,
        softDarkShadow: Color(hex: "#C5CAD4"),
        softLightShadow: Color(hex: "#FFFFFF"),
        softButtonDarkShadow: Color(hex: "#B9BFCB")
    )
    /// Helper to build dark Crystal iOS 26 Liquid Glass palettes cleanly with identical optical glass geometry.
    private static func makeDarkCrystal(
        bg: String,
        card: String,
        accent: String,
        accentTop: String,
        onAccent: String,
        catColors: [Color]
    ) -> ThemePalette {
        ThemePalette(
            background: Color(hex: bg),
            card: Color(hex: card),
            itemSurface: Color(hex: card),
            text: Color(hex: "#F1F5F9"),
            textSecondary: Color(hex: "#B5C2D4"),
            muted: Color(hex: "#8A99AE"),
            hairline: Color.white.opacity(0.18),
            divider: Color.white.opacity(0.09),
            field: Color.white.opacity(0.08),
            track: Color.white.opacity(0.10),
            accent: Color(hex: accent),
            accentTop: Color(hex: accentTop),
            onAccent: Color(hex: onAccent),
            heroBackground: Color.white.opacity(0.10),
            heroEdge: Color.white.opacity(0.20),
            heroInk: Color(hex: "#FFFFFF"),
            heroMuted: Color(hex: "#B5C2D4"),
            heroLine: Color.white.opacity(0.24),
            heroTint: Color.white.opacity(0.09),
            positive: Color(hex: "#6CE0B3"),
            negative: Color(hex: "#FB7185"),
            gold: Color(hex: "#F2C96B"),
            positiveBg: Color(hex: "#6CE0B3", alpha: 0.14),
            negativeBg: Color(hex: "#FB7185", alpha: 0.14),
            goldBg: Color(hex: "#F2C96B", alpha: 0.14),
            navBackground: Color(hex: card),
            navActive: Color(hex: accent),
            fabTop: Color(hex: accentTop),
            fabBottom: Color(hex: accent),
            fabIcon: Color(hex: onAccent),
            scrim: Color.black.opacity(0.56),
            toastBg: Color(hex: "#0F172A"),
            toastText: Color(hex: "#FFFFFF"),
            pillBgTop: Color.white.opacity(0.14),
            pillBgBottom: Color.white.opacity(0.07),
            pillTrackOnDark: Color.black.opacity(0.30),
            pillFillStart: Color(hex: accent),
            pillFillEnd: Color(hex: accentTop),
            pillPercentOnDark: Color(hex: "#FFFFFF"),
            stripBgStart: Color.white.opacity(0.13),
            stripBgEnd: Color.white.opacity(0.05),
            stripGlow: nil,
            stripInk: Color(hex: "#FFFFFF"),
            stripMuted: Color.white.opacity(0.72),
            stripLine: Color.white.opacity(0.22),
            stripTint: Color.white.opacity(0.10),
            monthChipBg: Color.white.opacity(0.11),
            monthChipBorder: Color.white.opacity(0.20),
            glassTop: Color.white.opacity(0.15),
            glassBottom: Color.white.opacity(0.05),
            glassSoft: Color.white.opacity(0.07),
            glassLine: Color.white.opacity(0.20),
            glassHighlight: Color.white.opacity(0.32),
            glassShadow: Color.black.opacity(0.38),
            catColors: catColors,
            radii: .glass,
            cardBorderWidth: 1,
            cardBorderColor: Color.white.opacity(0.20),
            controlBorderWidth: 1,
            controlBorderColor: Color.white.opacity(0.20),
            shadowColor: Color.black.opacity(0.38),
            shadowRadius: 18, shadowX: 0, shadowY: 10,
            navShadowColor: Color.black.opacity(0.38),
            navShadowRadius: 18, navShadowX: 0, navShadowY: 10,
            softDarkShadow: .clear, softLightShadow: .clear, softButtonDarkShadow: .clear
        )
    }

    /// Helper to build light Crystal iOS 26 Liquid Glass palettes cleanly.
    private static func makeLightCrystal(
        bg: String,
        accent: String,
        accentTop: String,
        catColors: [Color]
    ) -> ThemePalette {
        ThemePalette(
            background: Color(hex: bg),
            card: Color(hex: "#FFFFFF"),
            itemSurface: Color(hex: "#FFFFFF"),
            text: Color(hex: "#0F172A"),
            textSecondary: Color(hex: "#475569"),
            muted: Color(hex: "#64748B"),
            hairline: Color(hex: "#0F172A", alpha: 0.14),
            divider: Color(hex: "#0F172A", alpha: 0.07),
            field: Color(hex: "#0F172A", alpha: 0.055),
            track: Color(hex: "#0F172A", alpha: 0.08),
            accent: Color(hex: accent),
            accentTop: Color(hex: accentTop),
            onAccent: Color(hex: "#FFFFFF"),
            heroBackground: Color.white.opacity(0.68),
            heroEdge: Color.white.opacity(0.92),
            heroInk: Color(hex: "#0F172A"),
            heroMuted: Color(hex: "#475569"),
            heroLine: Color(hex: "#0F172A", alpha: 0.15),
            heroTint: Color(hex: "#0F172A", alpha: 0.06),
            positive: Color(hex: "#059669"),
            negative: Color(hex: "#E11D48"),
            gold: Color(hex: "#B45309"),
            positiveBg: Color(hex: "#D1FAE5"),
            negativeBg: Color(hex: "#FFE4E6"),
            goldBg: Color(hex: "#FEF3C7"),
            navBackground: Color.white.opacity(0.72),
            navActive: Color(hex: accent),
            fabTop: Color(hex: accentTop),
            fabBottom: Color(hex: accent),
            fabIcon: Color(hex: "#FFFFFF"),
            scrim: Color(hex: "#0F172A", alpha: 0.30),
            toastBg: Color(hex: "#0F172A"),
            toastText: Color(hex: "#FFFFFF"),
            pillBgTop: Color(hex: accentTop),
            pillBgBottom: Color(hex: accent),
            pillTrackOnDark: Color(hex: "#0F172A", alpha: 0.09),
            pillFillStart: Color(hex: accent),
            pillFillEnd: Color(hex: accentTop),
            pillPercentOnDark: Color(hex: "#0F172A"),
            stripBgStart: Color.white.opacity(0.78),
            stripBgEnd: Color.white.opacity(0.50),
            stripGlow: nil,
            stripInk: Color(hex: "#0F172A"),
            stripMuted: Color(hex: "#475569"),
            stripLine: Color(hex: "#0F172A", alpha: 0.14),
            stripTint: Color(hex: "#0F172A", alpha: 0.06),
            monthChipBg: Color.white.opacity(0.70),
            monthChipBorder: Color.white.opacity(0.92),
            glassTop: Color.white.opacity(0.76),
            glassBottom: Color.white.opacity(0.46),
            glassSoft: Color.white.opacity(0.54),
            glassLine: Color.white.opacity(0.88),
            glassHighlight: Color.white.opacity(0.98),
            glassShadow: Color(hex: "#0F172A", alpha: 0.10),
            catColors: catColors,
            radii: .glass,
            cardBorderWidth: 1,
            cardBorderColor: Color.white.opacity(0.88),
            controlBorderWidth: 1,
            controlBorderColor: Color(hex: "#0F172A", alpha: 0.13),
            shadowColor: Color(hex: "#0F172A", alpha: 0.10),
            shadowRadius: 16, shadowX: 0, shadowY: 8,
            navShadowColor: Color(hex: "#0F172A", alpha: 0.10),
            navShadowRadius: 16, navShadowX: 0, navShadowY: 8,
            softDarkShadow: .clear, softLightShadow: .clear, softButtonDarkShadow: .clear
        )
    }

    public static let crystalGraphiteSteel = makeDarkCrystal(
        bg: "#12161D", card: "#1B212B", accent: "#5E7595", accentTop: "#7B95B8", onAccent: "#FFFFFF",
        catColors: [Color(hex: "#F08A7E"), Color(hex: "#E3C06A"), Color(hex: "#7FA7E0"), Color(hex: "#4FCBA4"), Color(hex: "#9AA3AE")]
    )
    public static let crystalNordicSlate = makeDarkCrystal(
        bg: "#141C26", card: "#1E2836", accent: "#637B9B", accentTop: "#839EC2", onAccent: "#FFFFFF",
        catColors: [Color(hex: "#7FA7E0"), Color(hex: "#4FCBA4"), Color(hex: "#E3C06A"), Color(hex: "#F08A7E"), Color(hex: "#9AA3AE")]
    )
    public static let crystalMonochromePlatinum = makeDarkCrystal(
        bg: "#181818", card: "#242423", accent: "#8C939C", accentTop: "#B4BBC4", onAccent: "#141413",
        catColors: [Color(hex: "#E5E7EB"), Color(hex: "#B5BBC4"), Color(hex: "#8A9099"), Color(hex: "#60656E"), Color(hex: "#44484F")]
    )
    public static let crystalIOS26Pure = makeLightCrystal(
        bg: "#DCEEFF", accent: "#0284C7", accentTop: "#38BDF8",
        catColors: [Color(hex: "#0284C7"), Color(hex: "#0EA5E9"), Color(hex: "#38BDF8"), Color(hex: "#7DD3FC"), Color(hex: "#94A3B8")]
    )
    public static let crystalDiamondDaylight = makeLightCrystal(
        bg: "#E8EFFB", accent: "#1D4ED8", accentTop: "#3B82F6",
        catColors: [Color(hex: "#1D4ED8"), Color(hex: "#3B82F6"), Color(hex: "#60A5FA"), Color(hex: "#93C5FD"), Color(hex: "#94A3B8")]
    )
    public static let crystalEmeraldLagoon = makeLightCrystal(
        bg: "#DFF8F2", accent: "#059669", accentTop: "#10B981",
        catColors: [Color(hex: "#059669"), Color(hex: "#10B981"), Color(hex: "#34D399"), Color(hex: "#6EE7B7"), Color(hex: "#94A3B8")]
    )
    public static let crystalAuroraPrism = makeLightCrystal(
        bg: "#EFEBFD", accent: "#6366F1", accentTop: "#818CF8",
        catColors: [Color(hex: "#6366F1"), Color(hex: "#EC4899"), Color(hex: "#0EA5E9"), Color(hex: "#10B981"), Color(hex: "#94A3B8")]
    )
    public static let crystalSapphireDepth = makeDarkCrystal(
        bg: "#061229", card: "#0D1E3F", accent: "#38BDF8", accentTop: "#7DD3FC", onAccent: "#061229",
        catColors: [Color(hex: "#38BDF8"), Color(hex: "#818CF8"), Color(hex: "#34D399"), Color(hex: "#F472B6"), Color(hex: "#94A3B8")]
    )
    public static let crystalArcticIce = makeLightCrystal(
        bg: "#E3F3FF", accent: "#0284C7", accentTop: "#0EA5E9",
        catColors: [Color(hex: "#0284C7"), Color(hex: "#06B6D4"), Color(hex: "#38BDF8"), Color(hex: "#67E8F9"), Color(hex: "#94A3B8")]
    )
}

// MARK: - AppSkin Extensions

public extension AppSkin {
    static var crystalSkins: [AppSkin] {
        [
            .crystalGraphiteSteel, .crystalNordicSlate, .crystalMonochromePlatinum,
            .crystalIOS26Pure, .crystalDiamondDaylight, .crystalEmeraldLagoon,
            .crystalAuroraPrism, .crystalSapphireDepth, .crystalArcticIce
        ]
    }

    static var classicSkins: [AppSkin] {
        [.light, .dark, .glassNight, .glassGraphite, .glassSnow, .brutal, .soft]
    }

    var isCrystal: Bool {
        rawValue.hasPrefix("crystal-")
    }

    var skinCode: String {
        switch self {
        case .crystalGraphiteSteel: return "#45·1"
        case .crystalNordicSlate: return "#45·2"
        case .crystalMonochromePlatinum: return "#45·3"
        case .crystalIOS26Pure: return "#53"
        case .crystalDiamondDaylight: return "#54"
        case .crystalEmeraldLagoon: return "#55"
        case .crystalAuroraPrism: return "#58"
        case .crystalSapphireDepth: return "#56"
        case .crystalArcticIce: return "#59"
        default: return ""
        }
    }

    var palette: ThemePalette {
        switch self {
        case .crystalGraphiteSteel:      return .crystalGraphiteSteel
        case .crystalNordicSlate:        return .crystalNordicSlate
        case .crystalMonochromePlatinum: return .crystalMonochromePlatinum
        case .crystalIOS26Pure:          return .crystalIOS26Pure
        case .crystalDiamondDaylight:    return .crystalDiamondDaylight
        case .crystalEmeraldLagoon:      return .crystalEmeraldLagoon
        case .crystalAuroraPrism:        return .crystalAuroraPrism
        case .crystalSapphireDepth:      return .crystalSapphireDepth
        case .crystalArcticIce:          return .crystalArcticIce
        case .light:                     return .light
        case .dark:                      return .dark
        case .glassNight:                return .glassNight
        case .glassGraphite:             return .glassGraphite
        case .glassSnow:                 return .glassSnow
        case .brutal:                    return .brutal
        case .soft:                      return .soft
        }
    }

    var isDark: Bool {
        switch self {
        case .dark, .glassNight, .glassGraphite,
             .crystalGraphiteSteel, .crystalNordicSlate, .crystalMonochromePlatinum, .crystalSapphireDepth:
            return true
        default:
            return false
        }
    }

    var preferredColorScheme: ColorScheme {
        isDark ? .dark : .light
    }

    /// Newer & crystal skins use the tiled Home Balance hero + horizontal stacked expense bar.
    var isFreshLayout: Bool {
        self != .light && self != .dark
    }

    /// Newer & crystal skins float the bottom nav bar as a rounded pill inset from screen edges.
    var isFloatingNav: Bool {
        self != .light && self != .dark
    }

    var isGlass: Bool {
        switch self {
        case .glassNight, .glassGraphite, .glassSnow: return true
        default: return isCrystal
        }
    }

    var isBrutal: Bool { self == .brutal }
    var isSoft: Bool { self == .soft }

    var hasMonthStepper: Bool { self == .crystalEmeraldLagoon }
    var hasPayPill: Bool { self == .crystalEmeraldLagoon }

    /// Localization key in `Strings.swift` (`theme_light`, `theme_crystal_graphite_steel`, etc.).
    var titleKey: String {
        "theme_\(rawValue.replacingOccurrences(of: "-", with: "_"))"
    }

    /// Mini phone preview swatches for Settings > Appearance (`js/theme.js` `pv`).
    var previewSwatches: SkinPreviewSwatches {
        switch self {
        case .crystalGraphiteSteel:
            return SkinPreviewSwatches(pageStart: Color(hex: "#2C3139"), pageEnd: Color(hex: "#12161D"), hero: Color.white.opacity(0.17), card: Color.white.opacity(0.11), accent: Color(hex: "#5E7595"))
        case .crystalNordicSlate:
            return SkinPreviewSwatches(pageStart: Color(hex: "#313B48"), pageEnd: Color(hex: "#141C26"), hero: Color.white.opacity(0.18), card: Color.white.opacity(0.12), accent: Color(hex: "#637B9B"))
        case .crystalMonochromePlatinum:
            return SkinPreviewSwatches(pageStart: Color(hex: "#3D3D3C"), pageEnd: Color(hex: "#141413"), hero: Color.white.opacity(0.18), card: Color.white.opacity(0.12), accent: Color(hex: "#727881"))
        case .crystalIOS26Pure:
            return SkinPreviewSwatches(pageStart: Color(hex: "#BFE2FF"), pageEnd: Color(hex: "#D4E7FF"), hero: Color.white.opacity(0.54), card: Color.white.opacity(0.40), accent: Color(hex: "#0284C7"))
        case .crystalDiamondDaylight:
            return SkinPreviewSwatches(pageStart: Color(hex: "#C9DBFF"), pageEnd: Color(hex: "#DCE6FF"), hero: Color.white.opacity(0.62), card: Color.white.opacity(0.46), accent: Color(hex: "#1D4ED8"))
        case .crystalEmeraldLagoon:
            return SkinPreviewSwatches(pageStart: Color(hex: "#A7F3D0"), pageEnd: Color(hex: "#BAE6FD"), hero: Color.white.opacity(0.54), card: Color.white.opacity(0.38), accent: Color(hex: "#059669"))
        case .crystalAuroraPrism:
            return SkinPreviewSwatches(pageStart: Color(hex: "#BAE6FD"), pageEnd: Color(hex: "#FBCFE8"), hero: Color.white.opacity(0.52), card: Color.white.opacity(0.36), accent: Color(hex: "#6366F1"))
        case .crystalSapphireDepth:
            return SkinPreviewSwatches(pageStart: Color(hex: "#0EA5E9"), pageEnd: Color(hex: "#1E1B4B"), hero: Color.white.opacity(0.18), card: Color.white.opacity(0.10), accent: Color(hex: "#38BDF8"))
        case .crystalArcticIce:
            return SkinPreviewSwatches(pageStart: Color(hex: "#7DD3FC"), pageEnd: Color(hex: "#BFDBFE"), hero: Color.white.opacity(0.46), card: Color.white.opacity(0.32), accent: Color(hex: "#0284C7"))
        case .light:
            return SkinPreviewSwatches(
                pageStart: Color(hex: "#ECEDEF"),
                hero: Color(hex: "#1B1F26"),
                card: Color(hex: "#FFFFFF"),
                accent: Color(hex: "#2E3440")
            )
        case .dark:
            return SkinPreviewSwatches(
                pageStart: Color(hex: "#121419"),
                hero: Color(hex: "#0B0D11"),
                card: Color(hex: "#1D2027"),
                accent: Color(hex: "#E6E9EE")
            )
        case .glassNight:
            return SkinPreviewSwatches(
                pageStart: Color(hex: "#2B4A8C"),
                pageEnd: Color(hex: "#0B1220"),
                hero: Color.white.opacity(0.16),
                card: Color.white.opacity(0.10),
                accent: Color(hex: "#8FB4FF")
            )
        case .glassGraphite:
            return SkinPreviewSwatches(
                pageStart: Color(hex: "#3A3B3F"),
                pageEnd: Color(hex: "#141517"),
                hero: Color.white.opacity(0.16),
                card: Color.white.opacity(0.10),
                accent: Color(hex: "#FFFFFF")
            )
        case .glassSnow:
            return SkinPreviewSwatches(
                pageStart: Color(hex: "#BFD6FF"),
                pageEnd: Color(hex: "#EEF2F8"),
                hero: Color.white.opacity(0.85),
                card: Color.white.opacity(0.70),
                accent: Color(hex: "#0A84FF")
            )
        case .brutal:
            return SkinPreviewSwatches(
                pageStart: Color(hex: "#FAFAF7"),
                hero: Color(hex: "#FFD43B"),
                card: Color(hex: "#FFFFFF"),
                accent: Color(hex: "#3D5AFE"),
                hasHardBorder: true
            )
        case .soft:
            return SkinPreviewSwatches(
                pageStart: Color(hex: "#E7EAF0"),
                hero: Color(hex: "#E7EAF0"),
                card: Color(hex: "#E7EAF0"),
                accent: Color(hex: "#5361D9"),
                isNeumorphic: true
            )
        }
    }
}

// MARK: - Ambient Skin Wallpaper View

/// Renders the exact page canvas behind every screen: solid base fill for classic/brutal/soft,
/// or dual ambient radial-glow wallpapers for Liquid Glass & Crystal iOS 26 skins.
public struct SkinWallpaperView: View {
    public let skin: AppSkin

    public init(skin: AppSkin) {
        self.skin = skin
    }

    public var body: some View {
        let p = skin.palette
        ZStack {
            p.background
            if skin.isGlass {
                GeometryReader { geo in
                    let w = geo.size.width
                    let h = geo.size.height
                    let topGlow = RadialGradient(
                        colors: [topGlowColor, .clear],
                        center: UnitPoint(x: 0.85, y: -0.05),
                        startRadius: 10,
                        endRadius: max(w, h) * 0.65
                    )
                    let bottomGlow = RadialGradient(
                        colors: [bottomGlowColor, .clear],
                        center: UnitPoint(x: 0.0, y: 1.05),
                        startRadius: 10,
                        endRadius: max(w, h) * 0.60
                    )
                    ZStack {
                        topGlow
                        bottomGlow
                    }
                }
            }
        }
        .ignoresSafeArea()
    }

    private var topGlowColor: Color {
        switch skin {
        case .crystalGraphiteSteel:      return Color(hex: "#5E7595", alpha: 0.34)
        case .crystalNordicSlate:        return Color(hex: "#637B9B", alpha: 0.36)
        case .crystalMonochromePlatinum: return Color.white.opacity(0.14)
        case .crystalIOS26Pure:          return Color(hex: "#7DD3FC", alpha: 0.55)
        case .crystalDiamondDaylight:    return Color(hex: "#93C5FD", alpha: 0.50)
        case .crystalEmeraldLagoon:      return Color(hex: "#6EE7B7", alpha: 0.52)
        case .crystalAuroraPrism:        return Color(hex: "#C4B5FD", alpha: 0.52)
        case .crystalSapphireDepth:      return Color(hex: "#0EA5E9", alpha: 0.42)
        case .crystalArcticIce:          return Color(hex: "#38BDF8", alpha: 0.48)
        case .glassNight:                return Color(hex: "#4673D2", alpha: 0.45)
        case .glassGraphite:             return Color.white.opacity(0.13)
        case .glassSnow:                 return Color(hex: "#96BEFF", alpha: 0.55)
        default:                         return .clear
        }
    }

    private var bottomGlowColor: Color {
        switch skin {
        case .crystalGraphiteSteel:      return Color(hex: "#334155", alpha: 0.30)
        case .crystalNordicSlate:        return Color(hex: "#3B5270", alpha: 0.30)
        case .crystalMonochromePlatinum: return Color.white.opacity(0.06)
        case .crystalIOS26Pure:          return Color(hex: "#BAE6FD", alpha: 0.55)
        case .crystalDiamondDaylight:    return Color(hex: "#C7D2FE", alpha: 0.50)
        case .crystalEmeraldLagoon:      return Color(hex: "#99F6E4", alpha: 0.50)
        case .crystalAuroraPrism:        return Color(hex: "#FBCFE8", alpha: 0.55)
        case .crystalSapphireDepth:      return Color(hex: "#312E81", alpha: 0.45)
        case .crystalArcticIce:          return Color(hex: "#BAE6FD", alpha: 0.50)
        case .glassNight:                return Color(hex: "#28468C", alpha: 0.28)
        case .glassGraphite:             return Color.white.opacity(0.05)
        case .glassSnow:                 return Color(hex: "#C3D4F0", alpha: 0.65)
        default:                         return .clear
        }
    }
}
