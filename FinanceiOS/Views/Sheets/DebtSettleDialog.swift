import SwiftUI

/// Centered card dialog for recording cumulative settled amount on a debt/credit (clamped to `[0, debt.amount]`).
public struct DebtSettleDialog: View {
    public let debt: Debt
    public let onDismiss: () -> Void

    @EnvironmentObject private var store: AppStore

    @State private var amountText: String = ""
    @State private var didInit: Bool = false

    public init(
        debt: Debt,
        onDismiss: @escaping () -> Void
    ) {
        self.debt = debt
        self.onDismiss = onDismiss
    }

    public var body: some View {
        let skin = store.skin
        let p = skin.palette

        FinanceDialogCard(skin: skin) {
            Text("\(store.t("settle")) · \(debt.counterparty)")
                .font(.vazirTitle)
                .foregroundColor(p.text)
                .lineLimit(2)

            Text(store.t("settle_help"))
                .font(.vazirFootnote)
                .foregroundColor(p.textSecondary)

            FinanceSheetAmountFieldRow(
                label: store.t("settled_total"),
                placeholder: store.unit.label(lang: store.lang),
                text: $amountText,
                skin: skin,
                lang: store.lang,
                faDigits: store.faDigits
            )

            HStack(spacing: 4) {
                Spacer()

                FinanceDialogActionButton(
                    title: store.t("cancel"),
                    role: .normal,
                    skin: skin
                ) {
                    dismissSheetKeyboard()
                    Haptics.light()
                    onDismiss()
                }

                FinanceDialogActionButton(
                    title: store.t("save"),
                    role: .primary,
                    skin: skin
                ) {
                    submit()
                }
            }
            .padding(.top, 4)
        }
        .environment(\.layoutDirection, store.lang.layoutDirection)
        .onAppear {
            guard !didInit else { return }
            didInit = true
            let disp = store.unit.toDisplay(debt.amount)
            if disp > 0 {
                amountText = Formatters.groupNumber(disp, lang: store.lang, faDigits: store.faDigits)
            }
        }
    }

    private func submit() {
        dismissSheetKeyboard()
        let rawToman = Formatters.parseDisplayAmount(amountText, unit: store.unit)
        let clamped = max(Int64(0), min(rawToman, debt.amount))
        store.settleDebt(
            id: debt.id,
            settledToman: clamped,
            maxAmount: debt.amount
        )
        Haptics.success()
        onDismiss()
    }
}
