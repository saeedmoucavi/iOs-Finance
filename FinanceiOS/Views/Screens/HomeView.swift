import SwiftUI

public struct HomeView: View {
    @EnvironmentObject private var store: AppStore

    public init() {}

    public var body: some View {
        let _ = store.revision
        let skin = store.skin
        let p = skin.palette
        let summary = store.homeSummary()

        if store.arch != .classic {
            HomeArchitecturesView(summary: summary)
        } else {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 12) {
                    headerRow(summary: summary, skin: skin, palette: p)
                        .staggeredAppear(index: 0)

                    PendingSmsBannerView()
                        .staggeredAppear(index: 0)

                    if summary.needsBackupReminder {
                        backupReminderBanner(skin: skin, palette: p)
                            .staggeredAppear(index: 0)
                    }

                    if skin.isFreshLayout {
                        freshBalanceHero(summary: summary, skin: skin, palette: p)
                            .staggeredAppear(index: 1)
                    } else {
                        classicBalanceHero(summary: summary, skin: skin, palette: p)
                            .staggeredAppear(index: 1)
                    }

                    loanDebtStrip(summary: summary, skin: skin, palette: p)
                        .staggeredAppear(index: 2)

                    if skin.isFreshLayout {
                        freshExpensesCard(summary: summary, skin: skin, palette: p)
                            .staggeredAppear(index: 3)
                    } else {
                        classicExpensesCard(summary: summary, skin: skin, palette: p)
                            .staggeredAppear(index: 3)
                    }

                    upcomingInstallmentsCard(summary: summary, skin: skin, palette: p)
                        .staggeredAppear(index: 4)
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 120)
            }
        }
    }

    // MARK: - Header

    private func headerRow(summary: HomeSummary, skin: AppSkin, palette p: ThemePalette) -> some View {
        HStack(alignment: .bottom, spacing: 10) {
            VStack(alignment: .leading, spacing: 0) {
                Text(store.t("home_top"))
                    .font(.vazirHomeTop)
                    .foregroundColor(p.muted)
                    .lineLimit(1)
                Text(store.t("home_main"))
                    .font(.vazir(25, weight: skin.isBrutal ? .heavy : .bold))
                    .foregroundColor(p.text)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if skin.hasMonthStepper {
                HStack(spacing: 4) {
                    Button { Haptics.light(); store.shiftHomeMonth(by: -1) } label: {
                        AppIconView(name: store.lang.isRTL ? "chev_right" : "chev_left", size: 13, strokeWidth: 2)
                    }
                    .buttonStyle(.plain)
                    Text(store.monthYear(year: summary.today.year, month: summary.today.month))
                        .font(.vazir(12, weight: .semibold))
                        .foregroundColor(p.text)
                        .lineLimit(1)
                    Button { Haptics.light(); store.shiftHomeMonth(by: 1) } label: {
                        AppIconView(name: store.lang.isRTL ? "chev_left" : "chev_right", size: 13, strokeWidth: 2)
                    }
                    .buttonStyle(.plain)
                }
                .financeMonthChip(skin: skin)
            } else {
                Text(store.monthYear(year: summary.today.year, month: summary.today.month))
                    .financeMonthChip(skin: skin)
                    .lineLimit(1)
            }

            Button {
                Haptics.light()
                store.presentStyleSheet()
            } label: {
                AppIconView(name: "layers", size: 17, strokeWidth: 1.8)
            }
            .financeRingButton(skin: skin, size: 36)
            .accessibilityLabel(store.t("quick_style"))

            Button {
                Haptics.light()
                store.push(.loans)
            } label: {
                AppIconView(name: "bell", size: 18, strokeWidth: 1.8)
            }
            .financeRingButton(skin: skin, size: 36)
            .accessibilityLabel(store.t("nav_loans"))
        }
    }

    // MARK: - 14-Day Backup Reminder Banner

    private func backupReminderBanner(skin: AppSkin, palette p: ThemePalette) -> some View {
        Button {
            Haptics.light()
            store.exportBackup()
        } label: {
            HStack(spacing: 10) {
                TintedIconBadge(
                    icon: "upload",
                    background: p.goldBg,
                    tint: p.gold,
                    size: 32,
                    iconSize: 15,
                    skin: skin
                )

                Text(store.t("backup_remind"))
                    .font(.vazirSubheadline)
                    .foregroundColor(p.text)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)

                miniBadgeLabel(store.t("backup_send"), skin: skin, palette: p)
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 14)
            .financeCard(skin: skin, padding: 0)
        }
        .buttonStyle(.plain)
    }

    private func miniBadgeLabel(_ title: String, skin: AppSkin, palette p: ThemePalette) -> some View {
        let r: CGFloat = skin.isBrutal ? 10 : 15
        let shape = RoundedRectangle(cornerRadius: r, style: .continuous)
        return Text(title)
            .font(.vazir(12, weight: .semibold))
            .foregroundColor(p.accent)
            .padding(.vertical, 5)
            .padding(.horizontal, 12)
            .background {
                if skin.isSoft {
                    shape
                        .fill(p.card)
                        .shadow(color: p.softDarkShadow, radius: 4, x: 3, y: 3)
                        .shadow(color: p.softLightShadow, radius: 4, x: -3, y: -3)
                } else {
                    shape
                        .fill(skin.isGlass ? p.glassSoft : Color.clear)
                        .overlay(
                            shape.strokeBorder(
                                skin.isBrutal ? Color(hex: "#111111") : p.hairline,
                                lineWidth: skin.isBrutal ? 2 : 1
                            )
                        )
                }
            }
            .fixedSize()
    }

    // MARK: - Classic Balance Hero (Light & Dark)

    private func classicBalanceHero(summary: HomeSummary, skin: AppSkin, palette p: ThemePalette) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Circle()
                    .fill(FlowColors.carry)
                    .frame(width: 6, height: 6)

                Text(store.t("month_balance"))
                    .font(.vazirSubheadline)
                    .foregroundColor(p.heroMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    Haptics.light()
                    store.push(.reports)
                } label: {
                    AppIconView(name: "arrow_out", size: 17, strokeWidth: 1.8)
                }
                .financeRingButton(skin: skin, size: 36, onDark: true)
                .accessibilityLabel(store.t("reports"))
            }

            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    AnimatedCounterText(
                        value: summary.balance,
                        unit: store.unit,
                        lang: store.lang,
                        faDigits: store.faDigits,
                        font: .vazirHero,
                        color: p.heroInk
                    )

                    Text(store.unit.label(lang: store.lang))
                        .font(.vazirSubheadline)
                        .foregroundColor(p.heroMuted)
                        .padding(.bottom, 10)

                    VStack(spacing: 6) {
                        legendRow(
                            color: FlowColors.carry,
                            label: store.t("from_last_month"),
                            value: store.money(summary.carry),
                            palette: p
                        )
                        legendRow(
                            color: FlowColors.income,
                            label: store.t("income"),
                            value: store.money(summary.totals.income),
                            palette: p
                        )
                        legendRow(
                            color: FlowColors.savingsWithdrawal,
                            label: store.t("savings_withdrawal"),
                            value: store.money(summary.totals.savingsWithdrawal),
                            palette: p
                        )
                        legendRow(
                            color: FlowColors.expense,
                            label: store.t("expenses"),
                            value: store.money(summary.totals.expense),
                            palette: p
                        )
                        legendRow(
                            color: FlowColors.installments,
                            label: store.t("installments"),
                            value: store.money(summary.totals.installments),
                            palette: p
                        )
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                DonutChartView(
                    values: [
                        Double(summary.totals.income),
                        Double(summary.totals.savingsWithdrawal),
                        Double(summary.totals.expense),
                        Double(summary.totals.installments)
                    ],
                    colors: [
                        FlowColors.income,
                        FlowColors.savingsWithdrawal,
                        FlowColors.expense,
                        FlowColors.installments
                    ],
                    size: 118,
                    strokeWidth: 14,
                    trackColor: p.heroTint,
                    centerLabel: store.t("this_month"),
                    centerColor: p.heroMuted
                )
            }
        }
        .financeHeroCard(skin: skin, padding: 18)
    }

    private func legendRow(color: Color, label: String, value: String, palette p: ThemePalette) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text(label)
                .font(.vazir(11.5))
                .foregroundColor(p.heroInk)
                .lineLimit(1)
            Spacer(minLength: 4)
            BiDiNumberText(value, font: .vazir(11.5, weight: .semibold), color: p.heroInk)
        }
    }

    // MARK: - Fresh Balance Hero (Glass, Brutal, Soft)

    private func freshBalanceHero(summary: HomeSummary, skin: AppSkin, palette p: ThemePalette) -> some View {
        let columns = [
            GridItem(.flexible(), spacing: 8),
            GridItem(.flexible(), spacing: 8)
        ]

        return Button {
            Haptics.light()
            store.push(.reports)
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Text(store.t("month_balance"))
                        .font(.vazirSubheadline)
                        .foregroundColor(p.heroMuted)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    sinceBadge(skin: skin, palette: p)
                }

                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(store.unit.label(lang: store.lang))
                        .font(.vazir(13))
                        .foregroundColor(p.heroMuted)
                        .fixedSize()

                    Spacer(minLength: 6)

                    AnimatedCounterText(
                        value: summary.balance,
                        unit: store.unit,
                        lang: store.lang,
                        faDigits: store.faDigits,
                        font: .vazirHeroFresh,
                        color: p.heroInk
                    )
                }

                LazyVGrid(columns: columns, spacing: 8) {
                    freshSubTile(
                        title: store.t("from_last_month"),
                        value: store.money(summary.carry),
                        valueColor: p.heroInk,
                        skin: skin,
                        palette: p
                    )
                    freshSubTile(
                        title: store.t("income"),
                        value: store.money(summary.totals.income),
                        valueColor: p.positive,
                        skin: skin,
                        palette: p
                    )
                    freshSubTile(
                        title: store.t("expenses"),
                        value: store.money(summary.totals.expense),
                        valueColor: p.negative,
                        skin: skin,
                        palette: p
                    )
                    freshSubTile(
                        title: store.t("installments"),
                        value: store.money(summary.totals.installments),
                        valueColor: p.gold,
                        skin: skin,
                        palette: p
                    )
                }

                HStack {
                    Text(store.t("savings_withdrawal"))
                        .font(.vazirCaption)
                        .foregroundColor(p.heroMuted)
                    Spacer()
                    BiDiNumberText(
                        store.money(summary.totals.savingsWithdrawal),
                        font: .vazir(15, weight: .semibold),
                        color: FlowColors.savingsWithdrawal
                    )
                }
                .frame(maxWidth: .infinity)
                .financeHeroSubTile(skin: skin)
            }
            .financeHeroCard(skin: skin, padding: 18)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func sinceBadge(skin: AppSkin, palette p: ThemePalette) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        Text(store.t("balance_since"))
            .font(.vazir(11.5))
            .foregroundColor(skin.isBrutal ? Color(hex: "#FFD43B") : p.heroInk)
            .lineLimit(1)
            .padding(.vertical, 4)
            .padding(.horizontal, 10)
            .background {
                if skin.isBrutal {
                    shape
                        .fill(Color(hex: "#111111"))
                        .overlay(shape.strokeBorder(Color(hex: "#111111"), lineWidth: 1))
                } else if skin.isSoft {
                    SoftPressedBackground(palette: p, cornerRadius: 12, fillColor: p.background)
                } else {
                    shape
                        .fill(p.heroTint)
                        .overlay(shape.strokeBorder(p.heroLine, lineWidth: 1))
                }
            }
    }

    private func freshSubTile(
        title: String,
        value: String,
        valueColor: Color,
        skin: AppSkin,
        palette p: ThemePalette
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.vazirCaption)
                .foregroundColor(p.heroMuted)
                .lineLimit(1)
            BiDiNumberText(value, font: .vazir(15, weight: .semibold), color: valueColor)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .financeHeroSubTile(skin: skin)
    }

    // MARK: - Loan Debt Strip

    private func loanDebtStrip(summary: HomeSummary, skin: AppSkin, palette p: ThemePalette) -> some View {
        let lt = summary.loanTotals
        return Button {
            Haptics.light()
            store.push(.loans)
        } label: {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.t("loan_debt"))
                        .font(.vazir(11.5))
                        .foregroundColor(p.stripMuted)
                        .lineLimit(1)
                    BiDiNumberText(
                        store.compact(lt.remaining),
                        font: .vazir(17, weight: .semibold),
                        color: p.stripInk
                    )
                }

                VStack(alignment: .leading, spacing: 5) {
                    if lt.totalCount == 0 {
                        Text(store.t("no_loans"))
                            .font(.vazir(11.5))
                            .foregroundColor(p.stripMuted)
                            .lineLimit(1)
                    } else {
                        Text(store.t("paid_of", store.num(lt.doneCount), store.num(lt.totalCount)))
                            .font(.vazirMicro)
                            .foregroundColor(p.stripMuted)
                            .lineLimit(1)
                        ProgressPillView(
                            fraction: lt.progress,
                            onDark: true,
                            skin: skin,
                            lang: store.lang,
                            faDigits: store.faDigits
                        )
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .financeLoanStrip(skin: skin, isRTL: store.lang.isRTL)
        }
        .buttonStyle(.plain)
    }

    // MARK: - This Month's Expenses Card

    @ViewBuilder
    private func expenseComparisonLabel(summary: HomeSummary, palette p: ThemePalette) -> some View {
        if let diff = summary.expenseDeltaPercent {
            let text = diff <= 0
                ? store.t("less_than", store.pct(-diff), summary.previousMonthName)
                : store.t("more_than", store.pct(diff), summary.previousMonthName)
            Text(text)
                .font(.vazirMicro)
                .foregroundColor(diff <= 0 ? p.positive : p.negative)
                .lineLimit(1)
        }
    }

    private func classicExpensesCard(summary: HomeSummary, skin: AppSkin, palette p: ThemePalette) -> some View {
        Button {
            Haptics.light()
            store.push(.reports)
        } label: {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 10) {
                    TintedIconBadge(
                        icon: "down",
                        background: p.negativeBg,
                        tint: p.negative,
                        size: 34,
                        iconSize: 15,
                        skin: skin
                    )

                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.t("month_expenses"))
                            .font(.vazir(13.5, weight: .bold))
                            .foregroundColor(p.text)
                            .lineLimit(1)
                        Text(store.t("by_category"))
                            .font(.vazirCaption)
                            .foregroundColor(p.muted)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .trailing, spacing: 2) {
                        BiDiNumberText(
                            store.money(summary.totals.expense),
                            font: .vazir(20, weight: .bold),
                            color: p.negative
                        )
                        expenseComparisonLabel(summary: summary, palette: p)
                    }
                }

                if summary.topExpenseSlices.isEmpty {
                    EmptyStateView(text: store.t("no_expenses"), skin: skin)
                } else {
                    CategoryBarsView(
                        slices: summary.topExpenseSlices,
                        total: summary.totals.expense,
                        skin: skin,
                        lang: store.lang,
                        faDigits: store.faDigits
                    )
                }
            }
            .financeCard(skin: skin, padding: 16)
        }
        .buttonStyle(.plain)
    }

    private func freshExpensesCard(summary: HomeSummary, skin: AppSkin, palette p: ThemePalette) -> some View {
        Button {
            Haptics.light()
            store.push(.reports)
        } label: {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 10) {
                    Text(store.t("month_expenses"))
                        .font(.vazir(14.5, weight: .bold))
                        .foregroundColor(p.text)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .trailing, spacing: 2) {
                        BiDiNumberText(
                            store.money(summary.totals.expense),
                            font: .vazir(17, weight: .bold),
                            color: p.negative
                        )
                        expenseComparisonLabel(summary: summary, palette: p)
                    }
                }

                if summary.topExpenseSlices.isEmpty {
                    EmptyStateView(text: store.t("no_expenses"), skin: skin)
                } else {
                    StackedBarView(
                        slices: summary.topExpenseSlices,
                        total: summary.totals.expense,
                        skin: skin,
                        lang: store.lang,
                        faDigits: store.faDigits
                    )
                }
            }
            .financeCard(skin: skin, padding: 16)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Upcoming Installments Card

    private func upcomingInstallmentsCard(summary: HomeSummary, skin: AppSkin, palette p: ThemePalette) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(store.t("upcoming"))
                    .font(.vazir(13.5, weight: .bold))
                    .foregroundColor(p.text)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    Haptics.light()
                    store.push(.loans)
                } label: {
                    Text(store.t("all"))
                        .font(.vazirFootnote)
                        .foregroundColor(p.textSecondary)
                        .padding(.vertical, 4)
                        .padding(.horizontal, 8)
                }
                .buttonStyle(.plain)
            }

            if summary.upcomingInstallments.isEmpty {
                EmptyStateView(text: store.t("no_upcoming"), skin: skin)
            } else {
                VStack(spacing: 0) {
                    ForEach(summary.upcomingInstallments) { item in
                        upcomingRow(item: item, skin: skin, palette: p)
                    }
                }
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .financeCard(skin: skin, padding: 0)
    }

    private func upcomingRow(item: UpcomingInstallment, skin: AppSkin, palette p: ThemePalette) -> some View {
        let status: String = {
            if item.isOverdue {
                return store.t("days_late", store.num(-item.daysUntilDue))
            } else if item.isDueToday {
                return store.t("due_today")
            } else {
                return store.t("days_left", store.num(item.daysUntilDue))
            }
        }()

        return Button {
            Haptics.light()
            store.presentPayInstallment(id: item.id)
        } label: {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                    .fill(LoanOrbs.color(for: item.loanId, isDark: skin.isDark))
                    .frame(width: 18, height: 18)

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.lender)
                        .font(.vazir(13, weight: .semibold))
                        .foregroundColor(p.text)
                        .lineLimit(1)

                    Text("\(store.t("inst_n", store.num(item.seq))) · \(status)")
                        .font(.vazirCaption)
                        .foregroundColor(item.isOverdue ? p.negative : p.muted)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                BiDiNumberText(
                    store.money(item.remaining),
                    font: .vazir(13, weight: .bold),
                    color: p.text
                )
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
