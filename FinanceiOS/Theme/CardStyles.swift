import SwiftUI
import UIKit

// MARK: - Haptics Utility

@MainActor
public enum Haptics {
    public static func light() {
        let gen = UIImpactFeedbackGenerator(style: .light)
        gen.prepare()
        gen.impactOccurred()
    }

    public static func medium() {
        let gen = UIImpactFeedbackGenerator(style: .medium)
        gen.prepare()
        gen.impactOccurred()
    }

    public static func selection() {
        let gen = UISelectionFeedbackGenerator()
        gen.prepare()
        gen.selectionChanged()
    }

    public static func success() {
        let gen = UINotificationFeedbackGenerator()
        gen.prepare()
        gen.notificationOccurred(.success)
    }

    public static func error() {
        let gen = UINotificationFeedbackGenerator()
        gen.prepare()
        gen.notificationOccurred(.error)
    }

    public static func warning() {
        let gen = UINotificationFeedbackGenerator()
        gen.prepare()
        gen.notificationOccurred(.warning)
    }
}

// MARK: - Reusable Glass & Neumorphic Surface Primitives

/// Renders a Liquid Glass frosted card background matching `css/skins.css`:
/// `.ultraThinMaterial` + 160° translucent specular gradient + 1pt glass hairline + top inner sheen.
public struct GlassSurfaceBackground: View {
    public let skin: AppSkin
    public let cornerRadius: CGFloat

    public init(skin: AppSkin, cornerRadius: CGFloat) {
        self.skin = skin
        self.cornerRadius = cornerRadius
    }

    public var body: some View {
        let p = skin.palette
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        ZStack {
            shape
                .fill(skin.isDark ? Material.ultraThinMaterial : Material.regularMaterial)
                .opacity(skin.isDark ? 0.55 : 0.65)
            shape
                .fill(
                    LinearGradient(
                        colors: [p.glassTop, p.glassBottom],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        }
        .overlay(
            // Subtle 1pt top specular highlight (`inset 0 1px 0 var(--glass-hi)`)
            shape
                .strokeBorder(
                    LinearGradient(
                        colors: [p.glassHighlight, p.glassLine, p.glassLine.opacity(0.6)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: p.glassShadow, radius: 17, x: 0, y: 10)
    }
}

/// Renders a Neumorphic inset-pressed surface (`--press`) for the `.soft` skin using iOS 16 inner shadows.
public struct SoftPressedBackground: View {
    public let palette: ThemePalette
    public let cornerRadius: CGFloat
    public let fillColor: Color?

    public init(palette: ThemePalette, cornerRadius: CGFloat, fillColor: Color? = nil) {
        self.palette = palette
        self.cornerRadius = cornerRadius
        self.fillColor = fillColor
    }

    public var body: some View {
        let base = fillColor ?? palette.field
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(
                base
                    .shadow(.inner(color: palette.softDarkShadow, radius: 4.5, x: 3.5, y: 3.5))
                    .shadow(.inner(color: palette.softLightShadow, radius: 4.5, x: -3.5, y: -3.5))
            )
    }
}

// MARK: - Card, Hero, Tile, Loan Strip & Field Modifiers

public struct FinanceCardModifier: ViewModifier {
    public let skin: AppSkin
    public let padding: CGFloat
    public let customRadius: CGFloat?

    public init(skin: AppSkin, padding: CGFloat = 16, customRadius: CGFloat? = nil) {
        self.skin = skin
        self.padding = padding
        self.customRadius = customRadius
    }

    public func body(content: Content) -> some View {
        let p = skin.palette
        let r = customRadius ?? p.radii.card
        let shape = RoundedRectangle(cornerRadius: r, style: .continuous)

        content
            .padding(padding)
            .background {
                if skin.isGlass {
                    GlassSurfaceBackground(skin: skin, cornerRadius: r)
                } else if skin.isSoft {
                    shape
                        .fill(p.card)
                        .shadow(color: p.softDarkShadow, radius: 8, x: 6, y: 6)
                        .shadow(color: p.softLightShadow, radius: 8, x: -6, y: -6)
                } else {
                    shape
                        .fill(p.card)
                        .overlay(
                            shape.strokeBorder(p.cardBorderColor, lineWidth: p.cardBorderWidth)
                        )
                        .shadow(color: p.shadowColor, radius: p.shadowRadius, x: p.shadowX, y: p.shadowY)
                }
            }
    }
}

public struct FinanceHeroCardModifier: ViewModifier {
    public let skin: AppSkin
    public let padding: CGFloat

    public init(skin: AppSkin, padding: CGFloat = 18) {
        self.skin = skin
        self.padding = padding
    }

    public func body(content: Content) -> some View {
        let p = skin.palette
        let r = p.radii.hero
        let shape = RoundedRectangle(cornerRadius: r, style: .continuous)

        content
            .padding(padding)
            .foregroundColor(p.heroInk)
            .background {
                if skin.isGlass {
                    GlassSurfaceBackground(skin: skin, cornerRadius: r)
                } else if skin.isSoft {
                    shape
                        .fill(p.heroBackground)
                        .shadow(color: p.softDarkShadow, radius: 8, x: 6, y: 6)
                        .shadow(color: p.softLightShadow, radius: 8, x: -6, y: -6)
                } else if skin.isBrutal {
                    shape
                        .fill(p.heroBackground)
                        .overlay(shape.strokeBorder(p.heroEdge, lineWidth: 2.5))
                        .shadow(color: p.shadowColor, radius: 0, x: 4, y: 4)
                } else {
                    shape
                        .fill(p.heroBackground)
                        .overlay(shape.strokeBorder(p.heroEdge, lineWidth: p.heroEdge == .clear ? 0 : 1))
                }
            }
    }
}

public struct FinanceLoanStripModifier: ViewModifier {
    public let skin: AppSkin
    public let isRTL: Bool

    public init(skin: AppSkin, isRTL: Bool = true) {
        self.skin = skin
        self.isRTL = isRTL
    }

    public func body(content: Content) -> some View {
        let p = skin.palette
        let r: CGFloat = skin.isBrutal ? 16 : 24
        let shape = RoundedRectangle(cornerRadius: r, style: .continuous)

        content
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
            .foregroundColor(p.stripInk)
            .background {
                if skin.isGlass {
                    GlassSurfaceBackground(skin: skin, cornerRadius: r)
                } else if skin.isSoft {
                    shape
                        .fill(
                            LinearGradient(
                                colors: [p.stripBgStart, p.stripBgEnd],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .shadow(color: p.softDarkShadow, radius: 8, x: 6, y: 6)
                        .shadow(color: p.softLightShadow, radius: 8, x: -6, y: -6)
                } else if skin.isBrutal {
                    shape
                        .fill(p.stripBgStart)
                        .overlay(shape.strokeBorder(Color(hex: "#111111"), lineWidth: 2.5))
                        .shadow(color: Color(hex: "#111111"), radius: 0, x: 4, y: 4)
                } else {
                    ZStack {
                        shape.fill(
                            LinearGradient(
                                colors: [p.stripBgStart, p.stripBgEnd],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        if let glow = p.stripGlow {
                            shape.fill(
                                RadialGradient(
                                    colors: [glow, .clear],
                                    center: UnitPoint(x: isRTL ? 0.88 : 0.12, y: 0.0),
                                    startRadius: 2,
                                    endRadius: 180
                                )
                            )
                        }
                    }
                }
            }
    }
}

public struct FinanceTileModifier: ViewModifier {
    public let skin: AppSkin
    public let padding: CGFloat

    public init(skin: AppSkin, padding: CGFloat = 14) {
        self.skin = skin
        self.padding = padding
    }

    public func body(content: Content) -> some View {
        content.modifier(FinanceCardModifier(skin: skin, padding: padding, customRadius: skin.palette.radii.tile))
    }
}

/// Recessed sub-tile surface used inside the Fresh Home balance hero (`.bal-tile`).
public struct FinanceHeroSubTileModifier: ViewModifier {
    public let skin: AppSkin

    public init(skin: AppSkin) {
        self.skin = skin
    }

    public func body(content: Content) -> some View {
        let p = skin.palette
        let r: CGFloat = 16
        let shape = RoundedRectangle(cornerRadius: r, style: .continuous)

        content
            .padding(.vertical, 10)
            .padding(.horizontal, 12)
            .background {
                if skin.isBrutal {
                    shape
                        .fill(Color.white)
                        .overlay(shape.strokeBorder(Color(hex: "#111111"), lineWidth: 2))
                } else if skin.isSoft {
                    SoftPressedBackground(palette: p, cornerRadius: r, fillColor: p.background)
                } else {
                    shape.fill(p.heroTint)
                }
            }
    }
}

public struct FinanceFieldModifier: ViewModifier {
    public let skin: AppSkin

    public init(skin: AppSkin) {
        self.skin = skin
    }

    public func body(content: Content) -> some View {
        let p = skin.palette
        let r = p.radii.field
        let shape = RoundedRectangle(cornerRadius: r, style: .continuous)

        content
            .padding(.horizontal, 14)
            .frame(minHeight: 48)
            .background {
                if skin.isSoft {
                    SoftPressedBackground(palette: p, cornerRadius: r)
                } else {
                    shape
                        .fill(p.field)
                        .overlay(
                            shape.strokeBorder(
                                skin.isBrutal ? p.controlBorderColor : .clear,
                                lineWidth: skin.isBrutal ? 2 : 0
                            )
                        )
                }
            }
    }
}

public struct FinanceChipModifier: ViewModifier {
    public let skin: AppSkin
    public let selected: Bool
    public let tint: Color?

    public init(skin: AppSkin, selected: Bool, tint: Color? = nil) {
        self.skin = skin
        self.selected = selected
        self.tint = tint
    }

    public func body(content: Content) -> some View {
        let p = skin.palette
        let r: CGFloat = skin.isBrutal ? p.radii.pill : 18
        let shape = RoundedRectangle(cornerRadius: r, style: .continuous)
        let activeFill = tint ?? p.accent

        content
            .font(.vazir(12.5, weight: selected ? .semibold : .regular))
            .foregroundColor(selected ? p.onAccent : p.text)
            .padding(.vertical, 7)
            .padding(.horizontal, 12)
            .background {
                if skin.isSoft {
                    if selected {
                        SoftPressedBackground(palette: p, cornerRadius: r, fillColor: activeFill)
                    } else {
                        shape
                            .fill(p.card)
                            .shadow(color: p.softDarkShadow, radius: 4.5, x: 3, y: 3)
                            .shadow(color: p.softLightShadow, radius: 4.5, x: -3, y: -3)
                    }
                } else if selected {
                    shape
                        .fill(activeFill)
                        .overlay(
                            shape.strokeBorder(
                                skin.isBrutal ? Color(hex: "#111111") : activeFill,
                                lineWidth: skin.isBrutal ? 2 : 1
                            )
                        )
                } else {
                    shape
                        .fill(skin.isGlass ? p.glassSoft : p.card)
                        .overlay(
                            shape.strokeBorder(
                                skin.isBrutal ? Color(hex: "#111111") : p.hairline,
                                lineWidth: skin.isBrutal ? 2 : 1
                            )
                        )
                }
            }
    }
}

/// Month badge chip on Home header (`.month-chip`).
public struct FinanceMonthChipModifier: ViewModifier {
    public let skin: AppSkin

    public init(skin: AppSkin) {
        self.skin = skin
    }

    public func body(content: Content) -> some View {
        let p = skin.palette
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)

        content
            .font(.vazir(12, weight: .semibold))
            .foregroundColor(p.text)
            .padding(.vertical, 6)
            .padding(.horizontal, 12)
            .background {
                if skin.isGlass {
                    GlassSurfaceBackground(skin: skin, cornerRadius: 16)
                } else if skin.isSoft {
                    SoftPressedBackground(palette: p, cornerRadius: 16)
                } else if skin.isBrutal {
                    shape
                        .fill(p.monthChipBg)
                        .overlay(shape.strokeBorder(Color(hex: "#111111"), lineWidth: 2))
                        .shadow(color: Color(hex: "#111111"), radius: 0, x: 2, y: 2)
                } else {
                    shape
                        .fill(p.monthChipBg)
                        .overlay(shape.strokeBorder(p.monthChipBorder, lineWidth: 1))
                }
            }
    }
}

// MARK: - Button Styles

public struct FinancePrimaryButtonStyle: ButtonStyle {
    public let skin: AppSkin
    public let height: CGFloat

    public init(skin: AppSkin, height: CGFloat = 50) {
        self.skin = skin
        self.height = height
    }

    public func makeBody(configuration: Configuration) -> some View {
        BodyView(configuration: configuration, skin: skin, height: height)
    }

    private struct BodyView: View {
        let configuration: Configuration
        let skin: AppSkin
        let height: CGFloat
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            let p = skin.palette
            let r: CGFloat = skin.isBrutal ? p.radii.card : height / 2
            let shape = RoundedRectangle(cornerRadius: r, style: .continuous)

            configuration.label
                .font(.vazirHeadline)
                .foregroundColor(p.onAccent)
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .background {
                    shape
                        .fill(
                            LinearGradient(
                                colors: [p.accentTop, p.accent],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay(
                            shape.strokeBorder(
                                skin.isBrutal ? Color(hex: "#111111") : .clear,
                                lineWidth: skin.isBrutal ? 2.5 : 0
                            )
                        )
                        .shadow(
                            color: skin.isSoft ? p.softButtonDarkShadow : (skin.isBrutal ? Color(hex: "#111111") : p.shadowColor),
                            radius: skin.isBrutal ? 0 : (skin.isSoft ? 6 : p.shadowRadius),
                            x: skin.isBrutal ? 3 : (skin.isSoft ? 5 : p.shadowX),
                            y: skin.isBrutal ? 3 : (skin.isSoft ? 5 : p.shadowY)
                        )
                        .shadow(
                            color: skin.isSoft ? p.softLightShadow : .clear,
                            radius: skin.isSoft ? 6 : 0,
                            x: skin.isSoft ? -5 : 0,
                            y: skin.isSoft ? -5 : 0
                        )
                }
                .opacity(isEnabled ? (configuration.isPressed ? 0.88 : 1.0) : 0.48)
                .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
                .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
        }
    }
}

public struct FinanceSecondaryButtonStyle: ButtonStyle {
    public let skin: AppSkin
    public let tint: Color?
    public let height: CGFloat

    public init(skin: AppSkin, tint: Color? = nil, height: CGFloat = 46) {
        self.skin = skin
        self.tint = tint
        self.height = height
    }

    public func makeBody(configuration: Configuration) -> some View {
        let p = skin.palette
        let r: CGFloat = skin.isBrutal ? p.radii.field : height / 2
        let shape = RoundedRectangle(cornerRadius: r, style: .continuous)

        configuration.label
            .font(.vazir(13.5, weight: .semibold))
            .foregroundColor(tint ?? p.accent)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background {
                if skin.isSoft {
                    if configuration.isPressed {
                        SoftPressedBackground(palette: p, cornerRadius: r)
                    } else {
                        shape
                            .fill(p.card)
                            .shadow(color: p.softDarkShadow, radius: 5, x: 4, y: 4)
                            .shadow(color: p.softLightShadow, radius: 5, x: -4, y: -4)
                    }
                } else {
                    shape
                        .fill(configuration.isPressed ? p.field : Color.clear)
                        .overlay(
                            shape.strokeBorder(
                                skin.isBrutal ? Color(hex: "#111111") : p.hairline,
                                lineWidth: skin.isBrutal ? 2 : 1
                            )
                        )
                }
            }
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Compact pill button (`.mini`) used for Pay, Buy/Sell, Deposit/Withdraw, Settle, and backup CTA.
public struct FinanceMiniButtonStyle: ButtonStyle {
    public let skin: AppSkin
    public let tint: Color?

    public init(skin: AppSkin, tint: Color? = nil) {
        self.skin = skin
        self.tint = tint
    }

    public func makeBody(configuration: Configuration) -> some View {
        let p = skin.palette
        let r: CGFloat = skin.isBrutal ? 10 : 15
        let shape = RoundedRectangle(cornerRadius: r, style: .continuous)

        configuration.label
            .font(.vazir(12, weight: .semibold))
            .foregroundColor(tint ?? p.accent)
            .padding(.vertical, 6)
            .padding(.horizontal, 12)
            .background {
                if skin.isSoft {
                    if configuration.isPressed {
                        SoftPressedBackground(palette: p, cornerRadius: r)
                    } else {
                        shape
                            .fill(p.card)
                            .shadow(color: p.softDarkShadow, radius: 4, x: 3, y: 3)
                            .shadow(color: p.softLightShadow, radius: 4, x: -3, y: -3)
                    }
                } else {
                    shape
                        .fill(configuration.isPressed ? p.field : (skin.isGlass ? p.glassSoft : Color.clear))
                        .overlay(
                            shape.strokeBorder(
                                skin.isBrutal ? Color(hex: "#111111") : p.hairline,
                                lineWidth: skin.isBrutal ? 2 : 1
                            )
                        )
                }
            }
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

public struct FinanceRingButtonStyle: ButtonStyle {
    public let skin: AppSkin
    public let size: CGFloat
    public let onDark: Bool

    public init(skin: AppSkin, size: CGFloat = 36, onDark: Bool = false) {
        self.skin = skin
        self.size = size
        self.onDark = onDark
    }

    public func makeBody(configuration: Configuration) -> some View {
        let p = skin.palette
        let fg: Color = {
            if onDark {
                if skin.isSoft { return p.accent }
                if skin.isBrutal { return Color(hex: "#111111") }
                return p.heroInk
            }
            return skin.isBrutal ? Color(hex: "#111111") : p.accent
        }()
        let border: Color = {
            if skin.isBrutal { return Color(hex: "#111111") }
            if onDark { return p.heroLine }
            if skin.isGlass { return p.glassLine }
            return p.hairline
        }()

        configuration.label
            .foregroundColor(fg)
            .frame(width: size, height: size)
            .background {
                if skin.isSoft {
                    if configuration.isPressed {
                        Circle()
                            .fill(
                                p.field
                                    .shadow(.inner(color: p.softDarkShadow, radius: 3.5, x: 3, y: 3))
                                    .shadow(.inner(color: p.softLightShadow, radius: 3.5, x: -3, y: -3))
                            )
                    } else {
                        Circle()
                            .fill(p.card)
                            .shadow(color: p.softDarkShadow, radius: 4.5, x: 3.5, y: 3.5)
                            .shadow(color: p.softLightShadow, radius: 4.5, x: -3.5, y: -3.5)
                    }
                } else {
                    Circle()
                        .fill(
                            configuration.isPressed
                            ? p.field
                            : (skin.isGlass ? p.glassSoft : Color.clear)
                        )
                        .overlay(
                            Circle().strokeBorder(border, lineWidth: skin.isBrutal ? 2 : 1)
                        )
                }
            }
            .scaleEffect(configuration.isPressed ? 0.94 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

// MARK: - Staggered Entrance Animation (`.rise`)

public struct StaggeredAppearModifier: ViewModifier {
    public let index: Int
    public let delayStep: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    public init(index: Int = 0, delayStep: Double = 0.05) {
        self.index = index
        self.delayStep = delayStep
    }

    public func body(content: Content) -> some View {
        content
            .opacity(reduceMotion || appeared ? 1 : 0)
            .offset(y: reduceMotion || appeared ? 0 : 10)
            .onAppear {
                guard !appeared else { return }
                if reduceMotion {
                    appeared = true
                } else {
                    withAnimation(.timingCurve(0.16, 0.84, 0.34, 1.0, duration: 0.55).delay(Double(index) * delayStep)) {
                        appeared = true
                    }
                }
            }
    }
}

// MARK: - View Extensions

public extension View {
    func financeCard(skin: AppSkin, padding: CGFloat = 16) -> some View {
        modifier(FinanceCardModifier(skin: skin, padding: padding))
    }

    func financeHeroCard(skin: AppSkin, padding: CGFloat = 18) -> some View {
        modifier(FinanceHeroCardModifier(skin: skin, padding: padding))
    }

    func financeLoanStrip(skin: AppSkin, isRTL: Bool = true) -> some View {
        modifier(FinanceLoanStripModifier(skin: skin, isRTL: isRTL))
    }

    func financeTile(skin: AppSkin, padding: CGFloat = 14) -> some View {
        modifier(FinanceTileModifier(skin: skin, padding: padding))
    }

    func financeHeroSubTile(skin: AppSkin) -> some View {
        modifier(FinanceHeroSubTileModifier(skin: skin))
    }

    func financeField(skin: AppSkin) -> some View {
        modifier(FinanceFieldModifier(skin: skin))
    }

    func financeChip(skin: AppSkin, selected: Bool, tint: Color? = nil) -> some View {
        modifier(FinanceChipModifier(skin: skin, selected: selected, tint: tint))
    }

    func financeMonthChip(skin: AppSkin) -> some View {
        modifier(FinanceMonthChipModifier(skin: skin))
    }

    func financePrimaryButton(skin: AppSkin, height: CGFloat = 50) -> some View {
        buttonStyle(FinancePrimaryButtonStyle(skin: skin, height: height))
    }

    func financeSecondaryButton(skin: AppSkin, tint: Color? = nil, height: CGFloat = 46) -> some View {
        buttonStyle(FinanceSecondaryButtonStyle(skin: skin, tint: tint, height: height))
    }

    func financeDangerButton(skin: AppSkin, height: CGFloat = 46) -> some View {
        buttonStyle(FinanceSecondaryButtonStyle(skin: skin, tint: skin.palette.negative, height: height))
    }

    func financeMiniButton(skin: AppSkin, tint: Color? = nil) -> some View {
        buttonStyle(FinanceMiniButtonStyle(skin: skin, tint: tint))
    }

    func financeRingButton(skin: AppSkin, size: CGFloat = 36, onDark: Bool = false) -> some View {
        buttonStyle(FinanceRingButtonStyle(skin: skin, size: size, onDark: onDark))
    }

    func staggeredAppear(index: Int = 0, delayStep: Double = 0.05) -> some View {
        modifier(StaggeredAppearModifier(index: index, delayStep: delayStep))
    }
}
