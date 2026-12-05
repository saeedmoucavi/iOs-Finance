import SwiftUI

/// Debts & credits sub-screen: receivables (money lent) and payables (money borrowed).
public struct DebtsView: View {
    @EnvironmentObject var store: AppStore

    public init() {}

    public var body: some View {
        let skin = store.skin
        let p = skin.palette
        let isRTL = store.lang.isRTL
        let isReceivable = (store.debtTab == .receivable)
        let debts = store.debts(direction: store.debtTab)
        let outstanding = debts.reduce(Int64(0)) { $0 + $1.remaining }
        let total = debts.reduce(Int64(0)) { $0 + $1.amount }
        let settledFraction = total > 0 ? Double(total - outstanding) / Double(total) : 0

        ZStack {
            SkinWallpaperView(skin: skin)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    TopBarHeader(
                        title: store.t("debts"),
                        skin: skin,
                        isRTL: isRTL,
                        onBack: { store.pop() }
                    ) {
                        Button {
                            Haptics.light()
                            store.presentDebtForm()
                        } label: {
                            AppIconView(name: "plus", size: 17, strokeWidth: 1.9)
                        }
                        .financeRingButton(skin: skin, size: 36)
                        .accessibilityLabel(store.t("new_debt"))
                    }

                    SegmentedBar(
                        options: [
                            (value: DebtDirection.receivable, label: store.t("receivables")),
                            (value: DebtDirection.payable, label: store.t("payables"))
                        ],
                        selection: $store.debtTab,
                        skin: skin
                    )

                    // Summary Card
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(store.t(isReceivable ? "owed_to_you" : "you_owe"))
                                    .font(.vazirFootnote)
                                    .foregroundColor(p.textSecondary)

                                BiDiNumberText(
                                    store.money(outstanding, withUnit: true),
                                    font: .vazir(19, weight: .bold),
                                    color: isReceivable ? p.positive : p.negative
                                )
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            TintedIconBadge(
                                icon: "swap",
                                background: p.goldBg,
                                tint: p.gold,
                                size: 38,
                                iconSize: 18,
                                strokeWidth: 1.9,
                                skin: skin
                            )
                        }

                        if total > 0 {
                            Text(store.t("settled_share"))
                                .font(.vazirCaption)
                                .foregroundColor(p.muted)
                                .padding(.top, 10)
                                .padding(.bottom, 4)

                            ProgressPillView(
                                fraction: settledFraction,
                                onDark: false,
                                skin: skin,
                                lang: store.lang,
                                faDigits: store.faDigits
                            )
                            .id("summary-\(store.debtTab.rawValue)-\(total)-\(outstanding)")
                        }
                    }
                    .financeCard(skin: skin, padding: 16)
                    .staggeredAppear(index: 0)

                    if debts.isEmpty {
                        EmptyStateView(
                            text: store.t("no_debts"),
                            skin: skin,
                            icon: "swap"
                        )
                    } else {
                        ForEach(Array(debts.enumerated()), id: \.element.id) { index, debt in
                            debtCard(debt: debt, skin: skin)
                                .staggeredAppear(index: min(index + 1, 6))
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
    }

    @ViewBuilder
    private func debtCard(debt: Debt, skin: AppSkin) -> some View {
        let p = skin.palette
        let dateSubtitle: String = {
            var base = store.dateLong(debt.date)
            if let due = debt.dueDate, !due.isEmpty {
                base += " · \(store.t("due")) \(store.dateLong(due))"
            }
            return base
        }()

        VStack(alignment: .leading, spacing: 0) {
            Button {
                Haptics.light()
                store.presentDebtForm(editing: debt)
            } label: {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(debt.counterparty)
                            .font(.vazir(14, weight: .semibold))
                            .foregroundColor(p.text)
                            .lineLimit(1)

                        Text(dateSubtitle)
                            .font(.vazirCaption)
                            .foregroundColor(p.muted)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .trailing, spacing: 2) {
                        BiDiNumberText(
                            store.money(debt.amount),
                            font: .vazir(14, weight: .bold),
                            color: p.text
                        )

                        if debt.isSettled {
                            Text(store.t("settled"))
                                .font(.vazir(11, weight: .semibold))
                                .foregroundColor(p.positive)
                        } else {
                            Text("\(store.t("left")) \(store.money(debt.remaining))")
                                .font(.vazirCaption)
                                .foregroundColor(p.muted)
                                .lineLimit(1)
                        }
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if !debt.isSettled {
                HStack(spacing: 10) {
                    ProgressPillView(
                        fraction: debt.settledFraction,
                        onDark: false,
                        skin: skin,
                        lang: store.lang,
                        faDigits: store.faDigits
                    )
                    .id("debt-\(debt.id)-\(debt.settled)-\(debt.amount)")

                    Button {
                        Haptics.light()
                        store.presentSettleDebt(debt)
                    } label: {
                        Text(store.t("settle"))
                    }
                    .financeMiniButton(skin: skin)
                }
                .padding(.top, 10)
            }
        }
        .financeCard(skin: skin, padding: 14)
    }
}
