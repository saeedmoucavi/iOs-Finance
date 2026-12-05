import SwiftUI
import UIKit

// MARK: - Vazirmatn Font System

/// Exact PostScript font names verified from bundled Vazirmatn TTF `name` tables (nameID 6).
public enum VazirFontName {
    public static let regular = "Vazirmatn-Regular"
    public static let medium  = "Vazirmatn-Medium"
    public static let bold    = "Vazirmatn-Bold"

    /// Maps a SwiftUI `Font.Weight` to the matching bundled Vazirmatn PostScript name.
    /// Matches `css/tokens.css`: 300–400 -> Regular, 500 -> Medium, 600–800 -> Bold.
    public static func postScriptName(for weight: Font.Weight) -> String {
        switch weight {
        case .ultraLight, .thin, .light, .regular:
            return regular
        case .medium:
            return medium
        case .semibold, .bold, .heavy, .black:
            return bold
        default:
            return regular
        }
    }

    public static func postScriptName(for uiWeight: UIFont.Weight) -> String {
        if uiWeight >= .semibold {
            return bold
        } else if uiWeight >= .medium {
            return medium
        } else {
            return regular
        }
    }
}

public extension Font {
    /// Primary Vazirmatn custom font helper.
    static func vazir(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .custom(VazirFontName.postScriptName(for: weight), size: size)
    }

    /// Relative-scaling Vazirmatn font (tracks Dynamic Type relative to a UIKit text style).
    static func vazir(_ size: CGFloat, weight: Font.Weight = .regular, relativeTo style: Font.TextStyle) -> Font {
        .custom(VazirFontName.postScriptName(for: weight), size: size, relativeTo: style)
    }

    // MARK: Type Scale (matching FinanceWeb tokens & screen typography)

    /// 36pt bold — Quick-Add big keypad amount (`.amount-big`).
    static let vazirKeypadAmount: Font = .vazir(36, weight: .semibold)
    /// 34pt bold — Fresh-skin Home hero balance (`.bal-big`).
    static let vazirHeroFresh: Font    = .vazir(34, weight: .bold)
    /// 29pt semibold — Classic Home & Assets hero balance (`.hero .big`).
    static let vazirHero: Font         = .vazir(29, weight: .semibold)
    /// 25pt bold — Home header main line (`.home-head .main`).
    static let vazirHomeMain: Font     = .vazir(25, weight: .bold)
    /// 22pt bold — Screen top bar title (`.topbar h1`).
    static let vazirTopTitle: Font     = .vazir(22, weight: .bold)
    /// 20pt regular — Home header top subtitle (`.home-head .top`).
    static let vazirHomeTop: Font      = .vazir(20, weight: .light)
    /// 17pt bold — Sheet & dialog title (`.sheet h2`, `.dialog h2`).
    static let vazirTitle: Font        = .vazir(17, weight: .bold)
    /// 16pt medium — Form text inputs (`.field input`) & primary sheet CTA.
    static let vazirInput: Font        = .vazir(16, weight: .medium)
    /// 15pt semibold — Primary button & stat value.
    static let vazirHeadline: Font     = .vazir(15, weight: .semibold)
    /// 14pt regular — Base app body text (`--text-size: 14px`).
    static let vazirBody: Font         = .vazir(14, weight: .regular)
    /// 13.5pt semibold — List row title & card heading (`.item .title`, `.menu .title`).
    static let vazirRowTitle: Font     = .vazir(13.5, weight: .semibold)
    /// 12.5pt regular — Segmented controls, chips, hints, legend rows.
    static let vazirSubheadline: Font  = .vazir(12.5, weight: .regular)
    /// 12pt medium — Field labels, compact buttons, month chip.
    static let vazirFootnote: Font     = .vazir(12, weight: .medium)
    /// 11pt regular — Row subtitles, status labels, timestamps.
    static let vazirCaption: Font      = .vazir(11, weight: .regular)
    /// 10.5pt medium — Bottom navigation labels & chart axis captions.
    static let vazirMicro: Font        = .vazir(10.5, weight: .medium)
}

public extension UIFont {
    static func vazir(_ size: CGFloat, weight: UIFont.Weight = .regular) -> UIFont {
        UIFont(name: VazirFontName.postScriptName(for: weight), size: size)
            ?? UIFont.systemFont(ofSize: size, weight: weight)
    }
}

// MARK: - BiDi / RTL Numeric Isolation

/// Unicode Bidirectional control characters matching `js/core.js`.
public enum BiDi {
    /// Left-to-Right Isolate (`U+2066`) — keeps `+`/`−` sign glued to digits inside RTL sentences.
    public static let lri = "\u{2066}"
    /// Pop Directional Isolate (`U+2069`).
    public static let pdi = "\u{2069}"
    /// Unicode minus sign (`U+2212`).
    public static let minus = "\u{2212}"

    /// Wraps a numeric/signed string in LRI…PDI so RTL layout never flips the sign to the trailing side.
    public static func isolate(_ text: String) -> String {
        "\(lri)\(text)\(pdi)"
    }
}

/// Renders numeric values (amounts, balances, signed deltas) with BiDi isolation and tabular figures
/// so rolling counters and column-aligned amounts never jitter horizontally.
public struct BiDiNumberText: View {
    public let text: String
    public let font: Font
    public let color: Color?
    public let lineLimit: Int?
    public let minimumScaleFactor: CGFloat

    public init(
        _ text: String,
        font: Font = .vazirBody,
        color: Color? = nil,
        lineLimit: Int? = 1,
        minimumScaleFactor: CGFloat = 0.7
    ) {
        self.text = text
        self.font = font
        self.color = color
        self.lineLimit = lineLimit
        self.minimumScaleFactor = minimumScaleFactor
    }

    public var body: some View {
        let base = Text(verbatim: alreadyIsolated ? text : BiDi.isolate(text))
            .font(font)
            .monospacedDigit()
            .lineLimit(lineLimit)
            .minimumScaleFactor(minimumScaleFactor)
        if let color {
            base.foregroundColor(color)
        } else {
            base
        }
    }

    private var alreadyIsolated: Bool {
        text.hasPrefix(BiDi.lri) && text.hasSuffix(BiDi.pdi)
    }
}
