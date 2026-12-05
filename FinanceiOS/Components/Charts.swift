import SwiftUI

// MARK: - Fair Angular Span Algorithm (js/ui/kit.js)

/// Distributes `usable` degrees proportionally across `values` while guaranteeing every slice
/// at least `minSpan` degrees so tiny slices keep clean rounded caps without overlapping neighbors.
public func fairAngularSpans(values: [Double], usable: Double, minSpan: Double) -> [Double] {
    guard !values.isEmpty else { return [] }
    var fixed = Set<Int>()
    var free = usable
    var rest = 0.0

    while true {
        free = usable - minSpan * Double(fixed.count)
        rest = values.enumerated().reduce(0.0) { acc, item in
            fixed.contains(item.offset) ? acc : acc + item.element
        }
        var grew = false
        for (i, v) in values.enumerated() where !fixed.contains(i) {
            if rest <= 0 || (free * v) / rest < minSpan {
                fixed.insert(i)
                grew = true
            }
        }
        if !grew || fixed.count == values.count { break }
    }

    return values.enumerated().map { i, v in
        fixed.contains(i) ? minSpan : (rest > 0 ? (free * v) / rest : 0)
    }
}

// MARK: - DonutChartView

/// Segmented donut with rounded separated caps (`js/ui/kit.js` `donut()`).
public struct DonutChartView<CenterContent: View>: View {
    public let values: [Double]
    public let colors: [Color]
    public let size: CGFloat
    public let strokeWidth: CGFloat
    public let trackColor: Color
    private let centerContent: CenterContent

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var animProgress: CGFloat = 0

    public init(
        values: [Double],
        colors: [Color],
        size: CGFloat = 118,
        strokeWidth: CGFloat = 14,
        trackColor: Color,
        @ViewBuilder center: () -> CenterContent
    ) {
        self.values = values
        self.colors = colors
        self.size = size
        self.strokeWidth = strokeWidth
        self.trackColor = trackColor
        self.centerContent = center()
    }

    public var body: some View {
        let radius = max(1, (size - strokeWidth) / 2.0)
        let activeIndices = values.indices.filter { values[$0] > 0 }
        let capDeg = Double(strokeWidth / 2.0 / radius) * (180.0 / .pi)
        let hasMultiple = activeIndices.count > 1
        let gap = hasMultiple ? capDeg * 2.0 + 4.0 : 0.0
        let activeValues = activeIndices.map { values[$0] }
        let spans = hasMultiple
            ? fairAngularSpans(values: activeValues, usable: 360.0, minSpan: gap + 1.5)
            : (activeIndices.isEmpty ? [] : [360.0])

        let segments: [(start: Double, sweep: Double, color: Color)] = {
            var list: [(Double, Double, Color)] = []
            var cursor = 0.0
            for (k, idx) in activeIndices.enumerated() {
                let draw = max(0, spans[k] - gap)
                let col = idx < colors.count ? colors[idx] : Color.gray
                if draw > 0 {
                    list.append((cursor + gap / 2.0, draw, col))
                }
                cursor += spans[k]
            }
            return list
        }()

        ZStack {
            Circle()
                .stroke(trackColor, lineWidth: strokeWidth)

            ForEach(Array(segments.enumerated()), id: \.offset) { _, seg in
                let startFrac = CGFloat(seg.start / 360.0)
                let sweepFrac = CGFloat(seg.sweep / 360.0) * (reduceMotion ? 1.0 : animProgress)
                Circle()
                    .trim(from: startFrac, to: min(1.0, startFrac + sweepFrac))
                    .stroke(
                        seg.color,
                        style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
            }

            centerContent
        }
        .frame(width: size, height: size)
        .onAppear {
            if reduceMotion {
                animProgress = 1
            } else {
                withAnimation(.timingCurve(0.16, 0.84, 0.34, 1.0, duration: 0.85)) {
                    animProgress = 1
                }
            }
        }
    }
}

public extension DonutChartView where CenterContent == AnyView {
    init(
        values: [Double],
        colors: [Color],
        size: CGFloat = 118,
        strokeWidth: CGFloat = 14,
        trackColor: Color,
        centerLabel: String? = nil,
        centerColor: Color = .secondary
    ) {
        let centerView: AnyView
        if let centerLabel, !centerLabel.isEmpty {
            centerView = AnyView(
                Text(centerLabel)
                    .font(.vazirCaption)
                    .foregroundColor(centerColor)
                    .multilineTextAlignment(.center)
            )
        } else {
            centerView = AnyView(EmptyView())
        }
        self.init(
            values: values,
            colors: colors,
            size: size,
            strokeWidth: strokeWidth,
            trackColor: trackColor
        ) {
            centerView
        }
    }
}

// MARK: - Category Slice Helper

public enum CategoryChartHelper {
    /// Caps a category breakdown to top 4 + aggregated 5th "Others" bucket (`home.js` `topSlices`).
    public static func topSlices(from all: [CategorySlice]) -> [CategorySlice] {
        let positive = all.filter { $0.total > 0 }
        guard positive.count > 5 else { return positive }
        let restTotal = positive.dropFirst(4).reduce(Int64(0)) { $0 + $1.total }
        let others = CategorySlice(
            categoryId: -1,
            nameFa: "سایر",
            nameEn: "Others",
            color: "#9AA3AE",
            total: restTotal
        )
        return Array(positive.prefix(4)) + [others]
    }
}

// MARK: - CategoryBarsView (Classic Home Vertical Bars)

/// 5-column vertical expense bar chart with pill tracks and tinted category icon chips (`home.js`).
public struct CategoryBarsView: View {
    public let slices: [CategorySlice]
    public let total: Int64
    public let skin: AppSkin
    public let lang: AppLanguage
    public let faDigits: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    public init(
        slices: [CategorySlice],
        total: Int64,
        skin: AppSkin,
        lang: AppLanguage,
        faDigits: Bool
    ) {
        self.slices = CategoryChartHelper.topSlices(from: slices)
        self.total = total
        self.skin = skin
        self.lang = lang
        self.faDigits = faDigits
    }

    public var body: some View {
        let p = skin.palette
        let maxVal = max(Int64(1), slices.map(\.total).max() ?? 1)

        HStack(alignment: .bottom, spacing: 6) {
            ForEach(Array(slices.enumerated()), id: \.element.id) { index, slice in
                let pct = total > 0 ? Int((Double(slice.total) * 100.0 / Double(total)).rounded()) : 0
                let barColor = BarColors.color(at: index, isOther: slice.isOthers)
                let chipBg = BarColors.chipBackground(at: index, isOther: slice.isOthers, isDark: skin.isDark)
                let chipInk = BarColors.chipInk(at: index, isOther: slice.isOthers, isDark: skin.isDark)
                let targetHeight = max(8.0, (100.0 * Double(slice.total) / Double(maxVal)).rounded())
                let iconName = slice.isOthers
                    ? "other"
                    : AppIcons.forCategory(nameFa: slice.nameFa, nameEn: slice.nameEn, kind: .expense)
                let trackRadius: CGFloat = skin.isBrutal ? 10 : 15

                VStack(spacing: 6) {
                    Text(Formatters.formatPercent(pct, lang: lang, faDigits: faDigits))
                        .font(.vazir(11, weight: .bold))
                        .foregroundColor(p.text)
                        .lineLimit(1)

                    ZStack(alignment: .bottom) {
                        if skin.isSoft {
                            SoftPressedBackground(palette: p, cornerRadius: trackRadius, fillColor: p.track)
                        } else {
                            RoundedRectangle(cornerRadius: trackRadius, style: .continuous)
                                .fill(p.track)
                        }

                        RoundedRectangle(cornerRadius: skin.isBrutal ? 0 : trackRadius, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [barColor, barColor.opacity(0.8)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(height: (reduceMotion || appeared) ? CGFloat(targetHeight) : 0)
                            .animation(
                                reduceMotion ? nil : .timingCurve(0.16, 0.84, 0.34, 1.0, duration: 0.9)
                                    .delay(0.2 + Double(index) * 0.07),
                                value: appeared
                            )
                    }
                    .frame(width: 30, height: 100)
                    .clipShape(RoundedRectangle(cornerRadius: trackRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: trackRadius, style: .continuous)
                            .strokeBorder(
                                skin.isBrutal ? Color(hex: "#111111") : .clear,
                                lineWidth: skin.isBrutal ? 2 : 0
                            )
                    )

                    TintedIconBadge(
                        icon: iconName,
                        background: chipBg,
                        tint: chipInk,
                        size: 28,
                        iconSize: 14,
                        skin: skin
                    )

                    Text(slice.displayName(lang: lang))
                        .font(.vazirMicro)
                        .foregroundColor(p.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .onAppear {
            appeared = true
        }
    }
}

// MARK: - StackedBarView (Fresh Home Horizontal Stacked Bar + Legend)

/// Horizontal stacked expense bar + 3-column dot legend used by the 5 newer skins (`home.js` `expenseCard`).
public struct StackedBarView: View {
    public let slices: [CategorySlice]
    public let total: Int64
    public let skin: AppSkin
    public let lang: AppLanguage
    public let faDigits: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    public init(
        slices: [CategorySlice],
        total: Int64,
        skin: AppSkin,
        lang: AppLanguage,
        faDigits: Bool
    ) {
        self.slices = CategoryChartHelper.topSlices(from: slices)
        self.total = total
        self.skin = skin
        self.lang = lang
        self.faDigits = faDigits
    }

    public var body: some View {
        let p = skin.palette
        let percentages: [Int] = slices.map { s in
            total > 0 ? Int((Double(s.total) * 100.0 / Double(total)).rounded()) : 0
        }
        let weights: [Double] = percentages.map { Double(max($0, 2)) }
        let weightSum = max(1.0, weights.reduce(0, +))

        VStack(spacing: 12) {
            GeometryReader { geo in
                let innerPad: CGFloat = skin.isSoft ? 3 : 0
                let gap: CGFloat = 4
                let availW = max(0, geo.size.width - innerPad * 2 - gap * CGFloat(max(0, slices.count - 1)))

                HStack(spacing: gap) {
                    ForEach(Array(slices.enumerated()), id: \.element.id) { i, slice in
                        let col = sliceColor(slice: slice, index: i, palette: p)
                        let segW = max(6, availW * CGFloat(weights[i] / weightSum))
                        let radius: CGFloat = skin.isBrutal ? 4 : 6

                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .fill(col)
                            .overlay(
                                RoundedRectangle(cornerRadius: radius, style: .continuous)
                                    .strokeBorder(
                                        skin.isBrutal ? Color(hex: "#111111") : .clear,
                                        lineWidth: skin.isBrutal ? 2 : 0
                                    )
                            )
                            .frame(width: (reduceMotion || appeared) ? segW : 0)
                            .animation(
                                reduceMotion ? nil : .timingCurve(0.16, 0.84, 0.34, 1.0, duration: 0.8),
                                value: appeared
                            )
                    }
                }
                .padding(innerPad)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .background {
                    if skin.isSoft {
                        SoftPressedBackground(palette: p, cornerRadius: 9)
                    }
                }
            }
            .frame(height: skin.isSoft ? 18 : 12)

            let cols = [
                GridItem(.flexible(), spacing: 10),
                GridItem(.flexible(), spacing: 10),
                GridItem(.flexible(), spacing: 10)
            ]
            LazyVGrid(columns: cols, alignment: .leading, spacing: 7) {
                ForEach(Array(slices.enumerated()), id: \.element.id) { i, slice in
                    let col = sliceColor(slice: slice, index: i, palette: p)
                    HStack(spacing: 5) {
                        Circle()
                            .fill(col)
                            .overlay(
                                Circle().strokeBorder(
                                    skin.isBrutal ? Color(hex: "#111111") : .clear,
                                    lineWidth: skin.isBrutal ? 1.5 : 0
                                )
                            )
                            .frame(width: 8, height: 8)
                        Text(slice.displayName(lang: lang))
                            .font(.vazir(11.5))
                            .foregroundColor(p.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                        Text(Formatters.formatPercent(percentages[i], lang: lang, faDigits: faDigits))
                            .font(.vazir(11.5, weight: .medium))
                            .foregroundColor(p.textSecondary)
                            .lineLimit(1)
                            .fixedSize()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .onAppear {
            appeared = true
        }
    }

    private func sliceColor(slice: CategorySlice, index: Int, palette: ThemePalette) -> Color {
        if slice.isOthers {
            return palette.catColors.count > 4 ? palette.catColors[4] : Color.gray
        }
        return palette.catColors[index % min(4, palette.catColors.count)]
    }
}

// MARK: - AreaLineChartView (Assets Value Over Time — Strictly LTR)

/// Area line chart matching `kit.js` `lineChart()`: time always runs left-to-right,
/// `#8FB0EA` 2.2pt stroke + vertical gradient fill, 5 Y-gridlines, adaptive floor, glowing end dot.
public struct AreaLineChartView: View {
    public let points: [AssetSeriesPoint]
    public let lineColor: Color
    public let inkColor: Color
    public let unit: CurrencyUnit
    public let lang: AppLanguage
    public let faDigits: Bool
    public let height: CGFloat

    public init(
        points: [AssetSeriesPoint],
        lineColor: Color = AssetColors.chartLine,
        inkColor: Color = .white,
        unit: CurrencyUnit,
        lang: AppLanguage,
        faDigits: Bool,
        height: CGFloat = 190
    ) {
        self.points = points
        self.lineColor = lineColor
        self.inkColor = inkColor
        self.unit = unit
        self.lang = lang
        self.faDigits = faDigits
        self.height = height
    }

    public var body: some View {
        let padL: CGFloat = 58
        let padR: CGFloat = 12
        let padT: CGFloat = 12
        let padB: CGFloat = 26

        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let plotW = max(1, w - padL - padR)
            let plotH = max(1, h - padT - padB)

            let rawValues = points.map { Double($0.value) }
            let maxVal = max(rawValues.max() ?? 1, 1)
            let minVal = rawValues.min() ?? 0
            let base = (minVal > maxVal * 0.4) ? (minVal * 0.97) : 0.0
            let top = maxVal * 1.03
            let span = max(1.0, top - base)

            let xPos: (Int) -> CGFloat = { index in
                guard points.count >= 2 else { return padL + plotW }
                return padL + (CGFloat(index) * plotW) / CGFloat(points.count - 1)
            }

            let yPos: (Double) -> CGFloat = { value in
                padT + plotH - CGFloat((value - base) / span) * plotH
            }

            ZStack(alignment: .topLeading) {
                // Gridlines, area fill, line stroke, and glowing last-point marker
                Canvas { ctx, _ in
                    // 5 horizontal gridlines (k = 0...4)
                    for k in 0...4 {
                        let v = base + (span * Double(k)) / 4.0
                        let yy = yPos(v)
                        var gridPath = Path()
                        gridPath.move(to: CGPoint(x: padL, y: yy))
                        gridPath.addLine(to: CGPoint(x: w - padR, y: yy))
                        ctx.stroke(
                            gridPath,
                            with: .color(inkColor.opacity(k == 0 ? 0.18 : 0.07)),
                            lineWidth: 1
                        )
                    }

                    guard !points.isEmpty else { return }

                    var linePath = Path()
                    for (i, pt) in points.enumerated() {
                        let p = CGPoint(x: xPos(i), y: yPos(Double(pt.value)))
                        if i == 0 {
                            linePath.move(to: p)
                        } else {
                            linePath.addLine(to: p)
                        }
                    }

                    if points.count >= 2 {
                        var areaPath = linePath
                        areaPath.addLine(to: CGPoint(x: xPos(points.count - 1), y: padT + plotH))
                        areaPath.addLine(to: CGPoint(x: xPos(0), y: padT + plotH))
                        areaPath.closeSubpath()

                        let gradient = Gradient(colors: [
                            lineColor.opacity(0.38),
                            lineColor.opacity(0.0)
                        ])
                        ctx.fill(
                            areaPath,
                            with: .linearGradient(
                                gradient,
                                startPoint: CGPoint(x: 0, y: padT),
                                endPoint: CGPoint(x: 0, y: padT + plotH)
                            )
                        )

                        ctx.stroke(
                            linePath,
                            with: .color(lineColor),
                            style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round)
                        )
                    }

                    // Glowing dot at final point
                    let lastIdx = points.count - 1
                    let lx = xPos(lastIdx)
                    let ly = yPos(Double(points[lastIdx].value))
                    let haloRect = CGRect(x: lx - 6, y: ly - 6, width: 12, height: 12)
                    let dotRect = CGRect(x: lx - 3.4, y: ly - 3.4, width: 6.8, height: 6.8)
                    ctx.fill(Path(ellipseIn: haloRect), with: .color(lineColor.opacity(0.25)))
                    ctx.fill(Path(ellipseIn: dotRect), with: .color(lineColor))
                }

                // Y-axis compact labels (Vazirmatn)
                ForEach(0...4, id: \.self) { k in
                    let v = base + (span * Double(k)) / 4.0
                    let yy = yPos(v)
                    let labelText: String = {
                        let rounded = Int64(v.rounded())
                        return rounded == 0
                            ? Formatters.digits(0, lang: lang, faDigits: faDigits)
                            : Formatters.formatCompact(rounded, unit: unit, lang: lang, faDigits: faDigits)
                    }()

                    Text(labelText)
                        .font(.vazir(9.5))
                        .foregroundColor(inkColor.opacity(0.55))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .frame(width: padL - 8, alignment: .trailing)
                        .position(x: (padL - 8) / 2.0, y: yy)
                }

                // X-axis Jalali day-month labels (first, optional mid, last)
                if !points.isEmpty {
                    let firstLabel = Formatters.formatDayMonth(points[0].date, lang: lang, faDigits: faDigits)
                    let lastLabel = Formatters.formatDayMonth(points[points.count - 1].date, lang: lang, faDigits: faDigits)
                    let midLabel: String? = points.count > 20
                        ? Formatters.formatDayMonth(points[points.count / 2].date, lang: lang, faDigits: faDigits)
                        : nil

                    HStack {
                        Text(firstLabel)
                            .font(.vazir(9.5))
                            .foregroundColor(inkColor.opacity(0.55))
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        if let midLabel {
                            Text(midLabel)
                                .font(.vazir(9.5))
                                .foregroundColor(inkColor.opacity(0.55))
                                .lineLimit(1)
                            Spacer(minLength: 4)
                        }
                        if points.count > 1 {
                            Text(lastLabel)
                                .font(.vazir(9.5))
                                .foregroundColor(inkColor.opacity(0.55))
                                .lineLimit(1)
                        }
                    }
                    .padding(.leading, padL)
                    .padding(.trailing, padR)
                    .frame(width: w, height: 16, alignment: .bottom)
                    .position(x: w / 2.0, y: h - 10)
                }
            }
        }
        .frame(height: height)
        .environment(\.layoutDirection, .leftToRight)
    }
}

// MARK: - MiniRingView (Loans Circular Progress Ring)

/// Circular progress ring (`kit.js` `miniRing`) with optional centered percentage text.
public struct MiniRingView: View {
    public let fraction: Double
    public let size: CGFloat
    public let label: String?
    public let skin: AppSkin

    public init(
        fraction: Double,
        size: CGFloat = 44,
        label: String? = nil,
        skin: AppSkin
    ) {
        self.fraction = max(0, min(1, fraction))
        self.size = size
        self.label = label
        self.skin = skin
    }

    public var body: some View {
        let p = skin.palette
        ZStack {
            Circle()
                .stroke(p.track, lineWidth: 4)
            if fraction > 0 {
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(
                        p.accent,
                        style: StrokeStyle(lineWidth: 4, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
            }
            if let label, !label.isEmpty {
                Text(label)
                    .font(.vazir(10, weight: .bold))
                    .foregroundColor(p.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: - ProgressPillView (Strictly LTR 22pt Progress Bar + %)

/// Animated horizontal progress pill with percentage readout (`kit.js` `pill()`).
public struct ProgressPillView: View {
    public let fraction: Double
    public let onDark: Bool
    public let skin: AppSkin
    public let lang: AppLanguage
    public let faDigits: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    public init(
        fraction: Double,
        onDark: Bool = false,
        skin: AppSkin,
        lang: AppLanguage,
        faDigits: Bool
    ) {
        self.fraction = max(0, min(1, fraction))
        self.onDark = onDark
        self.skin = skin
        self.lang = lang
        self.faDigits = faDigits
    }

    public var body: some View {
        let p = skin.palette
        let pct = Int(floor(fraction * 100.0))
        let pctText = Formatters.formatPercent(pct, lang: lang, faDigits: faDigits)

        HStack(spacing: 5) {
            GeometryReader { geo in
                let fillW = geo.size.width * CGFloat(reduceMotion || appeared ? fraction : 0)
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(onDark ? p.pillTrackOnDark : Color.white.opacity(0.12))

                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: onDark
                                    ? [p.pillFillStart, p.pillFillEnd]
                                    : [Color(hex: "#C7CED6"), .white],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: fillW)
                        .overlay(alignment: .trailing) {
                            if skin.isBrutal && onDark && fillW > 2 {
                                Rectangle()
                                    .fill(Color(hex: "#111111"))
                                    .frame(width: 2)
                            }
                        }
                        .animation(
                            reduceMotion ? nil : .timingCurve(0.16, 0.84, 0.34, 1.0, duration: 0.95).delay(0.2),
                            value: appeared
                        )
                }
                .clipShape(Capsule())
            }
            .frame(height: 14)

            Text(pctText)
                .font(.vazir(10, weight: .semibold))
                .foregroundColor(onDark ? p.pillPercentOnDark : .white)
                .frame(width: 34, alignment: .center)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(.horizontal, 4)
        .frame(height: 22)
        .background {
            if onDark {
                Capsule()
                    .fill(p.stripTint)
                    .overlay(Capsule().strokeBorder(p.stripLine, lineWidth: 1))
            } else {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [p.pillBgTop, p.pillBgBottom],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .onAppear {
            appeared = true
        }
    }
}

// MARK: - PlanSplitBarView (Loan Plan 3-Color Proportional Bar)

/// 3-segment proportional bar (paid green, overdue red, upcoming gold) for Payment Plan hero & rows.
public struct PlanSplitBarView: View {
    public let paid: Int64
    public let overdue: Int64
    public let upcoming: Int64
    public let maxTotal: Int64?
    public let height: CGFloat
    public let onHero: Bool
    public let skin: AppSkin

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    public init(
        paid: Int64,
        overdue: Int64,
        upcoming: Int64,
        maxTotal: Int64? = nil,
        height: CGFloat = 10,
        onHero: Bool = false,
        skin: AppSkin
    ) {
        self.paid = max(0, paid)
        self.overdue = max(0, overdue)
        self.upcoming = max(0, upcoming)
        self.maxTotal = maxTotal
        self.height = height
        self.onHero = onHero
        self.skin = skin
    }

    public var body: some View {
        let p = skin.palette
        let total = paid + overdue + upcoming
        let segments: [(Int64, Color)] = [
            (paid, FlowColors.income),
            (overdue, FlowColors.expense),
            (upcoming, FlowColors.installments)
        ].filter { $0.0 > 0 }

        let radius = height / 2.0

        GeometryReader { geo in
            let scale: CGFloat = {
                guard let maxTotal, maxTotal > 0 else { return 1.0 }
                return min(1.0, CGFloat(total) / CGFloat(maxTotal))
            }()
            let barWidth = geo.size.width * scale * (reduceMotion || appeared ? 1.0 : 0.0)
            let gap: CGFloat = 2
            let avail = max(0, barWidth - gap * CGFloat(max(0, segments.count - 1)))

            ZStack(alignment: .leading) {
                if !onHero && skin.isSoft {
                    SoftPressedBackground(palette: p, cornerRadius: radius, fillColor: p.track)
                } else {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(onHero ? p.heroTint : p.track)
                }

                if total > 0 {
                    HStack(spacing: gap) {
                        ForEach(Array(segments.enumerated()), id: \.offset) { _, seg in
                            let segW = avail * CGFloat(Double(seg.0) / Double(total))
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(seg.1)
                                .frame(width: max(0, segW))
                        }
                    }
                    .animation(
                        reduceMotion ? nil : .timingCurve(0.16, 0.84, 0.34, 1.0, duration: 0.8),
                        value: appeared
                    )
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        }
        .frame(height: height)
        .onAppear {
            appeared = true
        }
    }
}

// MARK: - AnimatedCounterText (900ms Cubic Ease-Out Rolling Counter)

/// Animates numeric balance/asset totals over 900ms with a cubic ease-out curve (`shell.js` `runCounters`).
public struct AnimatedCounterText: View {
    public let value: Int64
    public let unit: CurrencyUnit
    public let lang: AppLanguage
    public let faDigits: Bool
    public let signed: Bool
    public let withUnit: Bool
    public let font: Font
    public let color: Color?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var displayedValue: Double = 0
    @State private var hasAppeared = false

    public init(
        value: Int64,
        unit: CurrencyUnit,
        lang: AppLanguage,
        faDigits: Bool,
        signed: Bool = false,
        withUnit: Bool = false,
        font: Font = .vazirHero,
        color: Color? = nil
    ) {
        self.value = value
        self.unit = unit
        self.lang = lang
        self.faDigits = faDigits
        self.signed = signed
        self.withUnit = withUnit
        self.font = font
        self.color = color
    }

    public var body: some View {
        RollingCounterLabel(
            value: displayedValue,
            unit: unit,
            lang: lang,
            faDigits: faDigits,
            signed: signed,
            withUnit: withUnit,
            font: font,
            color: color
        )
        .onAppear {
            if reduceMotion {
                displayedValue = Double(value)
                hasAppeared = true
            } else if !hasAppeared {
                hasAppeared = true
                displayedValue = 0
                withAnimation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.9)) {
                    displayedValue = Double(value)
                }
            }
        }
        .onChange(of: value) { newValue in
            if reduceMotion {
                displayedValue = Double(newValue)
            } else {
                withAnimation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.9)) {
                    displayedValue = Double(newValue)
                }
            }
        }
        .onChange(of: unit) { _ in
            if !reduceMotion {
                displayedValue = 0
                withAnimation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.9)) {
                    displayedValue = Double(value)
                }
            }
        }
    }
}

private struct RollingCounterLabel: View, Animatable {
    var value: Double
    let unit: CurrencyUnit
    let lang: AppLanguage
    let faDigits: Bool
    let signed: Bool
    let withUnit: Bool
    let font: Font
    let color: Color?

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        let formatted = Formatters.formatMoney(
            Int64(value.rounded()),
            unit: unit,
            lang: lang,
            faDigits: faDigits,
            signed: signed,
            withUnit: withUnit
        )
        BiDiNumberText(formatted, font: font, color: color)
    }
}
