import SwiftUI

/// Centered card dialog for Buy/Sell (live market quantity) or Deposit/Withdraw (manual asset amount).
public struct AssetAdjustDialog: View {
    public let asset: Asset
    public let isPositive: Bool
    public let onDismiss: () -> Void

    @EnvironmentObject private var store: AppStore

    @State private var amountText: String = ""
    @State private var note: String = ""

    public init(
        asset: Asset,
        isPositive: Bool,
        onDismiss: @escaping () -> Void
    ) {
        self.asset = asset
        self.isPositive = isPositive
        self.onDismiss = onDismiss
    }

    private var marketMeta: MarketCatalogItem? {
        guard let key = asset.marketKey, !key.isEmpty else { return nil }
        return MarketService.item(for: key)
    }

    private var dialogTitle: String {
        if let meta = marketMeta {
            let verb = store.t(isPositive ? "buy" : "sell")
            return "\(verb) · \(meta.displayName(lang: store.lang))"
        }
        let verb = store.t(isPositive ? "deposit" : "withdraw")
        return "\(verb) · \(asset.name)"
    }

    private var parsedMagnitude: Double {
        if marketMeta != nil {
            return Formatters.parseDecimal(amountText)
        }
        return Double(Formatters.parseDisplayAmount(amountText, unit: store.unit))
    }

    private var canSave: Bool {
        parsedMagnitude > 0
    }

    public var body: some View {
        let skin = store.skin
        let p = skin.palette

        FinanceDialogCard(skin: skin) {
            Text(dialogTitle)
                .font(.vazirTitle)
                .foregroundColor(p.text)
                .lineLimit(2)

            if let meta = marketMeta {
                let unitLabel = meta.displayUnit(lang: store.lang)
                let currentQty = store.qty(asset.quantity)
                FinanceSheetTextFieldRow(
                    label: store.t("quantity"),
                    placeholder: "\(unitLabel) (\(currentQty))",
                    text: $amountText,
                    skin: skin,
                    keyboardType: .decimalPad,
                    onTextChange: { raw in
                        let clean = Formatters.sanitizeDecimal(raw, maxLength: 14)
                        if amountText != clean {
                            amountText = clean
                        }
                    }
                )
            } else {
                FinanceSheetAmountFieldRow(
                    label: store.t("amount"),
                    placeholder: store.unit.label(lang: store.lang),
                    text: $amountText,
                    skin: skin,
                    lang: store.lang,
                    faDigits: store.faDigits
                )
            }

            FinanceSheetTextFieldRow(
                label: store.t("note"),
                placeholder: store.t("optional"),
                text: $note,
                skin: skin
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
                    skin: skin,
                    isDisabled: !canSave
                ) {
                    submit()
                }
            }
            .padding(.top, 4)
        }
        .environment(\.layoutDirection, store.lang.layoutDirection)
    }

    private func submit() {
        guard canSave else { return }
        dismissSheetKeyboard()
        let sign: Double = isPositive ? 1.0 : -1.0
        store.adjustAsset(
            id: asset.id,
            signedDelta: parsedMagnitude * sign,
            note: note
        )
        Haptics.success()
        onDismiss()
    }
}
