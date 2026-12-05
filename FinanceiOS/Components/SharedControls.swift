import SwiftUI
import UIKit
import UniformTypeIdentifiers

// MARK: - TopBarHeader (`.topbar`)

/// Shared top bar with optional RTL-aware circular back button, 22pt bold title, and trailing actions.
public struct TopBarHeader<Actions: View>: View {
    public let title: String
    public let skin: AppSkin
    public let isRTL: Bool
    public let onBack: (() -> Void)?
    private let actions: Actions

    public init(
        title: String,
        skin: AppSkin,
        isRTL: Bool,
        onBack: (() -> Void)? = nil,
        @ViewBuilder actions: () -> Actions
    ) {
        self.title = title
        self.skin = skin
        self.isRTL = isRTL
        self.onBack = onBack
        self.actions = actions()
    }

    public var body: some View {
        let p = skin.palette
        HStack(spacing: 10) {
            if let onBack {
                Button {
                    Haptics.light()
                    onBack()
                } label: {
                    AppIconView(name: isRTL ? "chev_right" : "chev_left", size: 16, strokeWidth: 1.9)
                }
                .financeRingButton(skin: skin, size: 36)
            }

            Text(title)
                .font(.vazir(22, weight: .bold))
                .foregroundColor(p.text)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)

            actions
        }
        .frame(minHeight: 52)
    }
}

public extension TopBarHeader where Actions == EmptyView {
    init(
        title: String,
        skin: AppSkin,
        isRTL: Bool,
        onBack: (() -> Void)? = nil
    ) {
        self.init(title: title, skin: skin, isRTL: isRTL, onBack: onBack, actions: { EmptyView() })
    }
}

// MARK: - SegmentedBar (`.seg`)

/// Skin-aware segmented pill bar supporting light, dark, glass, brutal, soft, and `onDark` hero variants.
public struct SegmentedBar<T: Hashable>: View {
    public let options: [(value: T, label: String)]
    @Binding public var selection: T
    public let skin: AppSkin
    public let onDark: Bool
    public let onSelect: ((T) -> Void)?

    public init(
        options: [(value: T, label: String)],
        selection: Binding<T>,
        skin: AppSkin,
        onDark: Bool = false,
        onSelect: ((T) -> Void)? = nil
    ) {
        self.options = options
        self._selection = selection
        self.skin = skin
        self.onDark = onDark
        self.onSelect = onSelect
    }

    public var body: some View {
        let p = skin.palette
        let outerRadius = p.radii.pill
        let itemRadius: CGFloat = skin.isBrutal ? 8 : max(10, outerRadius - 3)

        HStack(spacing: 3) {
            ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                let isSelected = option.value == selection
                Button {
                    guard selection != option.value else { return }
                    Haptics.selection()
                    withAnimation(.easeOut(duration: 0.18)) {
                        selection = option.value
                    }
                    onSelect?(option.value)
                } label: {
                    Text(option.label)
                        .font(.vazir(12.5, weight: isSelected ? .semibold : .regular))
                        .foregroundColor(labelColor(isSelected: isSelected, palette: p))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .padding(.horizontal, 4)
                        .background {
                            if isSelected {
                                activeBackground(itemRadius: itemRadius, palette: p)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background {
            if onDark {
                RoundedRectangle(cornerRadius: outerRadius, style: .continuous)
                    .fill(p.heroTint)
            } else if skin.isSoft {
                SoftPressedBackground(palette: p, cornerRadius: outerRadius)
            } else {
                RoundedRectangle(cornerRadius: outerRadius, style: .continuous)
                    .fill(p.field)
                    .overlay(
                        RoundedRectangle(cornerRadius: outerRadius, style: .continuous)
                            .strokeBorder(
                                skin.isBrutal ? Color(hex: "#111111") : .clear,
                                lineWidth: skin.isBrutal ? 2 : 0
                            )
                    )
            }
        }
    }

    private func labelColor(isSelected: Bool, palette p: ThemePalette) -> Color {
        if onDark {
            return isSelected ? p.heroInk : p.heroMuted
        }
        return isSelected ? p.onAccent : p.textSecondary
    }

    @ViewBuilder
    private func activeBackground(itemRadius: CGFloat, palette p: ThemePalette) -> some View {
        let shape = RoundedRectangle(cornerRadius: itemRadius, style: .continuous)
        if onDark {
            shape
                .fill(p.heroTint)
                .overlay(shape.strokeBorder(p.heroLine, lineWidth: 1))
        } else {
            shape
                .fill(
                    LinearGradient(
                        colors: [p.accentTop, p.accent],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        }
    }
}

// MARK: - FinanceToggle (`.toggle`)

/// Custom 46×28 pill toggle switch matching `css/app.css` & `.soft` neumorphic inset styling.
public struct FinanceToggle: View {
    @Binding public var isOn: Bool
    public let skin: AppSkin
    public let onToggle: ((Bool) -> Void)?

    public init(isOn: Binding<Bool>, skin: AppSkin, onToggle: ((Bool) -> Void)? = nil) {
        self._isOn = isOn
        self.skin = skin
        self.onToggle = onToggle
    }

    public var body: some View {
        let p = skin.palette
        Button {
            Haptics.selection()
            let next = !isOn
            withAnimation(.easeInOut(duration: 0.2)) {
                isOn = next
            }
            onToggle?(next)
        } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                if skin.isSoft && !isOn {
                    SoftPressedBackground(palette: p, cornerRadius: 14)
                        .frame(width: 46, height: 28)
                } else {
                    Capsule()
                        .fill(isOn ? p.accent : p.field)
                        .overlay(
                            Capsule().strokeBorder(
                                isOn ? p.accent : p.hairline,
                                lineWidth: skin.isBrutal ? 2 : 1
                            )
                        )
                        .frame(width: 46, height: 28)
                }

                Circle()
                    .fill(isOn ? p.onAccent : p.muted)
                    .frame(width: 20, height: 20)
                    .padding(4)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(isOn ? "On" : "Off")
    }
}

// MARK: - PeriodStepper

/// Jalali month or year `< Label >` stepper with RTL-mirrored chevron buttons.
public struct PeriodStepper: View {
    public let label: String
    public let skin: AppSkin
    public let isRTL: Bool
    public let centered: Bool
    public let fontSize: CGFloat
    public let onPrevious: () -> Void
    public let onNext: () -> Void

    public init(
        label: String,
        skin: AppSkin,
        isRTL: Bool,
        centered: Bool = true,
        fontSize: CGFloat = 15,
        onPrevious: @escaping () -> Void,
        onNext: @escaping () -> Void
    ) {
        self.label = label
        self.skin = skin
        self.isRTL = isRTL
        self.centered = centered
        self.fontSize = fontSize
        self.onPrevious = onPrevious
        self.onNext = onNext
    }

    public var body: some View {
        let p = skin.palette
        HStack(spacing: 8) {
            Button {
                Haptics.light()
                onPrevious()
            } label: {
                AppIconView(name: isRTL ? "chev_right" : "chev_left", size: 15, strokeWidth: 1.9)
            }
            .financeRingButton(skin: skin, size: 30)

            Text(label)
                .font(.vazir(fontSize, weight: .bold))
                .foregroundColor(p.text)
                .lineLimit(1)
                .frame(maxWidth: centered ? .infinity : nil, alignment: .center)

            Button {
                Haptics.light()
                onNext()
            } label: {
                AppIconView(name: isRTL ? "chev_left" : "chev_right", size: 15, strokeWidth: 1.9)
            }
            .financeRingButton(skin: skin, size: 30)
        }
    }
}

// MARK: - JalaliDatePickerView

/// Complete 7-column Saturday-first Jalali calendar picker dialog (`js/ui/layers.js` `datePicker`).
public struct JalaliDatePickerView: View {
    public let skin: AppSkin
    public let lang: AppLanguage
    public let faDigits: Bool
    public let allowClear: Bool
    public let onSelect: (String) -> Void
    public let onClear: (() -> Void)?
    public let onCancel: () -> Void

    @State private var viewYear: Int
    @State private var viewMonth: Int
    @State private var selectedISO: String

    private let todayISO: String = JalaliCalendar.todayISO()

    public init(
        initialISO: String?,
        skin: AppSkin,
        lang: AppLanguage,
        faDigits: Bool,
        allowClear: Bool = false,
        onSelect: @escaping (String) -> Void,
        onClear: (() -> Void)? = nil,
        onCancel: @escaping () -> Void
    ) {
        let resolved = (initialISO?.isEmpty == false) ? initialISO! : JalaliCalendar.todayISO()
        let j = JalaliCalendar.toJalali(resolved)
        self._viewYear = State(initialValue: j.year)
        self._viewMonth = State(initialValue: j.month)
        self._selectedISO = State(initialValue: resolved)
        self.skin = skin
        self.lang = lang
        self.faDigits = faDigits
        self.allowClear = allowClear
        self.onSelect = onSelect
        self.onClear = onClear
        self.onCancel = onCancel
    }

    public var body: some View {
        let p = skin.palette
        let weekHeaders = JalaliCalendar.weekdayShortNames(lang: lang)
        let firstOfMonthISO = JalaliCalendar.toGregorian(year: viewYear, month: viewMonth, day: 1)
        let leadingBlanks = JalaliCalendar.weekdaySatFirst(firstOfMonthISO)
        let daysInMonth = JalaliCalendar.monthLength(year: viewYear, month: viewMonth)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)

        VStack(alignment: .leading, spacing: 14) {
            Text(L.t("pick_date", lang: lang))
                .font(.vazirTitle)
                .foregroundColor(p.text)

            PeriodStepper(
                label: Formatters.formatMonthYear(year: viewYear, month: viewMonth, lang: lang, faDigits: faDigits),
                skin: skin,
                isRTL: lang.isRTL,
                centered: true,
                fontSize: 14.5,
                onPrevious: {
                    let prev = JalaliCalendar.addMonths(year: viewYear, month: viewMonth, delta: -1)
                    viewYear = prev.year
                    viewMonth = prev.month
                },
                onNext: {
                    let next = JalaliCalendar.addMonths(year: viewYear, month: viewMonth, delta: 1)
                    viewYear = next.year
                    viewMonth = next.month
                }
            )

            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(Array(weekHeaders.enumerated()), id: \.offset) { _, name in
                    Text(name)
                        .font(.vazirCaption)
                        .foregroundColor(p.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }

                ForEach(0..<leadingBlanks, id: \.self) { blankIdx in
                    Color.clear
                        .aspectRatio(1, contentMode: .fit)
                        .id("blank_\(blankIdx)")
                }

                ForEach(1...daysInMonth, id: \.self) { day in
                    let iso = JalaliCalendar.toGregorian(year: viewYear, month: viewMonth, day: day)
                    let isSelected = (iso == selectedISO)
                    let isToday = (iso == todayISO)

                    Button {
                        Haptics.selection()
                        selectedISO = iso
                    } label: {
                        Text(Formatters.digits(day, lang: lang, faDigits: faDigits))
                            .font(.vazir(13, weight: isSelected ? .bold : .regular))
                            .foregroundColor(isSelected ? p.onAccent : p.text)
                            .frame(maxWidth: .infinity)
                            .aspectRatio(1, contentMode: .fit)
                            .background {
                                if isSelected {
                                    Circle().fill(p.accent)
                                } else if isToday {
                                    Circle().strokeBorder(p.hairline, lineWidth: 1.2)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 6) {
                Button {
                    Haptics.light()
                    let t = JalaliCalendar.today()
                    viewYear = t.year
                    viewMonth = t.month
                    selectedISO = todayISO
                } label: {
                    Text(L.t("today", lang: lang))
                        .font(.vazir(13.5, weight: .medium))
                        .foregroundColor(p.textSecondary)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 10)
                }
                .buttonStyle(.plain)

                if allowClear, let onClear {
                    Button {
                        Haptics.light()
                        onClear()
                    } label: {
                        Text(L.t("clear_date", lang: lang))
                            .font(.vazir(13, weight: .medium))
                            .foregroundColor(p.negative)
                            .padding(.vertical, 8)
                            .padding(.horizontal, 8)
                    }
                    .buttonStyle(.plain)
                }

                Spacer(minLength: 4)

                Button {
                    onCancel()
                } label: {
                    Text(L.t("cancel", lang: lang))
                        .font(.vazir(14, weight: .medium))
                        .foregroundColor(p.textSecondary)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 12)
                }
                .buttonStyle(.plain)

                Button {
                    Haptics.light()
                    onSelect(selectedISO)
                } label: {
                    Text(L.t("ok", lang: lang))
                        .font(.vazir(14, weight: .bold))
                        .foregroundColor(p.accent)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 12)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(22)
        .background {
            let r = p.radii.dialog
            let shape = RoundedRectangle(cornerRadius: r, style: .continuous)
            shape
                .fill(p.card)
                .overlay(
                    shape.strokeBorder(
                        skin.isBrutal ? Color(hex: "#111111") : (skin.isGlass ? p.glassLine : .clear),
                        lineWidth: skin.isBrutal ? 2.5 : (skin.isGlass ? 1 : 0)
                    )
                )
        }
        .environment(\.layoutDirection, lang.layoutDirection)
    }
}

// MARK: - CustomAmountKeypad (Quick-Add 3x4 Keypad with `000`, Strictly LTR)

/// Built-in 12-key calculator-style amount keypad (`1-9, 000, 0, backspace`, max 13 digits).
public struct CustomAmountKeypad: View {
    @Binding public var digits: String
    public let maxDigits: Int
    public let skin: AppSkin
    public let lang: AppLanguage
    public let faDigits: Bool

    private static let keys: [String] = [
        "1", "2", "3",
        "4", "5", "6",
        "7", "8", "9",
        "000", "0", "<"
    ]

    public init(
        digits: Binding<String>,
        maxDigits: Int = 13,
        skin: AppSkin,
        lang: AppLanguage,
        faDigits: Bool
    ) {
        self._digits = digits
        self.maxDigits = maxDigits
        self.skin = skin
        self.lang = lang
        self.faDigits = faDigits
    }

    public var body: some View {
        let p = skin.palette
        let cols = Array(repeating: GridItem(.flexible(), spacing: 4), count: 3)

        LazyVGrid(columns: cols, spacing: 4) {
            ForEach(Self.keys, id: \.self) { key in
                Button {
                    handleKey(key)
                } label: {
                    Group {
                        if key == "<" {
                            AppIconView(name: "backspace", size: 24, strokeWidth: 1.8, color: p.text)
                        } else {
                            Text(Formatters.digits(key, lang: lang, faDigits: faDigits))
                                .font(.vazir(key == "000" ? 17 : 23, weight: .medium))
                                .foregroundColor(p.text)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                }
                .buttonStyle(KeypadKeyButtonStyle(skin: skin))
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func handleKey(_ key: String) {
        Haptics.light()
        if key == "<" {
            if !digits.isEmpty {
                digits.removeLast()
            }
            return
        }
        let combined = (digits + key).drop { $0 == "0" }
        let next = String(combined)
        guard next.count <= maxDigits else { return }
        digits = next
    }
}

private struct KeypadKeyButtonStyle: ButtonStyle {
    let skin: AppSkin

    func makeBody(configuration: Configuration) -> some View {
        let p = skin.palette
        configuration.label
            .background {
                if configuration.isPressed {
                    if skin.isSoft {
                        SoftPressedBackground(palette: p, cornerRadius: 14)
                    } else {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(p.field)
                    }
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

// MARK: - PinDotsView & PinKeypadView (Strictly LTR)

/// Four PIN indicator dots (`css/app.css` `.pin-dots`).
public struct PinDotsView: View {
    public let filledCount: Int
    public let length: Int
    public let skin: AppSkin

    public init(filledCount: Int, length: Int = 4, skin: AppSkin) {
        self.filledCount = filledCount
        self.length = length
        self.skin = skin
    }

    public var body: some View {
        let p = skin.palette
        HStack(spacing: 14) {
            ForEach(0..<length, id: \.self) { index in
                let filled = index < filledCount
                Circle()
                    .fill(filled ? p.accent : Color.clear)
                    .overlay(
                        Circle().strokeBorder(p.accent, lineWidth: 1.5)
                    )
                    .frame(width: 14, height: 14)
                    .scaleEffect(filled ? 1.1 : 1.0)
                    .animation(.spring(response: 0.22, dampingFraction: 0.6), value: filled)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// 3×4 PIN numeric keypad (`1-9`, optional biometric icon button, `0`, `backspace`).
public struct PinKeypadView: View {
    public let skin: AppSkin
    public let lang: AppLanguage
    public let faDigits: Bool
    public let biometricIcon: String?
    public let onDigit: (String) -> Void
    public let onBackspace: () -> Void
    public let onBiometric: (() -> Void)?

    private static let keys: [String] = [
        "1", "2", "3",
        "4", "5", "6",
        "7", "8", "9",
        "BIO", "0", "<"
    ]

    public init(
        skin: AppSkin,
        lang: AppLanguage,
        faDigits: Bool,
        biometricIcon: String? = nil,
        onDigit: @escaping (String) -> Void,
        onBackspace: @escaping () -> Void,
        onBiometric: (() -> Void)? = nil
    ) {
        self.skin = skin
        self.lang = lang
        self.faDigits = faDigits
        self.biometricIcon = biometricIcon
        self.onDigit = onDigit
        self.onBackspace = onBackspace
        self.onBiometric = onBiometric
    }

    public var body: some View {
        let p = skin.palette
        let cols = Array(repeating: GridItem(.flexible(), spacing: 4), count: 3)

        LazyVGrid(columns: cols, spacing: 4) {
            ForEach(Self.keys, id: \.self) { key in
                if key == "BIO" {
                    if let biometricIcon, let onBiometric {
                        Button {
                            Haptics.light()
                            onBiometric()
                        } label: {
                            AppIconView(name: biometricIcon, size: 24, strokeWidth: 1.8, color: p.accent)
                                .frame(maxWidth: .infinity)
                                .frame(height: 52)
                        }
                        .buttonStyle(KeypadKeyButtonStyle(skin: skin))
                    } else {
                        Color.clear.frame(height: 52)
                    }
                } else {
                    Button {
                        Haptics.light()
                        if key == "<" {
                            onBackspace()
                        } else {
                            onDigit(key)
                        }
                    } label: {
                        Group {
                            if key == "<" {
                                AppIconView(name: "backspace", size: 24, strokeWidth: 1.8, color: p.text)
                            } else {
                                Text(Formatters.digits(key, lang: lang, faDigits: faDigits))
                                    .font(.vazir(23, weight: .medium))
                                    .foregroundColor(p.text)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                    }
                    .buttonStyle(KeypadKeyButtonStyle(skin: skin))
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}

// MARK: - SwipeToDeleteRow

/// Horizontal swipe-to-delete wrapper matching `actions.js` & `skins.css`:
/// reveals the red trash underlay ONLY once horizontal swiping starts so translucent Glass rows never bleed red.
public struct SwipeToDeleteRow<Content: View>: View {
    public let skin: AppSkin
    public let cornerRadius: CGFloat
    public let threshold: CGFloat
    public let onDeleteRequest: () -> Void
    private let content: Content

    @State private var offsetX: CGFloat = 0
    @State private var isSwiping = false
    @State private var crossedThreshold = false

    public init(
        skin: AppSkin,
        cornerRadius: CGFloat? = nil,
        threshold: CGFloat = 110,
        onDeleteRequest: @escaping () -> Void,
        @ViewBuilder content: () -> Content
    ) {
        self.skin = skin
        self.cornerRadius = cornerRadius ?? skin.palette.radii.item
        self.threshold = threshold
        self.onDeleteRequest = onDeleteRequest
        self.content = content()
    }

    public var body: some View {
        let p = skin.palette
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        ZStack {
            if isSwiping {
                HStack {
                    AppIconView(name: "trash", size: 20, strokeWidth: 1.8, color: p.negative)
                    Spacer()
                    AppIconView(name: "trash", size: 20, strokeWidth: 1.8, color: p.negative)
                }
                .padding(.horizontal, 18)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(shape.fill(p.negativeBg))
            }

            content
                .background {
                    if skin.isGlass && isSwiping {
                        shape.fill(p.card)
                    }
                }
                .offset(x: offsetX)
                .simultaneousGesture(
                    DragGesture(minimumDistance: 16, coordinateSpace: .local)
                        .onChanged { value in
                            let dx = value.translation.width
                            let dy = value.translation.height
                            if !isSwiping {
                                guard abs(dx) > abs(dy) * 1.4 else { return }
                                isSwiping = true
                            }
                            offsetX = dx
                            let crossed = abs(dx) >= threshold
                            if crossed != crossedThreshold {
                                crossedThreshold = crossed
                                if crossed { Haptics.warning() }
                            }
                        }
                        .onEnded { value in
                            guard isSwiping else { return }
                            let triggered = abs(value.translation.width) >= threshold
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                                offsetX = 0
                            }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                                isSwiping = false
                                crossedThreshold = false
                            }
                            if triggered {
                                onDeleteRequest()
                            }
                        }
                )
        }
        .clipShape(shape)
    }
}

// MARK: - FlowChipLayout (iOS 16 SwiftUI Layout Protocol — RTL & LTR Safe)

/// Wrapping horizontal chip flow layout (`.wrap`). SwiftUI's `Layout` protocol automatically mirrors
/// `place(at:)` in RTL environments so chips flow right-to-left in Persian and left-to-right in English.
public struct FlowChipLayout: Layout {
    public var spacing: CGFloat
    public var rowSpacing: CGFloat

    public init(spacing: CGFloat = 6, rowSpacing: CGFloat = 6) {
        self.spacing = spacing
        self.rowSpacing = rowSpacing
    }

    public func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var rowHeight: CGFloat = 0
        var maxRowWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > 0 && currentX + size.width > maxWidth {
                maxRowWidth = max(maxRowWidth, currentX - spacing)
                currentX = 0
                currentY += rowHeight + rowSpacing
                rowHeight = 0
            }
            currentX += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        if currentX > 0 {
            maxRowWidth = max(maxRowWidth, currentX - spacing)
        }
        let finalWidth = maxWidth.isFinite ? maxWidth : maxRowWidth
        return CGSize(width: finalWidth, height: currentY + rowHeight)
    }

    public func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        var currentX = bounds.minX
        var currentY = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > bounds.minX && currentX + size.width > bounds.maxX {
                currentX = bounds.minX
                currentY += rowHeight + rowSpacing
                rowHeight = 0
            }
            subview.place(
                at: CGPoint(x: currentX, y: currentY),
                anchor: .topLeading,
                proposal: ProposedViewSize(size)
            )
            currentX += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

// MARK: - ToastOverlay & EmptyStateView

/// Non-blocking floating toast notification pill matching `.toast` (`shell.js`).
public struct ToastOverlay: View {
    public let message: String?
    public let skin: AppSkin
    public let bottomPadding: CGFloat

    public init(message: String?, skin: AppSkin, bottomPadding: CGFloat = 104) {
        self.message = message
        self.skin = skin
        self.bottomPadding = bottomPadding
    }

    public var body: some View {
        let p = skin.palette
        VStack {
            Spacer()
            if let message, !message.isEmpty {
                Text(message)
                    .font(.vazir(13, weight: .medium))
                    .foregroundColor(p.toastText)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 18)
                    .background(
                        RoundedRectangle(cornerRadius: skin.isBrutal ? 12 : 18, style: .continuous)
                            .fill(p.toastBg)
                    )
                    .shadow(color: Color.black.opacity(0.18), radius: 10, x: 0, y: 4)
                    .padding(.bottom, bottomPadding)
                    .transition(.scale(scale: 0.92).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.2), value: message)
        .allowsHitTesting(false)
    }
}

/// Centered muted empty-state hint matching `.hint`.
public struct EmptyStateView: View {
    public let text: String
    public let skin: AppSkin
    public let icon: String?
    public let verticalPadding: CGFloat

    public init(
        text: String,
        skin: AppSkin,
        icon: String? = nil,
        verticalPadding: CGFloat = 18
    ) {
        self.text = text
        self.skin = skin
        self.icon = icon
        self.verticalPadding = verticalPadding
    }

    public var body: some View {
        let p = skin.palette
        VStack(spacing: 8) {
            if let icon {
                AppIconView(name: icon, size: 26, strokeWidth: 1.6, color: p.muted.opacity(0.75))
            }
            Text(text)
                .font(.vazirSubheadline)
                .foregroundColor(p.muted)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, verticalPadding)
        .padding(.horizontal, 8)
    }
}

// MARK: - UIKit Bridges (ShareSheet, DocumentPicker, HTMLPrintPresenter)

/// Native iOS Share Sheet (`UIActivityViewController`) for sharing `.db`, `.xlsx`, `.ics`, `.html`, or `.pdf` files.
public struct ShareSheet: UIViewControllerRepresentable {
    public let items: [Any]
    public let onComplete: ((Bool) -> Void)?

    public init(items: [Any], onComplete: ((Bool) -> Void)? = nil) {
        self.items = items
        self.onComplete = onComplete
    }

    public func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        controller.completionWithItemsHandler = { _, completed, _, _ in
            onComplete?(completed)
        }
        return controller
    }

    public func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

/// Native iOS Document Picker (`UIDocumentPickerViewController`) for importing `finance.db` / `.sqlite` files.
/// Uses `asCopy: true` so iOS copies the chosen file into a locally readable temporary path automatically.
public struct DocumentPicker: UIViewControllerRepresentable {
    public let contentTypes: [UTType]
    public let onPick: (URL) -> Void
    public let onCancel: (() -> Void)?

    public static var sqliteTypes: [UTType] {
        var types: [UTType] = [.database, .data, .item]
        for ext in ["db", "sqlite", "sqlite3"] {
            if let t = UTType(filenameExtension: ext) {
                types.insert(t, at: 0)
            }
        }
        return types
    }

    public init(
        contentTypes: [UTType] = DocumentPicker.sqliteTypes,
        onPick: @escaping (URL) -> Void,
        onCancel: (() -> Void)? = nil
    ) {
        self.contentTypes = contentTypes
        self.onPick = onPick
        self.onCancel = onCancel
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick, onCancel: onCancel)
    }

    public func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: contentTypes, asCopy: true)
        picker.allowsMultipleSelection = false
        picker.delegate = context.coordinator
        return picker
    }

    public func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    public final class Coordinator: NSObject, UIDocumentPickerDelegate {
        private let onPick: (URL) -> Void
        private let onCancel: (() -> Void)?

        init(onPick: @escaping (URL) -> Void, onCancel: (() -> Void)?) {
            self.onPick = onPick
            self.onCancel = onCancel
        }

        public func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            if let url = urls.first {
                onPick(url)
            }
        }

        public func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            onCancel?()
        }
    }
}

/// Presents the native iOS AirPrint / Save-to-PDF sheet for HTML financial reports (`css/print.css`)
/// and can also render HTML directly to an A4 PDF file in the temporary directory.
@MainActor
public enum HTMLPrintPresenter {
    /// Opens iOS `UIPrintInteractionController` (AirPrint + pinch-to-PDF share sheet).
    public static func presentPrint(html: String, jobName: String) {
        let controller = UIPrintInteractionController.shared
        let info = UIPrintInfo(dictionary: nil)
        info.outputType = .general
        info.jobName = jobName
        controller.printInfo = info
        let formatter = UIMarkupTextPrintFormatter(markupText: html)
        formatter.perPageContentInsets = UIEdgeInsets(top: 40, left: 40, bottom: 40, right: 40)
        controller.printFormatter = formatter
        controller.present(animated: true, completionHandler: nil)
    }

    /// Renders an HTML report string into an A4 PDF file (`595.2 × 841.8 pt`, `14mm ≈ 40pt` margins).
    public static func renderA4PDF(html: String, fileName: String) -> URL? {
        let renderer = UIPrintPageRenderer()
        let formatter = UIMarkupTextPrintFormatter(markupText: html)
        renderer.addPrintFormatter(formatter, startingAtPageAt: 0)

        let pageSize = CGSize(width: 595.2, height: 841.8) // A4 at 72 dpi
        let margin: CGFloat = 40.0                         // ~14mm (css/print.css)
        let paperRect = CGRect(origin: .zero, size: pageSize)
        let printableRect = paperRect.insetBy(dx: margin, dy: margin)

        renderer.setValue(NSValue(cgRect: paperRect), forKey: "paperRect")
        renderer.setValue(NSValue(cgRect: printableRect), forKey: "printableRect")

        let data = NSMutableData()
        UIGraphicsBeginPDFContextToData(data, paperRect, nil)
        let pageCount = max(1, renderer.numberOfPages)
        renderer.prepare(forDrawingPages: NSRange(location: 0, length: pageCount))
        for pageIndex in 0..<pageCount {
            UIGraphicsBeginPDFPage()
            renderer.drawPage(at: pageIndex, in: UIGraphicsGetPDFContextBounds())
        }
        UIGraphicsEndPDFContext()

        let safeName = fileName.hasSuffix(".pdf") ? fileName : "\(fileName).pdf"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(safeName)
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }
}
