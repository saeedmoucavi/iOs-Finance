import SwiftUI

/// Centered card dialog for Buy/Sell (live market quantity) or Deposit/Withdraw (manual asset amount).
public struct AssetAdjustDialog: View {
    public let asset: Asset
    public let isPositive: Bool
    public let onDismiss: () -> Void

    @EnvironmentObject private var store: AppStore

    @State private var amountText: String = ""
    @State private var depositText: String = ""
    @State private var depositEdited: Bool = false
    @State private var addToBankBalance: Bool = false
    @State private var selectedAccountId: Int64? = nil
    @State private var note: String = ""
    @State private var didInit: Bool = false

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

    private var unitMarketPrice: Double {
        guard let meta = marketMeta else { return 0 }
        if let p = store.marketPrices()[meta.key]?.toman, p > 0 { return Double(p) }
        return asset.quantity > 0 ? Double(asset.amount) / asset.quantity : 0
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

    private var parsedDepositToman: Int64 {
        if marketMeta != nil {
            return Formatters.parseDisplayAmount(depositText, unit: store.unit)
        }
        return Formatters.parseDisplayAmount(amountText, unit: store.unit)
    }

    private var exceedsAsset: Bool {
        guard !isPositive && addToBankBalance else { return false }
        if marketMeta != nil {
            return parsedMagnitude > asset.quantity + 1e-9
        }
        return parsedDepositToman > asset.amount
    }

    private var canSave: Bool {
        if !isPositive && addToBankBalance {
            return parsedMagnitude > 0 && !exceedsAsset && parsedDepositToman > 0
        }
        return parsedMagnitude > 0
    }

    public var body: some View {
        let skin = store.skin
        let p = skin.palette
        let accounts = !isPositive ? store.accounts() : []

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
                        syncAutoDeposit()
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

            if !isPositive {
                HStack(spacing: 10) {
                    Text(store.t("add_to_bank_balance"))
                        .font(.vazir(13, weight: .medium))
                        .foregroundColor(p.text)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    FinanceToggle(
                        isOn: Binding(
                            get: { addToBankBalance },
                            set: { on in
                                addToBankBalance = on
                                if on { syncAutoDeposit() }
                            }
                        ),
                        skin: skin
                    )
                }

                if addToBankBalance {
                    if marketMeta != nil {
                        FinanceSheetTextFieldRow(
                            label: store.t("deposit_amount"),
                            placeholder: store.unit.label(lang: store.lang),
                            text: $depositText,
                            skin: skin,
                            keyboardType: .numberPad,
                            onTextChange: { raw in
                                let clean = Formatters.sanitizeAmountDigits(raw, maxLength: 15)
                                let formatted: String
                                if let val = Int64(clean), val > 0 {
                                    formatted = Formatters.groupNumber(val, lang: store.lang, faDigits: store.faDigits)
                                } else {
                                    formatted = ""
                                }
                                if depositText != formatted { depositText = formatted }
                                depositEdited = !clean.isEmpty
                            }
                        )
                    }

                    if !accounts.isEmpty {
                        FlowChipLayout(spacing: 6, rowSpacing: 6) {
                            ForEach(accounts) { acc in
                                Button {
                                    Haptics.selection()
                                    selectedAccountId = acc.id
                                } label: {
                                    Text(acc.displayName(lang: store.lang))
                                        .financeChip(skin: skin, selected: acc.id == selectedAccountId)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if exceedsAsset {
                        Text(store.t("convert_exceeds"))
                            .font(.vazirCaption)
                            .foregroundColor(p.negative)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else if canSave {
                        Text(store.t("convert_preview", store.money(parsedDepositToman, withUnit: true)))
                            .font(.vazir(12, weight: .semibold))
                            .foregroundColor(p.positive)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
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
        .onAppear {
            guard !didInit else { return }
            didInit = true
            let accs = store.accounts()
            selectedAccountId = (accs.first(where: { $0.kind == "card" }) ?? accs.first)?.id
        }
    }

    private func syncAutoDeposit() {
        guard !isPositive, addToBankBalance, marketMeta != nil, !depositEdited, unitMarketPrice > 0 else { return }
        let q = parsedMagnitude
        if q > 0 {
            let calc = Int64((q * unitMarketPrice).rounded())
            let disp = store.unit.toDisplay(calc)
            depositText = disp > 0 ? Formatters.groupNumber(disp, lang: store.lang, faDigits: store.faDigits) : ""
        } else {
            depositText = ""
        }
    }

    private func submit() {
        guard canSave else { return }
        dismissSheetKeyboard()
        if !isPositive && addToBankBalance {
            let delta = parsedMagnitude
            let clean = note.trimmingCharacters(in: .whitespacesAndNewlines)
            let qtyPart = marketMeta.map { "\(Formatters.unicodeMinus)\(store.qty(delta)) \($0.displayUnit(lang: store.lang))" } ?? ""
            let assetNote = !clean.isEmpty
                ? (qtyPart.isEmpty ? clean : "\(qtyPart) · \(clean)")
                : (qtyPart.isEmpty ? store.t("converted_to_bank_short") : "\(qtyPart) · \(store.t("converted_to_bank_short"))")
            let baseLabel: String = {
                if let meta = marketMeta {
                    let u = meta.displayUnit(lang: store.lang)
                    let n = meta.displayName(lang: store.lang)
                    return meta.group == .gold ? "\(store.qty(delta)) \(u) \(n)" : "\(store.qty(delta)) \(n)"
                }
                return asset.name
            }()
            let txNote = clean.isEmpty ? baseLabel : "\(baseLabel) · \(clean)"
            store.convertAssetToAccount(
                id: asset.id,
                delta: delta,
                tomanAmount: parsedDepositToman,
                date: JalaliCalendar.todayISO(),
                accountId: selectedAccountId,
                assetNote: assetNote,
                txNote: txNote
            )
            Haptics.success()
            onDismiss()
            return
        }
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
