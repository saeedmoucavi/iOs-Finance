import SwiftUI

public struct TransactionsView: View {
    @EnvironmentObject private var store: AppStore

    private let onOpenCategoryFilter: (() -> Void)?

    @State private var showLocalCategoryFilter: Bool = false
    @State private var pendingDeleteTx: Transaction? = nil
    @State private var pendingDeleteSw: SavingsWithdrawal? = nil
    @FocusState private var isSearchFocused: Bool

    public init(onOpenCategoryFilter: (() -> Void)? = nil) {
        self.onOpenCategoryFilter = onOpenCategoryFilter
    }

    public var body: some View {
        let _ = store.revision
        let skin = store.skin
        let p = skin.palette
        let feed = store.transactionFeed()

        ZStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 12) {
                    TopBarHeader(
                        title: store.t("nav_tx"),
                        skin: skin,
                        isRTL: store.lang.isRTL
                    ) {
                        HStack(spacing: 8) {
                            Button {
                                Haptics.light()
                                withAnimation(.easeOut(duration: 0.18)) {
                                    store.txSearching.toggle()
                                    if !store.txSearching {
                                        store.txSearchQuery = ""
                                        isSearchFocused = false
                                    } else {
                                        isSearchFocused = true
                                    }
                                }
                            } label: {
                                AppIconView(
                                    name: "search",
                                    size: 17,
                                    strokeWidth: 1.8,
                                    color: store.txSearching ? p.accent : nil
                                )
                            }
                            .financeRingButton(skin: skin, size: 36)
                            .accessibilityLabel(store.t("search"))

                            Button {
                                Haptics.light()
                                if let onOpenCategoryFilter {
                                    onOpenCategoryFilter()
                                } else {
                                    showLocalCategoryFilter = true
                                }
                            } label: {
                                AppIconView(
                                    name: "filter",
                                    size: 17,
                                    strokeWidth: 1.8,
                                    color: store.txCategoryFilter != nil ? p.negative : nil
                                )
                            }
                            .financeRingButton(skin: skin, size: 36)
                            .accessibilityLabel(store.t("filter_cat"))
                        }
                    }

                    if store.txSearching {
                        searchField(skin: skin, palette: p)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    SegmentedBar(
                        options: [
                            (0, store.t("all")),
                            (1, store.t("expense")),
                            (2, store.t("income"))
                        ],
                        selection: $store.txFilter,
                        skin: skin
                    )

                    monthSummaryRow(totals: feed.totals, skin: skin, palette: p)

                    PendingSmsBannerView()

                    if feed.groups.isEmpty {
                        EmptyStateView(text: store.t("no_tx"), skin: skin)
                    } else {
                        ForEach(feed.groups) { group in
                            dayGroupSection(group: group, skin: skin, palette: p)
                        }

                        Text(store.t("swipe_hint"))
                            .font(.vazirCaption)
                            .foregroundColor(p.muted)
                            .multilineTextAlignment(.center)
                            .padding(.vertical, 4)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 120)
            }

            if showLocalCategoryFilter {
                ZStack {
                    p.scrim
                        .ignoresSafeArea()
                        .onTapGesture { showLocalCategoryFilter = false }
                    CategoryFilterDialog(onDismiss: { showLocalCategoryFilter = false })
                        .frame(maxWidth: 380)
                        .padding(.horizontal, 20)
                }
                .transition(.opacity)
            }
        }
        .alert(
            store.t("delete_tx_q"),
            isPresented: Binding(
                get: { pendingDeleteTx != nil },
                set: { if !$0 { pendingDeleteTx = nil } }
            )
        ) {
            Button(store.t("delete"), role: .destructive) {
                if let tx = pendingDeleteTx {
                    Haptics.warning()
                    store.deleteTransaction(id: tx.id)
                }
                pendingDeleteTx = nil
            }
            Button(store.t("cancel"), role: .cancel) {
                pendingDeleteTx = nil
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

    // MARK: - Search Field

    private func searchField(skin: AppSkin, palette p: ThemePalette) -> some View {
        HStack(spacing: 8) {
            Text(store.t("search"))
                .font(.vazirFootnote)
                .foregroundColor(p.muted)
                .frame(width: 66, alignment: .leading)

            TextField(store.t("search_hint"), text: $store.txSearchQuery)
                .font(.vazirInput)
                .foregroundColor(p.text)
                .focused($isSearchFocused)
                .submitLabel(.search)

            if !store.txSearchQuery.isEmpty {
                Button {
                    Haptics.light()
                    store.txSearchQuery = ""
                } label: {
                    AppIconView(name: "close", size: 15, strokeWidth: 1.9, color: p.muted)
                        .padding(6)
                }
                .buttonStyle(.plain)
            }
        }
        .financeField(skin: skin)
    }

    // MARK: - Month Stepper + Summary Total

    private func monthSummaryRow(totals: PeriodTotals, skin: AppSkin, palette p: ThemePalette) -> some View {
        HStack(spacing: 8) {
            PeriodStepper(
                label: store.monthYear(year: store.txYear, month: store.txMonth),
                skin: skin,
                isRTL: store.lang.isRTL,
                centered: false,
                fontSize: 13.5,
                onPrevious: { store.shiftTxMonth(by: -1) },
                onNext: { store.shiftTxMonth(by: 1) }
            )

            Spacer(minLength: 4)

            summaryBadge(totals: totals, palette: p)
        }
    }

    @ViewBuilder
    private func summaryBadge(totals: PeriodTotals, palette p: ThemePalette) -> some View {
        let (label, value, color): (String, Int64, Color) = {
            switch store.txFilter {
            case 2:
                return (store.t("sum_income"), totals.income, p.positive)
            case 1:
                return (store.t("sum_expense"), totals.expense, p.negative)
            default:
                return (store.t("sum_out"), totals.expense + totals.installments, p.textSecondary)
            }
        }()

        HStack(spacing: 4) {
            Text(label)
                .font(.vazir(12, weight: .semibold))
                .foregroundColor(color)
                .lineLimit(1)
            BiDiNumberText(
                store.compact(value),
                font: .vazir(12, weight: .semibold),
                color: color
            )
        }
    }

    // MARK: - Day Group & Rows

    private func dayGroupSection(group: TransactionDayGroup, skin: AppSkin, palette p: ThemePalette) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(group.label)
                .font(.vazir(11.5))
                .foregroundColor(p.muted)
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                ForEach(Array(group.items.enumerated()), id: \.element.id) { index, item in
                    if index > 0 {
                        Rectangle()
                            .fill(p.divider)
                            .frame(height: 1)
                            .padding(.horizontal, 10)
                    }

                    switch item {
                    case .tx(let tx):
                        txRow(tx, skin: skin, palette: p)
                    case .savingsWithdrawal(let sw):
                        savingsWithdrawalRow(sw, skin: skin, palette: p)
                    case .installment(let inst):
                        paidInstallmentRow(inst, skin: skin, palette: p)
                    }
                }
            }
            .padding(.vertical, 4)
            .padding(.horizontal, 6)
            .financeCard(skin: skin, padding: 0)
        }
    }

    private func txRow(_ tx: Transaction, skin: AppSkin, palette p: ThemePalette) -> some View {
        let isIncome = (tx.kind == .income)
        let isPendingSms = (tx.kind == .expense && tx.categoryId == nil && store.isPendingSmsTx(id: tx.id))
        let chipBg = isPendingSms ? p.goldBg : (isIncome ? p.positiveBg : p.negativeBg)
        let chipInk = isPendingSms ? p.gold : (isIncome ? p.positive : p.negative)
        let iconName = isPendingSms ? "phone" : AppIcons.forCategory(
            nameFa: tx.categoryNameFa ?? "",
            nameEn: tx.categoryNameEn ?? "",
            kind: tx.kind
        )
        let catName = tx.categoryDisplayName(lang: store.lang)
        let title = isPendingSms ? store.t("sms_incomplete") : (catName.isEmpty ? store.t("uncategorized") : catName)
        let subParts = [tx.accountDisplayName(lang: store.lang), tx.note].filter { !$0.isEmpty }
        let subtitle = subParts.joined(separator: " · ")
        let signedAmount = isIncome ? tx.amount : -tx.amount

        return SwipeToDeleteRow(
            skin: skin,
            onDeleteRequest: {
                pendingDeleteTx = tx
            }
        ) {
            Button {
                Haptics.light()
                store.presentAddTransaction(mode: isIncome ? 1 : 0, editing: tx)
            } label: {
                HStack(spacing: 10) {
                    TintedIconBadge(
                        icon: iconName,
                        background: chipBg,
                        tint: chipInk,
                        size: 36,
                        iconSize: 16,
                        skin: skin
                    )

                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.vazirRowTitle)
                            .foregroundColor(isPendingSms ? p.gold : p.text)
                            .lineLimit(1)

                        if !subtitle.isEmpty {
                            Text(subtitle)
                                .font(.vazirCaption)
                                .foregroundColor(p.muted)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    BiDiNumberText(
                        store.money(signedAmount, signed: true),
                        font: .vazir(13.5, weight: .bold),
                        color: isIncome ? p.positive : p.negative
                    )
                }
                .padding(.vertical, 9)
                .padding(.horizontal, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func savingsWithdrawalRow(_ sw: SavingsWithdrawal, skin: AppSkin, palette p: ThemePalette) -> some View {
        let subParts = [sw.accountDisplayName(lang: store.lang), sw.note].filter { !$0.isEmpty }
        let subtitle = subParts.joined(separator: " · ")

        return SwipeToDeleteRow(
            skin: skin,
            onDeleteRequest: {
                pendingDeleteSw = sw
            }
        ) {
            Button {
                Haptics.light()
                pendingDeleteSw = sw
            } label: {
                HStack(spacing: 10) {
                    TintedIconBadge(
                        icon: "swap",
                        background: FlowColors.savingsWithdrawal.opacity(skin.isDark ? 0.22 : 0.16),
                        tint: FlowColors.savingsWithdrawal,
                        size: 36,
                        iconSize: 16,
                        skin: skin
                    )

                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.t("savings_withdrawal"))
                            .font(.vazirRowTitle)
                            .foregroundColor(p.text)
                            .lineLimit(1)

                        if !subtitle.isEmpty {
                            Text(subtitle)
                                .font(.vazirCaption)
                                .foregroundColor(p.muted)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    BiDiNumberText(
                        store.money(sw.amount, signed: true),
                        font: .vazir(13.5, weight: .bold),
                        color: FlowColors.savingsWithdrawal
                    )
                }
                .padding(.vertical, 9)
                .padding(.horizontal, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func paidInstallmentRow(_ inst: PaidInstallmentItem, skin: AppSkin, palette p: ThemePalette) -> some View {
        Button {
            Haptics.light()
            store.presentPayInstallment(id: inst.id)
        } label: {
            HStack(spacing: 10) {
                TintedIconBadge(
                    icon: "bank",
                    background: p.goldBg,
                    tint: p.gold,
                    size: 36,
                    iconSize: 16,
                    skin: skin
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(store.t("inst_of", inst.lender))
                        .font(.vazirRowTitle)
                        .foregroundColor(p.text)
                        .lineLimit(1)

                    Text(store.t("inst_n", store.num(inst.seq)))
                        .font(.vazirCaption)
                        .foregroundColor(p.muted)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                BiDiNumberText(
                    store.money(-inst.paid, signed: true),
                    font: .vazir(13.5, weight: .bold),
                    color: p.text
                )
            }
            .padding(.vertical, 9)
            .padding(.horizontal, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
