import SwiftUI

/// Bottom sheet to convert part or all of an asset (market holding or manual asset) into Toman
/// deposited into a bank account as a separate «برداشت از پس‌انداز» (savings withdrawal) entry.
public struct AssetConvertSheet: View {
    public let asset: Asset

    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var qtyText: String = ""
    @State private var tomanText: String = ""
    @State private var tomanEdited: Bool = false
    @State private var dateISO: String = JalaliCalendar.todayISO()
    @State private var selectedAccountId: Int64? = nil
    @State private var note: String = ""
    @State private var showDatePicker: Bool = false
    @State private var didInit: Bool = false

    public init(asset: Asset) {
        self.asset = asset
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

    private var parsedQty: Double {
        Formatters.parseDecimal(qtyText)
    }

    private var parsedToman: Int64 {
        Formatters.parseDisplayAmount(tomanText, unit: store.unit)
    }

    private var exceedsBalance: Bool {
        if marketMeta != nil {
            return parsedQty > asset.quantity + 1e-9
        }
        return parsedToman > asset.amount
    }

    private var canSave: Bool {
        if marketMeta != nil {
            return parsedQty > 0 && !exceedsBalance && parsedToman > 0
        }
        return parsedToman > 0 && !exceedsBalance
    }

    private var availabilityText: String {
        if let meta = marketMeta {
            let unitStr = meta.displayUnit(lang: store.lang)
            let base = "\(store.qty(asset.quantity)) \(unitStr)"
            return asset.amount > 0 ? "\(base) · \(store.money(asset.amount, withUnit: true))" : base
        }
        return store.money(asset.amount, withUnit: true)
    }

    public var body: some View {
        let skin = store.skin
        let p = skin.palette
        let accounts = store.accounts()
        let titleName = marketMeta?.displayName(lang: store.lang) ?? asset.name

        ZStack {
            FinanceSheetBackdrop(skin: skin)

            VStack(spacing: 0) {
                FinanceSheetHeader(
                    title: "\(store.t("convert_to_bank")) · \(titleName)",
                    skin: skin,
                    onClose: { dismiss() }
                )

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 12) {
                        HStack(spacing: 8) {
                            Text("\(store.t("balance")): \(availabilityText)")
                                .font(.vazirFootnote)
                                .foregroundColor(p.text)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)

                            Button {
                                Haptics.light()
                                fillAll()
                            } label: {
                                Text(store.t("convert_all"))
                            }
                            .financeMiniButton(skin: skin)
                        }
                        .financeField(skin: skin)

                        if let meta = marketMeta {
                            let unitLabel = meta.displayUnit(lang: store.lang)
                            FinanceSheetTextFieldRow(
                                label: store.t("quantity"),
                                placeholder: "\(unitLabel) (\(store.qty(asset.quantity)))",
                                text: $qtyText,
                                skin: skin,
                                keyboardType: .decimalPad,
                                onTextChange: { raw in
                                    let clean = Formatters.sanitizeDecimal(raw, maxLength: 14)
                                    if qtyText != clean { qtyText = clean }
                                    recalcTomanIfNeeded()
                                }
                            )
                        }

                        FinanceSheetTextFieldRow(
                            label: store.t("deposit_amount"),
                            placeholder: store.unit.label(lang: store.lang),
                            text: $tomanText,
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
                                if tomanText != formatted { tomanText = formatted }
                                if marketMeta != nil {
                                    tomanEdited = !clean.isEmpty
                                }
                            }
                        )

                        FinanceSheetDateRow(
                            label: store.t("date"),
                            iso: dateISO,
                            skin: skin,
                            lang: store.lang,
                            faDigits: store.faDigits
                        ) {
                            withAnimation(.easeOut(duration: 0.2)) {
                                showDatePicker = true
                            }
                        }

                        if !accounts.isEmpty {
                            HStack(alignment: .top, spacing: 10) {
                                Text(store.t("target_account"))
                                    .font(.vazirFootnote)
                                    .foregroundColor(p.muted)
                                    .padding(.top, 8)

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
                        }

                        FinanceSheetTextFieldRow(
                            label: store.t("note"),
                            placeholder: store.t("optional"),
                            text: $note,
                            skin: skin
                        )

                        if exceedsBalance {
                            Text(store.t("convert_exceeds"))
                                .font(.vazirFootnote)
                                .foregroundColor(p.negative)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        } else if canSave {
                            Text(store.t("convert_preview", store.money(parsedToman, withUnit: true)))
                                .font(.vazir(12.5, weight: .semibold))
                                .foregroundColor(p.positive)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 16)
                }

                FinanceSheetFooter(skin: skin) {
                    Button {
                        submit()
                    } label: {
                        Text(store.t("save"))
                    }
                    .financePrimaryButton(skin: skin, height: 54)
                    .disabled(!canSave)
                }
            }

            if showDatePicker {
                FinanceDatePickerOverlay(
                    initialISO: dateISO,
                    skin: skin,
                    lang: store.lang,
                    faDigits: store.faDigits,
                    onSelect: { picked in
                        dateISO = picked
                        withAnimation(.easeOut(duration: 0.18)) { showDatePicker = false }
                    },
                    onCancel: {
                        withAnimation(.easeOut(duration: 0.18)) { showDatePicker = false }
                    }
                )
            }
        }
        .presentationDragIndicator(.hidden)
        .environment(\.layoutDirection, store.lang.layoutDirection)
        .preferredColorScheme(skin.preferredColorScheme)
        .onAppear {
            guard !didInit else { return }
            didInit = true
            let accs = store.accounts()
            selectedAccountId = (accs.first(where: { $0.kind == "card" }) ?? accs.first)?.id
        }
    }

    private func recalcTomanIfNeeded() {
        guard marketMeta != nil, !tomanEdited, unitMarketPrice > 0 else { return }
        let q = parsedQty
        if q > 0 {
            let calcToman = Int64((q * unitMarketPrice).rounded())
            let disp = store.unit.toDisplay(calcToman)
            tomanText = disp > 0 ? Formatters.groupNumber(disp, lang: store.lang, faDigits: store.faDigits) : ""
        } else {
            tomanText = ""
        }
    }

    private func fillAll() {
        if marketMeta != nil {
            qtyText = String(asset.quantity)
            tomanEdited = false
            if unitMarketPrice > 0 {
                let calcToman = Int64((asset.quantity * unitMarketPrice).rounded())
                let disp = store.unit.toDisplay(calcToman)
                tomanText = disp > 0 ? Formatters.groupNumber(disp, lang: store.lang, faDigits: store.faDigits) : ""
            } else {
                tomanText = ""
            }
        } else {
            let disp = store.unit.toDisplay(asset.amount)
            tomanText = disp > 0 ? Formatters.groupNumber(disp, lang: store.lang, faDigits: store.faDigits) : ""
        }
    }

    private func submit() {
        guard canSave else { return }
        dismissSheetKeyboard()
        let delta = marketMeta != nil ? parsedQty : Double(parsedToman)
        let cleanNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let qtyPart: String = marketMeta.map { "\(Formatters.unicodeMinus)\(store.qty(delta)) \($0.displayUnit(lang: store.lang))" } ?? ""
        let assetNote: String = {
            if !cleanNote.isEmpty {
                return qtyPart.isEmpty ? cleanNote : "\(qtyPart) · \(cleanNote)"
            }
            let tag = store.t("converted_to_bank_short")
            return qtyPart.isEmpty ? tag : "\(qtyPart) · \(tag)"
        }()
        let baseLabel: String = {
            if let meta = marketMeta {
                let unitStr = meta.displayUnit(lang: store.lang)
                let nameStr = meta.displayName(lang: store.lang)
                return meta.group == .gold
                    ? "\(store.qty(delta)) \(unitStr) \(nameStr)"
                    : "\(store.qty(delta)) \(nameStr)"
            }
            return asset.name
        }()
        let txNote = cleanNote.isEmpty ? baseLabel : "\(baseLabel) · \(cleanNote)"

        store.convertAssetToAccount(
            id: asset.id,
            delta: delta,
            tomanAmount: parsedToman,
            date: dateISO,
            accountId: selectedAccountId,
            assetNote: assetNote,
            txNote: txNote
        )
        Haptics.success()
        dismiss()
    }
}
