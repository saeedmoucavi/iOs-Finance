import SwiftUI

/// Reports sub-screen: monthly/yearly cash flow, overall financial position, category breakdowns, and Excel/PDF/HTML export.
public struct ReportsView: View {
    @EnvironmentObject var store: AppStore

    public init() {}

    public var body: some View {
        let skin = store.skin
        let p = skin.palette
        let isRTL = store.lang.isRTL
        let report = store.currentReportBundle()
        let totals = report.totals
        let pos = report.position

        let positionRows: [(String, Int64)] = [
            (store.t("assets_total"), pos.assets),
            (store.t("final_total"), pos.finalTotal),
            (store.t("receivables"), pos.receivable),
            (store.t("payables"), pos.payable),
            (store.t("loan_debt"), pos.loanDebt),
            (store.t("net_worth"), pos.netWorth)
        ]

        ZStack {
            SkinWallpaperView(skin: skin)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    TopBarHeader(
                        title: store.t("reports"),
                        skin: skin,
                        isRTL: isRTL,
                        onBack: { store.pop() }
                    )

                    SegmentedBar(
                        options: [
                            (value: false, label: store.t("monthly")),
                            (value: true, label: store.t("yearly"))
                        ],
                        selection: $store.reportYearly,
                        skin: skin
                    )

                    PeriodStepper(
                        label: report.label,
                        skin: skin,
                        isRTL: isRTL,
                        onPrevious: { store.shiftReportPeriod(by: -1) },
                        onNext: { store.shiftReportPeriod(by: 1) }
                    )

                    // Flow Card
                    HStack(spacing: 14) {
                        VStack(alignment: .leading, spacing: 8) {
                            flowLegendRow(
                                color: FlowColors.income,
                                label: store.t("income"),
                                amount: totals.income,
                                palette: p
                            )
                            flowLegendRow(
                                color: FlowColors.savingsWithdrawal,
                                label: store.t("savings_withdrawal"),
                                amount: totals.savingsWithdrawal,
                                palette: p
                            )
                            flowLegendRow(
                                color: FlowColors.expense,
                                label: store.t("expenses"),
                                amount: totals.expense,
                                palette: p
                            )
                            flowLegendRow(
                                color: FlowColors.installments,
                                label: store.t("installments"),
                                amount: totals.totalInstallments,
                                palette: p
                            )

                            if totals.dueInstallments > 0 {
                                Text("\(store.t("installments_due")): \(store.money(totals.dueInstallments))")
                                    .font(.vazirCaption)
                                    .foregroundColor(p.muted)
                                    .padding(.top, -4)
                            }

                            Rectangle()
                                .fill(p.divider)
                                .frame(height: 1)

                            HStack(spacing: 6) {
                                Text(store.t("balance"))
                                    .font(.vazir(13, weight: .bold))
                                    .foregroundColor(p.text)
                                Spacer(minLength: 4)
                                BiDiNumberText(
                                    store.money(totals.net),
                                    font: .vazir(13, weight: .bold),
                                    color: totals.net < 0 ? p.negative : p.positive
                                )
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        DonutChartView(
                            values: [
                                Double(max(0, totals.income)),
                                Double(max(0, totals.savingsWithdrawal)),
                                Double(max(0, totals.expense)),
                                Double(max(0, totals.totalInstallments))
                            ],
                            colors: [FlowColors.income, FlowColors.savingsWithdrawal, FlowColors.expense, FlowColors.installments],
                            size: 96,
                            strokeWidth: 12,
                            trackColor: p.track
                        )
                        .id("donut-\(report.label)-\(totals.income)-\(totals.savingsWithdrawal)-\(totals.expense)-\(totals.totalInstallments)")
                    }
                    .financeCard(skin: skin, padding: 16)
                    .staggeredAppear(index: 0)

                    // Overall Position Card
                    VStack(alignment: .leading, spacing: 0) {
                        Text(store.t("position"))
                            .font(.vazirRowTitle)
                            .foregroundColor(p.text)
                            .padding(.bottom, 6)

                        ForEach(Array(positionRows.enumerated()), id: \.offset) { _, row in
                            HStack(spacing: 8) {
                                Text(row.0)
                                    .font(.vazirSubheadline)
                                    .foregroundColor(p.textSecondary)
                                Spacer(minLength: 8)
                                BiDiNumberText(
                                    store.money(row.1),
                                    font: .vazir(12.5, weight: .semibold),
                                    color: p.text
                                )
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    .financeCard(skin: skin, padding: 16)
                    .staggeredAppear(index: 1)

                    // Expenses by category (always shown)
                    ReportCategoryCard(
                        title: store.t("expenses_by_cat"),
                        slices: report.expenseCategories,
                        periodKey: "exp-\(report.label)-\(totals.expense)",
                        skin: skin
                    )
                    .staggeredAppear(index: 2)

                    // Income by category (shown if non-empty)
                    if !report.incomeCategories.isEmpty {
                        ReportCategoryCard(
                            title: store.t("income_by_cat"),
                            slices: report.incomeCategories,
                            periodKey: "inc-\(report.label)-\(totals.income)",
                            skin: skin
                        )
                        .staggeredAppear(index: 3)
                    }

                    // Export Actions
                    HStack(spacing: 10) {
                        Button {
                            Haptics.light()
                            store.exportReportExcel()
                        } label: {
                            HStack(spacing: 8) {
                                AppIconView(name: "file", size: 17, strokeWidth: 1.8)
                                Text(store.t("export_excel"))
                            }
                        }
                        .financeSecondaryButton(skin: skin)

                        Button {
                            Haptics.light()
                            store.exportReportPDF()
                        } label: {
                            HStack(spacing: 8) {
                                AppIconView(name: "print", size: 17, strokeWidth: 1.8)
                                Text(store.t("export_pdf"))
                            }
                        }
                        .financeSecondaryButton(skin: skin)
                    }

                    Button {
                        Haptics.light()
                        store.exportReportHTML()
                    } label: {
                        Text(store.t("report_view"))
                            .font(.vazir(12.5, weight: .medium))
                            .foregroundColor(p.textSecondary)
                            .padding(.vertical, 6)
                            .padding(.horizontal, 12)
                    }
                    .buttonStyle(.plain)
                    .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
    }

    private func flowLegendRow(
        color: Color,
        label: String,
        amount: Int64,
        palette p: ThemePalette
    ) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text(label)
                .font(.vazirSubheadline)
                .foregroundColor(p.textSecondary)
                .lineLimit(1)
            Spacer(minLength: 4)
            BiDiNumberText(
                store.money(amount),
                font: .vazir(12.5, weight: .semibold),
                color: p.text
            )
        }
    }
}

// MARK: - Category Breakdown Card

private struct ReportCategoryCard: View {
    @EnvironmentObject var store: AppStore
    let title: String
    let slices: [CategorySlice]
    let periodKey: String
    let skin: AppSkin

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    var body: some View {
        let p = skin.palette
        let total = max(Int64(1), slices.reduce(Int64(0)) { $0 + $1.total })
        let maxVal = max(Int64(1), slices.map(\.total).max() ?? 1)

        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.vazirRowTitle)
                .foregroundColor(p.text)
                .padding(.bottom, slices.isEmpty ? 0 : 8)

            if slices.isEmpty {
                EmptyStateView(
                    text: store.t("nothing_period"),
                    skin: skin,
                    verticalPadding: 16
                )
            } else {
                ForEach(Array(slices.enumerated()), id: \.element.id) { index, slice in
                    let hex = slice.color.isEmpty ? "#BFC9CA" : slice.color
                    let barColor = Color(hex: hex)
                    let pctValue = Int((Double(slice.total) * 100.0 / Double(total)).rounded())
                    let frac = min(1.0, max(0.0, Double(slice.total) / Double(maxVal)))

                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(barColor)
                                .frame(width: 9, height: 9)

                            Text(slice.displayName(lang: store.lang))
                                .font(.vazirSubheadline)
                                .foregroundColor(p.text)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)

                            Text(store.pct(pctValue))
                                .font(.vazirCaption)
                                .foregroundColor(p.muted)
                                .fixedSize()

                            BiDiNumberText(
                                store.money(slice.total),
                                font: .vazir(12.5, weight: .semibold),
                                color: p.text
                            )
                        }

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                if skin.isSoft {
                                    SoftPressedBackground(palette: p, cornerRadius: 3, fillColor: p.track)
                                } else {
                                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                                        .fill(p.track)
                                }

                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .fill(barColor)
                                    .frame(width: geo.size.width * CGFloat(reduceMotion || appeared ? frac : 0))
                                    .animation(
                                        reduceMotion ? nil : .timingCurve(0.16, 0.84, 0.34, 1.0, duration: 0.8)
                                            .delay(0.12 + Double(index) * 0.05),
                                        value: appeared
                                    )
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                        }
                        .frame(height: 6)
                    }
                    .padding(.vertical, 5)
                }
            }
        }
        .financeCard(skin: skin, padding: 16)
        .onAppear {
            appeared = true
        }
        .onChange(of: periodKey) { _ in
            guard !reduceMotion else { return }
            appeared = false
            DispatchQueue.main.async {
                appeared = true
            }
        }
    }
}
