import SwiftUI

// MARK: - Shared Pending Bank SMS Banner

/// Compact golden banner shown at the top of Home & Transactions whenever incomplete SMS
/// withdrawal transactions are waiting for the user to pick a category.
public struct PendingSmsBannerView: View {
    @EnvironmentObject private var store: AppStore

    public init() {}

    public var body: some View {
        let count = store.pendingSmsCount()
        if count > 0 {
            let skin = store.skin
            let p = skin.palette
            Button {
                Haptics.light()
                store.openPendingSmsQueue()
            } label: {
                HStack(spacing: 10) {
                    TintedIconBadge(
                        icon: "phone",
                        background: p.goldBg,
                        tint: p.gold,
                        size: 32,
                        iconSize: 15,
                        skin: skin
                    )

                    Text(store.t("sms_pending_banner", store.num(count)))
                        .font(.vazir(12.5, weight: .medium))
                        .foregroundColor(p.text)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Text(store.t("sms_complete_btn"))
                        .font(.vazir(12, weight: .semibold))
                        .foregroundColor(p.gold)
                        .padding(.vertical, 5)
                        .padding(.horizontal, 12)
                        .overlay(
                            RoundedRectangle(cornerRadius: skin.isBrutal ? 10 : 15, style: .continuous)
                                .strokeBorder(p.gold.opacity(0.75), lineWidth: skin.isBrutal ? 2 : 1)
                        )
                        .fixedSize()
                }
                .padding(.vertical, 12)
                .padding(.horizontal, 14)
                .financeCard(skin: skin, padding: 0)
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - 7 Switchable Home UI Architectures (#33, #39, #41, #44, #45, #49, #52)

public struct HomeArchitecturesView: View {
    public let summary: HomeSummary
    @EnvironmentObject private var store: AppStore
    @State private var pendingDeleteSw: SavingsWithdrawal? = nil

    public init(summary: HomeSummary) {
        self.summary = summary
    }

    public var body: some View {
        let _ = store.revision
        Group {
            switch store.arch {
            case .bentoLaunchpad:
                bentoLaunchpadBody
            case .appleWalletStack:
                walletStackBody
            case .chronicleStream:
                chronicleBody
            case .activityRings:
                activityRingsBody
            case .treemapMosaic:
                treemapMosaicBody
            case .envelopeBuckets:
                envelopeBucketsBody
            case .pulseComparator:
                pulseComparatorBody
            case .classic:
                EmptyView()
            }
        }
        .alert(
            store.t("delete_sw_q"),
            isPresented: Binding(
                get: { pendingDeleteSw != nil },
                set: { if !$0 { pendingDeleteSw = nil } }
            )
        ) {
            Button(store.t("delete"), role: .destructive) {
                if let sw = pendingDeleteSw {
                    Haptics.warning()
                    store.deleteSavingsWithdrawal(id: sw.id)
                }
                pendingDeleteSw = nil
            }
            Button(store.t("cancel"), role: .cancel) {
                pendingDeleteSw = nil
            }
        }
    }

    private func archHeader(title: String, subtitle: String? = nil) -> some View {
        let skin = store.skin
        let p = skin.palette
        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.vazirCaption)
                        .foregroundColor(p.muted)
                        .lineLimit(1)
                }
                Text(title)
                    .font(.vazir(22, weight: .bold))
                    .foregroundColor(p.text)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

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
                AppIconView(name: "bell", size: 17, strokeWidth: 1.8)
            }
            .financeRingButton(skin: skin, size: 36)
            .accessibilityLabel(store.t("nav_loans"))
        }
    }

    // MARK: - #45 Spatial 6-Window Bento Launchpad (Default)

    private var bentoLaunchpadBody: some View {
        let skin = store.skin
        let p = skin.palette
        let todayISO = JalaliCalendar.todayISO()
        let wdIdx = JalaliCalendar.weekdaySatFirst(todayISO)
        let wdName = store.lang.isFa
            ? JalaliCalendar.weekdaysFa[wdIdx]
            : JalaliCalendar.weekdaysEn[wdIdx]
        let liveDateText = store.lang.isFa
            ? "\(wdName) \(store.dateLong(todayISO))"
            : "\(wdName), \(store.dateLong(todayISO))"

        let assetsTotal = store.assetsTotal()
        let topAssets = Array(store.assets().prefix(3))
        let assetsChip: String = topAssets.isEmpty
            ? store.t("no_assets")
            : topAssets.map { a in
                if let key = a.marketKey, let meta = MarketService.item(for: key) {
                    return meta.displayName(lang: store.lang)
                }
                return a.name
            }.joined(separator: " · ")

        let debtTot = store.debtTotals()
        let netDebt = debtTot.net
        let openDebtsCount = store.debts(direction: .receivable).filter { !$0.isSettled }.count
            + store.debts(direction: .payable).filter { !$0.isSettled }.count
        let debtVal = netDebt > 0 ? "+\(store.compact(netDebt))" : store.compact(netDebt)
        let debtSub = netDebt > 0
            ? store.t("bento_net_in_favor")
            : (netDebt < 0 ? store.t("bento_net_owed") : store.t("bento_settled"))
        let lt = summary.loanTotals

        return ScrollView(showsIndicators: false) {
            VStack(spacing: 12) {
                archHeader(title: store.t("app_title"))

                PendingSmsBannerView()

                // 1. Live Date Window -> Loan Plan
                Button {
                    Haptics.light()
                    store.push(.loanPlan)
                } label: {
                    Text(liveDateText)
                        .font(.vazir(15, weight: .bold))
                        .foregroundColor(p.text)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .padding(.horizontal, 14)
                        .financeCard(skin: skin, padding: 0)
                }
                .buttonStyle(.plain)

                // 2. Account Balance Window (with Income, Savings Withdrawal, Expenses)
                Button {
                    Haptics.light()
                    store.push(.reports)
                } label: {
                    HStack(alignment: .center, spacing: 12) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(store.t("account_balance"))
                                .font(.vazir(13, weight: .bold))
                                .foregroundColor(p.text)

                            bentoFlowRow(color: p.positive, label: store.t("income"), value: store.money(summary.totals.income), valueColor: p.positive, palette: p)
                            bentoFlowRow(color: FlowColors.savingsWithdrawal, label: store.t("savings_withdrawal"), value: store.money(summary.totals.savingsWithdrawal), valueColor: FlowColors.savingsWithdrawal, palette: p)
                            bentoFlowRow(color: p.negative, label: store.t("expenses"), value: store.money(summary.totals.expense), valueColor: p.negative, palette: p)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        VStack(alignment: .trailing, spacing: 3) {
                            AnimatedCounterText(
                                value: summary.balance,
                                unit: store.unit,
                                lang: store.lang,
                                faDigits: store.faDigits,
                                font: .vazir(23, weight: .bold),
                                color: p.text
                            )
                            Text(store.unit.label(lang: store.lang))
                                .font(.vazirCaption)
                                .foregroundColor(p.muted)
                        }
                    }
                    .financeCard(skin: skin, padding: 15)
                }
                .buttonStyle(.plain)

                // 3. Expense Mosaic Window
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(store.t("bento_recent"))
                            .font(.vazir(12.5, weight: .bold))
                            .foregroundColor(p.text)
                        Spacer()
                        Text(store.t("bento_cat_share"))
                            .font(.vazirMicro)
                            .foregroundColor(p.muted)
                    }
                    bentoMosaicContent(slices: summary.topExpenseSlices, totalExpense: summary.totals.expense, palette: p)
                }
                .financeCard(skin: skin, padding: 14)

                // 4. Loan Progress Window
                Button {
                    Haptics.light()
                    store.push(.loans)
                } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .center, spacing: 10) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(store.t("loan_debt"))
                                    .font(.vazir(13, weight: .bold))
                                    .foregroundColor(p.text)
                                Text(lt.totalCount == 0
                                     ? store.t("no_loans")
                                     : store.t("paid_of", store.num(lt.doneCount), store.num(lt.totalCount)))
                                    .font(.vazirCaption)
                                    .foregroundColor(p.muted)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            BiDiNumberText(
                                store.compact(lt.remaining),
                                font: .vazir(18, weight: .bold),
                                color: p.text
                            )
                        }
                        ProgressPillView(
                            fraction: lt.progress,
                            onDark: true,
                            skin: skin,
                            lang: store.lang,
                            faDigits: store.faDigits
                        )
                    }
                    .financeCard(skin: skin, padding: 14)
                }
                .buttonStyle(.plain)

                // 5 & 6. Assets + Net Debts Twin Bento Tiles
                HStack(spacing: 10) {
                    Button {
                        Haptics.light()
                        store.selectTab(.assets)
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(store.t("bento_assets_title"))
                                    .font(.vazir(11.5))
                                    .foregroundColor(p.muted)
                                    .lineLimit(1)
                                Spacer()
                                AppIconView(name: "safe", size: 14, strokeWidth: 1.8, color: p.muted)
                            }
                            BiDiNumberText(store.compact(assetsTotal), font: .vazir(19, weight: .bold), color: p.gold)
                            Text(assetsChip)
                                .font(.vazirMicro)
                                .foregroundColor(p.textSecondary)
                                .lineLimit(1)
                                .padding(.vertical, 3)
                                .padding(.horizontal, 8)
                                .background(Capsule().fill(p.field))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .financeCard(skin: skin, padding: 14)
                    }
                    .buttonStyle(.plain)

                    Button {
                        Haptics.light()
                        store.push(.debts)
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(store.t("bento_debts_title"))
                                    .font(.vazir(11.5))
                                    .foregroundColor(p.muted)
                                    .lineLimit(1)
                                Spacer()
                                Text(store.t("tx_count_short", store.num(openDebtsCount)))
                                    .font(.vazirMicro)
                                    .foregroundColor(p.muted)
                            }
                            BiDiNumberText(debtVal, font: .vazir(19, weight: .bold), color: netDebt >= 0 ? p.positive : p.negative)
                            Text(debtSub)
                                .font(.vazirMicro)
                                .foregroundColor(p.textSecondary)
                                .lineLimit(1)
                                .padding(.vertical, 3)
                                .padding(.horizontal, 8)
                                .background(Capsule().fill(p.field))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .financeCard(skin: skin, padding: 14)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 120)
        }
    }

    private func bentoFlowRow(
        color: Color,
        label: String,
        value: String,
        valueColor: Color,
        palette p: ThemePalette
    ) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text("\(label):")
                .font(.vazir(11.5))
                .foregroundColor(p.muted)
                .lineLimit(1)
            BiDiNumberText(value, font: .vazir(11.5, weight: .bold), color: valueColor)
        }
    }

    @ViewBuilder
    private func bentoMosaicContent(slices: [CategorySlice], totalExpense: Int64, palette p: ThemePalette) -> some View {
        if slices.isEmpty || totalExpense <= 0 {
            EmptyStateView(text: store.t("no_expenses"), skin: store.skin, verticalPadding: 14)
        } else {
            let gradients: [LinearGradient] = [
                LinearGradient(colors: [Color(hex: "#F43F5E", alpha: 0.78), Color(hex: "#BE123C", alpha: 0.58)], startPoint: .topLeading, endPoint: .bottomTrailing),
                LinearGradient(colors: [Color(hex: "#2563EB", alpha: 0.78), Color(hex: "#0EA5E9", alpha: 0.58)], startPoint: .topLeading, endPoint: .bottomTrailing),
                LinearGradient(colors: [Color(hex: "#059669", alpha: 0.78), Color(hex: "#10B981", alpha: 0.58)], startPoint: .topLeading, endPoint: .bottomTrailing),
                LinearGradient(colors: [Color(hex: "#7C3AED", alpha: 0.78), Color(hex: "#A855F7", alpha: 0.58)], startPoint: .topLeading, endPoint: .bottomTrailing),
                LinearGradient(colors: [Color(hex: "#D97706", alpha: 0.78), Color(hex: "#F59E0B", alpha: 0.58)], startPoint: .topLeading, endPoint: .bottomTrailing)
            ]
            let columns = [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)]
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(Array(slices.prefix(4).enumerated()), id: \.element.id) { idx, slice in
                    let pctVal = Int((Double(slice.total) * 100.0 / Double(max(Int64(1), totalExpense))).rounded())
                    Button {
                        Haptics.light()
                        if let cid = slice.categoryId, cid > 0 {
                            store.openCategoryInTransactions(categoryId: cid)
                        } else {
                            store.push(.reports)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(slice.displayName(lang: store.lang))
                                .font(.vazir(12, weight: .bold))
                                .foregroundColor(.white)
                                .lineLimit(1)
                            HStack {
                                BiDiNumberText(store.compact(slice.total), font: .vazir(11.5, weight: .semibold), color: .white.opacity(0.92))
                                Spacer()
                                Text(store.pct(pctVal))
                                    .font(.vazirMicro)
                                    .foregroundColor(.white.opacity(0.85))
                            }
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(gradients[idx % gradients.count])
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - #33 Crystal Wallet Stack

    private var walletStackBody: some View {
        let skin = store.skin
        let p = skin.palette
        let (ms, me) = JalaliCalendar.monthRange(year: summary.today.year, month: summary.today.month)
        let assetsList = store.assets()
        let assetsTotal = store.assetsTotal()
        let lt = summary.loanTotals
        let front = max(0, min(2, store.archWalletFront))

        return ScrollView(showsIndicators: false) {
            VStack(spacing: 12) {
                HStack(spacing: 8) {
                    SegmentedBar(
                        options: [(0, store.t("wallet_tab_main")), (1, store.t("wallet_tab_tools"))],
                        selection: $store.archWalletTab,
                        skin: skin
                    )
                    Button {
                        Haptics.light()
                        store.presentStyleSheet()
                    } label: {
                        AppIconView(name: "layers", size: 17, strokeWidth: 1.8)
                    }
                    .financeRingButton(skin: skin, size: 36)
                }

                PendingSmsBannerView()

                if store.archWalletTab == 1 {
                    let toolCols = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]
                    LazyVGrid(columns: toolCols, spacing: 8) {
                        walletToolTile("receipt", store.t("nav_tx"), skin: skin, p: p) { store.selectTab(.tx) }
                        walletToolTile("safe", store.t("nav_assets"), skin: skin, p: p) { store.selectTab(.assets) }
                        walletToolTile("bank", store.t("nav_loans"), skin: skin, p: p) { store.push(.loans) }
                        walletToolTile("swap", store.t("debts"), skin: skin, p: p) { store.push(.debts) }
                        walletToolTile("chart", store.t("reports"), skin: skin, p: p) { store.push(.reports) }
                        walletToolTile("calendar", store.t("calendar"), skin: skin, p: p) { store.exportCalendarICS() }
                        walletToolTile("share", store.t("backup_send"), skin: skin, p: p) { store.exportBackup() }
                        walletToolTile("moon", store.t("settings"), skin: skin, p: p) { store.push(.settings) }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text(store.monthYear(year: summary.today.year, month: summary.today.month))
                            .font(.vazir(13.5, weight: .bold))
                            .foregroundColor(p.text)
                        walletSummaryRow(store.t("income"), store.money(summary.totals.income, signed: true), p.positive, p)
                        walletSummaryRow(store.t("savings_withdrawal"), store.money(summary.totals.savingsWithdrawal, signed: true), FlowColors.savingsWithdrawal, p)
                        walletSummaryRow(store.t("expenses"), store.money(-summary.totals.expense), p.negative, p)
                        walletSummaryRow(store.t("installments"), store.money(summary.totals.installments), p.gold, p)
                        Rectangle().fill(p.divider).frame(height: 1)
                        walletSummaryRow(store.t("month_balance"), store.money(summary.balance, withUnit: true), p.text, p, bold: true)
                    }
                    .financeCard(skin: skin, padding: 14)
                } else {
                    let passes: [(title: String, badge: String, val: String, sub: String, grad: [Color])] = [
                        (store.t("month_balance"), store.monthYear(year: summary.today.year, month: summary.today.month), store.money(summary.balance), "\(store.t("balance_since")) · \(store.unit.label(lang: store.lang))", [Color(hex: "#0284C7"), Color(hex: "#1E3A8A")]),
                        (store.t("my_assets"), store.t("tx_count_short", store.num(assetsList.count)), store.money(assetsTotal), "\(store.t("nav_assets")) · \(store.unit.label(lang: store.lang))", [Color(hex: "#059669"), Color(hex: "#065F46")]),
                        (store.t("loan_debt"), lt.totalCount > 0 ? store.t("x_of_y", store.num(lt.doneCount), store.num(lt.totalCount)) : store.t("no_loans"), store.money(lt.remaining), "\(store.t("upcoming")) · \(store.unit.label(lang: store.lang))", [Color(hex: "#7C3AED"), Color(hex: "#4C1D95")])
                    ]
                    let order = [0, 1, 2].filter { $0 != front } + [front]

                    ZStack(alignment: .top) {
                        ForEach(Array(order.enumerated()), id: \.element) { depth, idx in
                            let pass = passes[idx]
                            let scale = depth == 0 ? 0.92 : (depth == 1 ? 0.96 : 1.0)
                            Button {
                                Haptics.selection()
                                withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                                    store.archWalletFront = idx
                                }
                            } label: {
                                VStack(alignment: .leading, spacing: 14) {
                                    HStack {
                                        Text(pass.title).font(.vazir(13, weight: .bold)).foregroundColor(.white)
                                        Spacer()
                                        Text(pass.badge).font(.vazirMicro).foregroundColor(.white.opacity(0.9))
                                            .padding(.vertical, 3).padding(.horizontal, 8)
                                            .background(Capsule().fill(Color.white.opacity(0.18)))
                                    }
                                    VStack(alignment: .leading, spacing: 2) {
                                        BiDiNumberText(pass.val, font: .vazir(24, weight: .bold), color: .white)
                                        Text(pass.sub).font(.vazirCaption).foregroundColor(.white.opacity(0.85))
                                    }
                                }
                                .padding(16)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(
                                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                                        .fill(LinearGradient(colors: pass.grad, startPoint: .topLeading, endPoint: .bottomTrailing))
                                        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Color.white.opacity(0.28), lineWidth: 1))
                                )
                                .shadow(color: .black.opacity(0.24), radius: 14, x: 0, y: 8)
                            }
                            .buttonStyle(.plain)
                            .scaleEffect(scale)
                            .offset(y: CGFloat(depth) * 40)
                            .zIndex(Double(depth))
                        }
                    }
                    .frame(height: 215, alignment: .top)

                    HStack(spacing: 12) {
                        walletOrb("minus", store.t("expense"), prominent: true, skin: skin, p: p) { store.presentAddTransaction(mode: 0) }
                        walletOrb("plus", store.t("income"), prominent: false, skin: skin, p: p) { store.presentAddTransaction(mode: 1) }
                        walletOrb("safe", store.t("nav_assets"), prominent: false, skin: skin, p: p) { store.selectTab(.assets) }
                        walletOrb("bank", store.t("pay_inst"), prominent: false, skin: skin, p: p) { store.presentAddTransaction(mode: 2) }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(passes[front].title).font(.vazir(13.5, weight: .bold)).foregroundColor(p.text)
                                Text(store.t("wallet_tap_hint")).font(.vazirMicro).foregroundColor(p.muted)
                            }
                            Spacer()
                            Button(store.t("wallet_open_section")) {
                                Haptics.light()
                                if front == 0 { store.selectTab(.tx) }
                                else if front == 1 { store.selectTab(.assets) }
                                else { store.push(.loans) }
                            }
                            .financeMiniButton(skin: skin)
                        }
                        walletFrontDetail(front: front, ms: ms, me: me, assetsList: assetsList, skin: skin, p: p)
                    }
                    .financeCard(skin: skin, padding: 14)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 44)
        }
    }

    private func walletToolTile(_ icon: String, _ label: String, skin: AppSkin, p: ThemePalette, action: @escaping () -> Void) -> some View {
        Button { Haptics.light(); action() } label: {
            HStack(spacing: 9) {
                TintedIconBadge(icon: icon, background: p.field, tint: p.accent, size: 32, iconSize: 15, skin: skin)
                Text(label).font(.vazir(12.5, weight: .semibold)).foregroundColor(p.text).lineLimit(1)
                Spacer(minLength: 0)
            }
            .financeCard(skin: skin, padding: 12)
        }
        .buttonStyle(.plain)
    }

    private func walletSummaryRow(_ label: String, _ value: String, _ color: Color, _ p: ThemePalette, bold: Bool = false) -> some View {
        HStack {
            Text(label).font(.vazir(13, weight: bold ? .bold : .regular)).foregroundColor(bold ? p.text : p.muted)
            Spacer()
            BiDiNumberText(value, font: .vazir(bold ? 15 : 13, weight: .bold), color: color)
        }
    }

    private func walletOrb(_ icon: String, _ label: String, prominent: Bool, skin: AppSkin, p: ThemePalette, action: @escaping () -> Void) -> some View {
        Button { Haptics.light(); action() } label: {
            VStack(spacing: 5) {
                Circle()
                    .fill(prominent ? p.accent : p.field)
                    .frame(width: 48, height: 48)
                    .overlay(AppIconView(name: icon, size: 20, strokeWidth: 2.0, color: prominent ? p.onAccent : p.text))
                Text(label).font(.vazirMicro).foregroundColor(p.textSecondary).lineLimit(1)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func walletFrontDetail(front: Int, ms: String, me: String, assetsList: [Asset], skin: AppSkin, p: ThemePalette) -> some View {
        if front == 0 {
            let txs = store.db.transactions(start: ms, end: me).map { TransactionFeedItem.tx($0) }
            let sws = store.savingsWithdrawals(start: ms, end: me).map { TransactionFeedItem.savingsWithdrawal($0) }
            let merged = (txs + sws).sorted { $0.date == $1.date ? $0.id > $1.id : $0.date > $1.date }.prefix(5)
            if merged.isEmpty {
                EmptyStateView(text: store.t("no_tx"), skin: skin, verticalPadding: 12)
            } else {
                ForEach(Array(merged)) { item in
                    switch item {
                    case .tx(let tx):
                        let isInc = tx.kind == .income
                        Button {
                            store.presentAddTransaction(mode: isInc ? 1 : 0, editing: tx)
                        } label: {
                            HStack(spacing: 10) {
                                TintedIconBadge(icon: AppIcons.forCategory(nameFa: tx.categoryNameFa ?? "", nameEn: tx.categoryNameEn ?? "", kind: tx.kind), background: isInc ? p.positiveBg : p.negativeBg, tint: isInc ? p.positive : p.negative, size: 32, iconSize: 15, skin: skin)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(tx.note.isEmpty ? (tx.categoryDisplayName(lang: store.lang).isEmpty ? store.t(tx.kind.rawValue) : tx.categoryDisplayName(lang: store.lang)) : tx.note)
                                        .font(.vazir(13, weight: .semibold)).foregroundColor(p.text).lineLimit(1)
                                    Text(store.dayMonth(tx.date)).font(.vazirCaption).foregroundColor(p.muted)
                                }
                                Spacer()
                                BiDiNumberText(store.money(isInc ? tx.amount : -tx.amount, signed: true), font: .vazir(13, weight: .bold), color: isInc ? p.positive : p.negative)
                            }
                            .padding(.vertical, 5)
                        }
                        .buttonStyle(.plain)
                    case .savingsWithdrawal(let sw):
                        Button {
                            pendingDeleteSw = sw
                        } label: {
                            HStack(spacing: 10) {
                                TintedIconBadge(icon: "swap", background: FlowColors.savingsWithdrawal.opacity(skin.isDark ? 0.22 : 0.16), tint: FlowColors.savingsWithdrawal, size: 32, iconSize: 15, skin: skin)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(store.t("savings_withdrawal")).font(.vazir(13, weight: .semibold)).foregroundColor(p.text).lineLimit(1)
                                    Text("\(store.dayMonth(sw.date))\(sw.note.isEmpty ? "" : " · \(sw.note)")").font(.vazirCaption).foregroundColor(p.muted).lineLimit(1)
                                }
                                Spacer()
                                BiDiNumberText(store.money(sw.amount, signed: true), font: .vazir(13, weight: .bold), color: FlowColors.savingsWithdrawal)
                            }
                            .padding(.vertical, 5)
                        }
                        .buttonStyle(.plain)
                    case .installment:
                        EmptyView()
                    }
                }
            }
        } else if front == 1 {
            if assetsList.isEmpty {
                EmptyStateView(text: store.t("no_assets"), skin: skin, verticalPadding: 12)
            } else {
                ForEach(assetsList.prefix(4)) { a in
                    let meta = a.marketKey.flatMap { MarketService.item(for: $0) }
                    let grpKind = meta?.group.assetKind ?? a.kind
                    Button { store.selectTab(.assets) } label: {
                        HStack(spacing: 10) {
                            TintedIconBadge(icon: AppIcons.forAsset(kind: grpKind), background: p.field, tint: AssetColors.color(for: grpKind), size: 32, iconSize: 15, skin: skin)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(meta?.displayName(lang: store.lang) ?? a.name).font(.vazir(13, weight: .semibold)).foregroundColor(p.text).lineLimit(1)
                                Text(a.isMarket ? store.t("market_price") : store.t(a.kind.localizationKey)).font(.vazirCaption).foregroundColor(p.muted)
                            }
                            Spacer()
                            BiDiNumberText(store.money(a.amount), font: .vazir(13, weight: .bold), color: p.text)
                        }
                        .padding(.vertical, 5)
                    }
                    .buttonStyle(.plain)
                }
            }
        } else {
            if summary.upcomingInstallments.isEmpty {
                EmptyStateView(text: store.t("no_upcoming"), skin: skin, verticalPadding: 12)
            } else {
                ForEach(summary.upcomingInstallments) { item in
                    Button { store.presentPayInstallment(id: item.id) } label: {
                        HStack(spacing: 10) {
                            RoundedRectangle(cornerRadius: 5, style: .continuous).fill(LoanOrbs.color(for: item.loanId, isDark: skin.isDark)).frame(width: 16, height: 16)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.lender).font(.vazir(13, weight: .semibold)).foregroundColor(p.text).lineLimit(1)
                                Text(store.dayMonth(item.dueDate)).font(.vazirCaption).foregroundColor(p.muted)
                            }
                            Spacer()
                            BiDiNumberText(store.money(item.remaining), font: .vazir(13, weight: .bold), color: p.text)
                        }
                        .padding(.vertical, 5)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - #39 Chronicle Optical Timeline

    private var chronicleBody: some View {
        let skin = store.skin
        let p = skin.palette
        let (ms, me) = JalaliCalendar.monthRange(year: summary.today.year, month: summary.today.month)
        let filter = store.archChrFilter
        let openInst = Array(store.db.openInstallments().prefix(5))
        let txs = Array(store.db.transactions(start: ms, end: me).prefix(12))
        let sws = Array(store.savingsWithdrawals(start: ms, end: me).prefix(6))

        return ScrollView(showsIndicators: false) {
            VStack(spacing: 12) {
                archHeader(title: store.t("arch_chronicle_stream"), subtitle: store.monthYear(year: summary.today.year, month: summary.today.month))
                PendingSmsBannerView()

                SegmentedBar(
                    options: [("all", store.t("chr_all")), ("future", store.t("chr_future")), ("expense", store.t("chr_expense")), ("income", store.t("chr_income"))],
                    selection: $store.archChrFilter,
                    skin: skin
                )

                if filter == "all" || filter == "future" {
                    VStack(alignment: .leading, spacing: 6) {
                        if openInst.isEmpty {
                            EmptyStateView(text: store.t("chr_empty_future"), skin: skin, verticalPadding: 12)
                        } else {
                            ForEach(openInst) { inst in
                                Button { store.presentPayInstallment(inst) } label: {
                                    chronicleRow(dot: p.gold, title: "\(inst.lender) · \(store.t("inst_n", store.num(inst.seq)))", sub: store.dayMonth(inst.dueDate), value: store.money(inst.remaining), valColor: p.text, p: p)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .financeCard(skin: skin, padding: 14)
                }

                // Today anchor pill
                HStack {
                    Text("\(store.t("today")) · \(store.dayMonth(JalaliCalendar.todayISO()))")
                        .font(.vazir(12, weight: .bold))
                        .foregroundColor(p.onAccent)
                        .padding(.vertical, 5)
                        .padding(.horizontal, 12)
                        .background(Capsule().fill(p.accent))
                    Spacer()
                    BiDiNumberText(store.money(summary.balance, withUnit: true), font: .vazir(13.5, weight: .bold), color: p.text)
                }
                .padding(.horizontal, 4)

                if filter != "future" {
                    VStack(alignment: .leading, spacing: 6) {
                        let filteredTx = txs.filter { filter == "all" || $0.kind.rawValue == filter }
                        let showSw = (filter == "all")
                        if filteredTx.isEmpty && (!showSw || sws.isEmpty) {
                            EmptyStateView(text: store.t("chr_empty_past"), skin: skin, verticalPadding: 12)
                        } else {
                            if showSw {
                                ForEach(sws) { sw in
                                    Button { pendingDeleteSw = sw } label: {
                                        chronicleRow(dot: FlowColors.savingsWithdrawal, title: store.t("savings_withdrawal"), sub: "\(store.dayMonth(sw.date))\(sw.note.isEmpty ? "" : " · \(sw.note)")", value: store.money(sw.amount, signed: true), valColor: FlowColors.savingsWithdrawal, p: p)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            ForEach(filteredTx) { tx in
                                let isInc = tx.kind == .income
                                Button { store.presentAddTransaction(mode: isInc ? 1 : 0, editing: tx) } label: {
                                    chronicleRow(dot: isInc ? p.positive : p.negative, title: tx.note.isEmpty ? (tx.categoryDisplayName(lang: store.lang).isEmpty ? store.t(tx.kind.rawValue) : tx.categoryDisplayName(lang: store.lang)) : tx.note, sub: store.dayMonth(tx.date), value: store.money(isInc ? tx.amount : -tx.amount, signed: true), valColor: isInc ? p.positive : p.negative, p: p)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .financeCard(skin: skin, padding: 14)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 120)
        }
    }

    private func chronicleRow(dot: Color, title: String, sub: String, value: String, valColor: Color, p: ThemePalette) -> some View {
        HStack(spacing: 10) {
            Circle().fill(dot).frame(width: 9, height: 9)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.vazir(13, weight: .semibold)).foregroundColor(p.text).lineLimit(1)
                Text(sub).font(.vazirCaption).foregroundColor(p.muted).lineLimit(1)
            }
            Spacer()
            BiDiNumberText(value, font: .vazir(13, weight: .bold), color: valColor)
        }
        .padding(.vertical, 5)
    }

    // MARK: - #41 Financial Health Activity Rings

    private var activityRingsBody: some View {
        let skin = store.skin
        let p = skin.palette
        let tot = summary.totals
        let lt = summary.loanTotals
        let savePct: Int = tot.income > 0
            ? Int((min(1.0, max(0.0, Double(tot.income - tot.expense - tot.installments) / Double(tot.income))) * 100.0).rounded())
            : (summary.balance > 0 ? 100 : 0)
        let spendRef = max(Int64(1), tot.income > 0 ? tot.income : (summary.previousExpense > 0 ? summary.previousExpense : max(Int64(1), tot.expense)))
        let spendPct = Int((min(1.0, max(0.0, Double(tot.expense) / Double(spendRef))) * 100.0).rounded())
        let loanPct = Int((lt.progress * 100.0).rounded())
        let healthScore = max(0, min(100, (savePct + (100 - min(100, spendPct)) + loanPct) / 3))

        return ScrollView(showsIndicators: false) {
            VStack(spacing: 12) {
                archHeader(title: store.t("arch_activity_rings"), subtitle: store.monthYear(year: summary.today.year, month: summary.today.month))
                PendingSmsBannerView()

                VStack(spacing: 14) {
                    ZStack {
                        ringArc(frac: Double(savePct) / 100.0, radius: 74, color: Color(hex: "#10B981"), track: p.track)
                        ringArc(frac: Double(spendPct) / 100.0, radius: 56, color: Color(hex: "#F43F5E"), track: p.track)
                        ringArc(frac: Double(loanPct) / 100.0, radius: 38, color: Color(hex: "#F59E0B"), track: p.track)
                        VStack(spacing: 0) {
                            Text(store.num(healthScore)).font(.vazir(22, weight: .bold)).foregroundColor(p.text)
                            Text(store.t("health_score")).font(.vazirMicro).foregroundColor(p.muted)
                        }
                    }
                    .frame(height: 170)

                    HStack(spacing: 10) {
                        ringLegend(color: Color(hex: "#10B981"), title: store.t("ring_savings"), pct: store.pct(savePct), p: p)
                        ringLegend(color: Color(hex: "#F43F5E"), title: store.t("ring_budget"), pct: store.pct(spendPct), p: p)
                        ringLegend(color: Color(hex: "#F59E0B"), title: store.t("ring_loans"), pct: store.pct(loanPct), p: p)
                    }
                }
                .financeCard(skin: skin, padding: 16)

                let cols = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
                LazyVGrid(columns: cols, spacing: 10) {
                    ringModuleTile("wallet", store.t("account_balance"), store.compact(summary.balance), p.text, skin: skin, p: p) { store.push(.reports) }
                    ringModuleTile("safe", store.t("my_assets"), store.compact(store.assetsTotal()), p.positive, skin: skin, p: p) { store.selectTab(.assets) }
                    ringModuleTile("bank", store.t("loan_debt"), store.compact(lt.remaining), p.gold, skin: skin, p: p) { store.push(.loans) }
                    ringModuleTile("swap", store.t("savings_withdrawal"), store.compact(tot.savingsWithdrawal), FlowColors.savingsWithdrawal, skin: skin, p: p) { store.selectTab(.tx) }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 120)
        }
    }

    private func ringArc(frac: Double, radius: CGFloat, color: Color, track: Color) -> some View {
        ZStack {
            Circle().stroke(track, lineWidth: 11).frame(width: radius * 2, height: radius * 2)
            Circle()
                .trim(from: 0, to: CGFloat(max(0.02, min(1.0, frac))))
                .stroke(color, style: StrokeStyle(lineWidth: 11, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .frame(width: radius * 2, height: radius * 2)
        }
    }

    private func ringLegend(color: Color, title: String, pct: String, p: ThemePalette) -> some View {
        VStack(spacing: 3) {
            HStack(spacing: 4) {
                Circle().fill(color).frame(width: 7, height: 7)
                Text(title).font(.vazirCaption).foregroundColor(p.muted)
            }
            Text(pct).font(.vazir(13, weight: .bold)).foregroundColor(p.text)
        }
        .frame(maxWidth: .infinity)
    }

    private func ringModuleTile(_ icon: String, _ title: String, _ value: String, _ color: Color, skin: AppSkin, p: ThemePalette, action: @escaping () -> Void) -> some View {
        Button { Haptics.light(); action() } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(title).font(.vazirCaption).foregroundColor(p.muted).lineLimit(1)
                    Spacer()
                    AppIconView(name: icon, size: 14, strokeWidth: 1.8, color: p.muted)
                }
                BiDiNumberText(value, font: .vazir(17, weight: .bold), color: color)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .financeCard(skin: skin, padding: 14)
        }
        .buttonStyle(.plain)
    }

    // MARK: - #44 Treemap Prism Mosaic

    private var treemapMosaicBody: some View {
        let skin = store.skin
        let p = skin.palette
        let isAsset = store.archMosaicMode == "asset"
        let items: [(title: String, val: Int64, catId: Int64?)] = isAsset
            ? store.assets().filter { $0.amount > 0 }.map { a in
                let meta = a.marketKey.flatMap { MarketService.item(for: $0) }
                return (meta?.displayName(lang: store.lang) ?? a.name, a.amount, nil)
            }
            : summary.topExpenseSlices.map { ($0.displayName(lang: store.lang), $0.total, $0.categoryId) }
        let total = max(Int64(1), items.reduce(Int64(0)) { $0 + $1.val })

        return ScrollView(showsIndicators: false) {
            VStack(spacing: 12) {
                archHeader(title: store.t("arch_treemap_mosaic"), subtitle: store.monthYear(year: summary.today.year, month: summary.today.month))
                PendingSmsBannerView()

                SegmentedBar(
                    options: [("expense", store.t("mosaic_exp")), ("asset", store.t("mosaic_ast"))],
                    selection: $store.archMosaicMode,
                    skin: skin
                )

                VStack(spacing: 10) {
                    if items.isEmpty {
                        EmptyStateView(text: store.t(isAsset ? "no_assets" : "no_expenses"), skin: skin)
                    } else {
                        let cols = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]
                        LazyVGrid(columns: cols, spacing: 8) {
                            ForEach(Array(items.prefix(6).enumerated()), id: \.offset) { idx, item in
                                let pctVal = Int((Double(item.val) * 100.0 / Double(total)).rounded())
                                Button {
                                    Haptics.light()
                                    if isAsset { store.selectTab(.assets) }
                                    else { store.openCategoryInTransactions(categoryId: item.catId) }
                                } label: {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text(item.title).font(.vazir(13, weight: .bold)).foregroundColor(.white).lineLimit(1)
                                        BiDiNumberText(store.compact(item.val), font: .vazir(15, weight: .bold), color: .white)
                                        Text(store.pct(pctVal)).font(.vazirMicro).foregroundColor(.white.opacity(0.85))
                                    }
                                    .padding(12)
                                    .frame(maxWidth: .infinity, minHeight: 86, alignment: .topLeading)
                                    .background(
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .fill(BarColors.color(at: idx, isOther: idx == 5))
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .financeCard(skin: skin, padding: 14)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 120)
        }
    }

    // MARK: - #49 Liquid Glass Budget Jars

    private var envelopeBucketsBody: some View {
        let skin = store.skin
        let p = skin.palette
        let (ms, me) = JalaliCalendar.monthRange(year: summary.today.year, month: summary.today.month)
        let rtot = store.db.reportTotals(start: ms, end: me)
        let allExp = store.db.categoryBreakdown(start: ms, end: me, kind: .expense)
        let caps = store.bucketCaps()
        let baseResources = max(Int64(1), max(summary.totals.income + summary.totals.savingsWithdrawal, max(summary.balance, summary.totals.expense + rtot.totalInstallments)))

        let essentialHints = ["خوراک", "خواربار", "سوپر", "مسکن", "اجاره", "خانه", "قبض", "قبوض", "شارژ", "درمان", "سلامت", "دارو", "حمل", "بنزین", "تاکسی", "موبایل", "اینترنت", "food", "grocer", "rent", "hous", "bill", "utilit", "health", "medic", "transport", "fuel", "phone", "internet"]
        var essentials: Int64 = 0
        var personal: Int64 = 0
        for row in allExp {
            let lbl = "\(row.nameFa) \(row.nameEn)".lowercased()
            if essentialHints.contains(where: { lbl.contains($0) }) { essentials += row.total }
            else { personal += row.total }
        }
        let savedAmt = max(Int64(0), summary.totals.income - summary.totals.expense - summary.totals.installments)

        let jars: [(name: String, used: Int64, cap: Int64, mode: Int, color: Color)] = [
            (store.t("jar_essentials"), essentials, caps[0] ?? max(essentials, Int64(Double(baseResources) * 0.40)), 0, Color(hex: "#0EA5E9")),
            (store.t("jar_loans"), rtot.totalInstallments, caps[1] ?? max(rtot.totalInstallments, Int64(Double(baseResources) * 0.25)), 2, Color(hex: "#F59E0B")),
            (store.t("jar_personal"), personal, caps[2] ?? max(personal, Int64(Double(baseResources) * 0.15)), 0, Color(hex: "#EC4899")),
            (store.t("jar_savings"), savedAmt, caps[3] ?? max(savedAmt, Int64(Double(baseResources) * 0.20)), 1, Color(hex: "#10B981"))
        ]

        return ScrollView(showsIndicators: false) {
            VStack(spacing: 12) {
                archHeader(title: store.t("arch_envelope_buckets"), subtitle: store.monthYear(year: summary.today.year, month: summary.today.month))
                PendingSmsBannerView()

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.t("jar_resources")).font(.vazir(11.5)).foregroundColor(p.muted)
                        BiDiNumberText(store.money(summary.balance, withUnit: true), font: .vazir(20, weight: .bold), color: p.text)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("\(store.t("income")) \(store.compact(summary.totals.income))").font(.vazirCaption).foregroundColor(p.positive)
                        if summary.totals.savingsWithdrawal > 0 {
                            Text("\(store.t("savings_withdrawal")) \(store.compact(summary.totals.savingsWithdrawal))").font(.vazirCaption).foregroundColor(FlowColors.savingsWithdrawal)
                        }
                        Text("\(store.t("expenses")) \(store.compact(summary.totals.expense))").font(.vazirCaption).foregroundColor(p.negative)
                    }
                }
                .financeCard(skin: skin, padding: 14)

                let cols = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
                LazyVGrid(columns: cols, spacing: 10) {
                    ForEach(Array(jars.enumerated()), id: \.offset) { idx, jar in
                        let frac = jar.cap > 0 ? min(1.0, max(0.0, Double(jar.used) / Double(jar.cap))) : 0.0
                        let pctVal = Int((frac * 100.0).rounded())
                        let fillCol = (idx != 3 && pctVal >= 92) ? Color(hex: "#F43F5E") : jar.color
                        ZStack(alignment: .bottom) {
                            GeometryReader { geo in
                                VStack {
                                    Spacer(minLength: 0)
                                    Rectangle()
                                        .fill(fillCol.opacity(0.32))
                                        .frame(height: max(8, geo.size.height * CGFloat(frac)))
                                }
                            }
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(alignment: .top) {
                                    Text(jar.name).font(.vazir(13, weight: .bold)).foregroundColor(p.text).lineLimit(2)
                                    Spacer()
                                    Button {
                                        Haptics.light()
                                        store.presentAddTransaction(mode: jar.mode)
                                    } label: {
                                        AppIconView(name: "plus", size: 14, strokeWidth: 2.2, color: p.accent)
                                            .frame(width: 28, height: 28)
                                            .background(Circle().fill(p.field))
                                    }
                                    .buttonStyle(.plain)
                                }
                                Spacer(minLength: 24)
                                Text(store.pct(pctVal)).font(.vazir(16, weight: .bold)).foregroundColor(p.text)
                                Text("\(store.compact(jar.used)) / \(store.compact(jar.cap))")
                                    .font(.vazirMicro).foregroundColor(p.textSecondary).lineLimit(1)
                            }
                            .padding(12)
                        }
                        .frame(height: 150)
                        .clipShape(RoundedRectangle(cornerRadius: p.radii.card, style: .continuous))
                        .financeCard(skin: skin, padding: 0)
                        .onTapGesture {
                            Haptics.light()
                            store.presentBucketCapDialog(index: idx)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 120)
        }
    }

    // MARK: - #52 Month-over-Month Pulse Comparator

    private var pulseComparatorBody: some View {
        let skin = store.skin
        let p = skin.palette
        let (ms, me) = JalaliCalendar.monthRange(year: summary.today.year, month: summary.today.month)
        let (py, pm) = JalaliCalendar.addMonths(year: summary.today.year, month: summary.today.month, delta: -1)
        let (ps, pe) = JalaliCalendar.monthRange(year: py, month: pm)
        let dayOfMonth = max(1, min(JalaliCalendar.monthLength(year: summary.today.year, month: summary.today.month), summary.today.day))
        let curSameDay = JalaliCalendar.toGregorian(year: summary.today.year, month: summary.today.month, day: dayOfMonth)
        let prevSameDay = JalaliCalendar.toGregorian(year: py, month: pm, day: JalaliCalendar.clampDay(year: py, month: pm, day: dayOfMonth))
        let curPace = store.db.totals(start: ms, end: curSameDay).expense
        let prevPace = store.db.totals(start: ps, end: prevSameDay).expense
        let prevCats = Dictionary(uniqueKeysWithValues: store.db.categoryBreakdown(start: ps, end: pe, kind: .expense).map { ($0.id, $0.total) })
        let curCats = store.db.categoryBreakdown(start: ms, end: me, kind: .expense).prefix(5)

        return ScrollView(showsIndicators: false) {
            VStack(spacing: 12) {
                archHeader(title: store.t("arch_pulse_comparator"), subtitle: store.monthYear(year: summary.today.year, month: summary.today.month))
                PendingSmsBannerView()

                VStack(alignment: .leading, spacing: 8) {
                    Text(store.t("pulse_pace_title", store.num(dayOfMonth)))
                        .font(.vazir(13, weight: .bold)).foregroundColor(p.text)
                    HStack {
                        BiDiNumberText(store.money(curPace, withUnit: true), font: .vazir(20, weight: .bold), color: curPace > prevPace && prevPace > 0 ? p.negative : p.positive)
                        Spacer()
                        Text(prevPace > 0 ? store.t("pulse_vs_prev", summary.previousMonthName, store.compact(prevPace)) : store.t("pulse_no_prev"))
                            .font(.vazirCaption).foregroundColor(p.muted)
                    }
                }
                .financeCard(skin: skin, padding: 16)

                VStack(alignment: .leading, spacing: 10) {
                    Text(store.t("pulse_cats")).font(.vazir(13.5, weight: .bold)).foregroundColor(p.text)
                    if curCats.isEmpty {
                        EmptyStateView(text: store.t("no_expenses"), skin: skin, verticalPadding: 14)
                    } else {
                        ForEach(Array(curCats)) { slice in
                            let prevVal = prevCats[slice.id] ?? 0
                            let maxRef = max(Int64(1), max(slice.total, prevVal))
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(slice.displayName(lang: store.lang)).font(.vazirSubheadline).foregroundColor(p.text)
                                    Spacer()
                                    BiDiNumberText(store.compact(slice.total), font: .vazir(12.5, weight: .bold), color: p.text)
                                }
                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(p.track)
                                        Capsule().fill(slice.total > prevVal && prevVal > 0 ? p.negative : p.positive)
                                            .frame(width: geo.size.width * CGFloat(Double(slice.total) / Double(maxRef)))
                                        if prevVal > 0 {
                                            Rectangle().fill(Color.white).frame(width: 2.5)
                                                .offset(x: geo.size.width * CGFloat(Double(prevVal) / Double(maxRef)))
                                        }
                                    }
                                }
                                .frame(height: 8)
                            }
                        }
                    }
                }
                .financeCard(skin: skin, padding: 14)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 120)
        }
    }
}

// MARK: - 1-Tap Quick Look & UI Layout Switcher Sheet

public struct QuickStyleSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    public init() {}

    public var body: some View {
        let skin = store.skin
        let p = skin.palette
        let cols = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]

        ZStack {
            FinanceSheetBackdrop(skin: skin)

            VStack(spacing: 0) {
                FinanceSheetHeader(title: store.t("quick_style"), skin: skin, onClose: { dismiss() })

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(store.t("ui_arch"))
                            .font(.vazirFootnote).foregroundColor(p.muted)

                        LazyVGrid(columns: cols, spacing: 8) {
                            ForEach(AppArch.allCases) { arch in
                                let selected = store.arch == arch
                                Button {
                                    Haptics.selection()
                                    store.setArch(arch)
                                } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack {
                                            AppIconView(name: arch.iconName, size: 15, strokeWidth: 1.9, color: selected ? p.accent : p.text)
                                            Spacer()
                                            if !arch.code.isEmpty {
                                                Text(arch.code).font(.vazirMicro).foregroundColor(p.muted)
                                            }
                                        }
                                        Text(store.t(arch.titleKey))
                                            .font(.vazir(12, weight: .bold))
                                            .foregroundColor(p.text)
                                            .lineLimit(1)
                                        Text(store.t(arch.subtitleKey))
                                            .font(.vazirMicro)
                                            .foregroundColor(p.muted)
                                            .lineLimit(2)
                                    }
                                    .padding(10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .fill(p.field)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                    .strokeBorder(selected ? p.accent : p.divider, lineWidth: selected ? 2 : 1)
                                            )
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        Text(store.t("crystal_skins"))
                            .font(.vazirFootnote).foregroundColor(p.muted)

                        LazyVGrid(columns: cols, spacing: 8) {
                            ForEach(AppSkin.crystalSkins) { candidate in
                                quickSkinChip(candidate, active: skin == candidate, p: p)
                            }
                        }

                        Text(store.t("clarity_title"))
                            .font(.vazirFootnote).foregroundColor(p.muted)

                        SegmentedBar(
                            options: [
                                (GlassClarity.ultra, store.t("clarity_ultra")),
                                (GlassClarity.silky, store.t("clarity_silky")),
                                (GlassClarity.reduced, store.t("clarity_reduced"))
                            ],
                            selection: Binding(get: { store.clarity }, set: { store.setClarity($0) }),
                            skin: skin
                        )

                        Text(store.t("classic_skins"))
                            .font(.vazirFootnote).foregroundColor(p.muted)

                        LazyVGrid(columns: cols, spacing: 8) {
                            ForEach(AppSkin.classicSkins) { candidate in
                                quickSkinChip(candidate, active: skin == candidate, p: p)
                            }
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 24)
                }
            }
        }
        .presentationDragIndicator(.hidden)
        .environment(\.layoutDirection, store.lang.layoutDirection)
        .preferredColorScheme(skin.preferredColorScheme)
    }

    private func quickSkinChip(_ candidate: AppSkin, active: Bool, p: ThemePalette) -> some View {
        let sw = candidate.previewSwatches
        return Button {
            Haptics.selection()
            store.setSkin(candidate)
        } label: {
            HStack(spacing: 8) {
                Circle()
                    .fill(LinearGradient(colors: [sw.pageStart, sw.pageEnd], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay(Circle().strokeBorder(sw.accent, lineWidth: 2))
                    .frame(width: 22, height: 22)
                Text(store.t(candidate.titleKey))
                    .font(.vazir(11.5, weight: .semibold))
                    .foregroundColor(p.text)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if active {
                    AppIconView(name: "check", size: 12, strokeWidth: 2.5, color: p.accent)
                }
            }
            .padding(.vertical, 9)
            .padding(.horizontal, 10)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(p.field)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(active ? p.accent : p.divider, lineWidth: active ? 2 : 1)
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Envelope Jar Monthly Cap Dialog

public struct BucketCapDialog: View {
    public let index: Int
    public let onDismiss: () -> Void

    @EnvironmentObject private var store: AppStore
    @State private var amountText: String = ""
    @State private var didInit: Bool = false

    public init(index: Int, onDismiss: @escaping () -> Void) {
        self.index = index
        self.onDismiss = onDismiss
    }

    public var body: some View {
        let skin = store.skin
        let p = skin.palette
        FinanceDialogCard(skin: skin) {
            Text(store.t("jar_edit_cap"))
                .font(.vazirTitle)
                .foregroundColor(p.text)

            FinanceSheetAmountFieldRow(
                label: store.t("amount"),
                placeholder: store.unit.label(lang: store.lang),
                text: $amountText,
                skin: skin,
                lang: store.lang,
                faDigits: store.faDigits
            )

            HStack(spacing: 4) {
                Spacer()
                FinanceDialogActionButton(title: store.t("cancel"), role: .normal, skin: skin) {
                    dismissSheetKeyboard()
                    onDismiss()
                }
                FinanceDialogActionButton(title: store.t("save"), role: .primary, skin: skin) {
                    dismissSheetKeyboard()
                    let val = Formatters.parseDisplayAmount(amountText, unit: store.unit)
                    store.setBucketCap(index: index, toman: val)
                    Haptics.success()
                    onDismiss()
                }
            }
        }
        .environment(\.layoutDirection, store.lang.layoutDirection)
        .onAppear {
            guard !didInit else { return }
            didInit = true
            if let existing = store.bucketCaps()[index], existing > 0 {
                let disp = store.unit.toDisplay(existing)
                amountText = Formatters.groupNumber(disp, lang: store.lang, faDigits: store.faDigits)
            }
        }
    }
}
