import SwiftUI

/// Asset creation & editing sheet supporting both Live TGJU Market holdings (27 items across 4 groups)
/// and Manual balance assets (6 manual kinds), plus edit-mode history log and delete confirmation.
public struct AssetSheet: View {
    public let editing: Asset?

    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var mode: Int
    @State private var group: MarketGroup
    @State private var selectedKey: String?
    @State private var qtyText: String
    @State private var sinceISO: String

    @State private var manualName: String
    @State private var manualKind: AssetKind
    @State private var balanceText: String = ""
    @State private var note: String

    @State private var showDatePicker: Bool = false
    @State private var showDeleteConfirm: Bool = false
    @State private var didInit: Bool = false

    public init(editing: Asset? = nil) {
        self.editing = editing
        let isManualEdit = (editing != nil && editing?.isMarket == false)
        self._mode = State(initialValue: isManualEdit ? 1 : 0)

        let startKey: String? = (editing?.isMarket == true) ? editing?.marketKey : nil
        let startGroup: MarketGroup = startKey.flatMap { MarketService.item(for: $0)?.group } ?? .gold
        self._group = State(initialValue: startGroup)
        self._selectedKey = State(initialValue: startKey)
        self._qtyText = State(initialValue: (editing?.isMarket == true) ? Self.formatEditableQuantity(editing!.quantity) : "")

        let initialSince: String
        if let s = editing?.since, !s.isEmpty {
            initialSince = s
        } else if let c = editing?.createdAt, !c.isEmpty {
            initialSince = c
        } else {
            initialSince = JalaliCalendar.todayISO()
        }
        self._sinceISO = State(initialValue: initialSince)

        self._manualName = State(initialValue: editing?.name ?? "")
        let startKind: AssetKind = (isManualEdit && AssetKind.manualKinds.contains(editing!.kind))
            ? editing!.kind
            : .savings
        self._manualKind = State(initialValue: startKind)
        self._note = State(initialValue: editing?.note ?? "")
    }

    private var selectedMeta: MarketCatalogItem? {
        guard let selectedKey else { return nil }
        return MarketService.item(for: selectedKey)
    }

    private var parsedQuantity: Double {
        Formatters.parseDecimal(qtyText)
    }

    private var canSave: Bool {
        if mode == 0 {
            guard let meta = selectedMeta, parsedQuantity > 0 else { return false }
            let unitPrice = Double(max(Int64(1), store.marketPrices()[meta.key]?.toman ?? 1))
            let estimated = parsedQuantity * unitPrice
            return estimated.isFinite && estimated < Double(Int64.max / 20)
        }
        return !manualName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var body: some View {
        let skin = store.skin
        let p = skin.palette
        let prices = store.marketPrices()
        let history = editing.map { store.assetHistory(assetId: $0.id) } ?? []

        ZStack {
            FinanceSheetBackdrop(skin: skin)

            VStack(spacing: 0) {
                FinanceSheetHeader(
                    title: store.t(editing != nil ? "edit_asset" : "new_asset"),
                    skin: skin,
                    onClose: { dismiss() }
                )

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 12) {
                        SegmentedBar(
                            options: [
                                (0, store.t("market_price")),
                                (1, store.t("manual_amount"))
                            ],
                            selection: $mode,
                            skin: skin
                        ) { nextMode in
                            handleModeSwitch(to: nextMode, prices: prices)
                        }

                        if mode == 0 {
                            liveSection(skin: skin, palette: p, prices: prices)
                        } else {
                            manualSection(skin: skin)
                        }

                        FinanceSheetTextFieldRow(
                            label: store.t("note"),
                            placeholder: store.t("optional"),
                            text: $note,
                            skin: skin
                        )

                        if !history.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(store.t("history"))
                                    .font(.vazir(13, weight: .bold))
                                    .foregroundColor(p.text)
                                    .padding(.top, 6)

                                ForEach(history) { entry in
                                    let delta = entry.delta
                                    let desc = entry.note.isEmpty
                                        ? store.dateLong(entry.date)
                                        : "\(store.dateLong(entry.date)) · \(entry.note)"
                                    HStack(spacing: 8) {
                                        Text(desc)
                                            .font(.vazir(12.5))
                                            .foregroundColor(p.muted)
                                            .lineLimit(2)
                                            .frame(maxWidth: .infinity, alignment: .leading)

                                        BiDiNumberText(
                                            store.money(delta, signed: true),
                                            font: .vazir(12.5, weight: .semibold),
                                            color: delta >= 0 ? p.positive : p.negative
                                        )
                                    }
                                    .padding(.vertical, 3)
                                }
                            }
                        }

                        if editing != nil {
                            Button {
                                Haptics.warning()
                                dismissSheetKeyboard()
                                showDeleteConfirm = true
                            } label: {
                                HStack(spacing: 8) {
                                    AppIconView(name: "trash", size: 17, strokeWidth: 1.8)
                                    Text(store.t("delete"))
                                }
                            }
                            .financeDangerButton(skin: skin)
                            .padding(.top, 4)
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 16)
                }

                FinanceSheetFooter(skin: skin) {
                    Button {
                        save()
                    } label: {
                        Text(store.t("save"))
                    }
                    .financePrimaryButton(skin: skin, height: 54)
                    .disabled(!canSave)
                }
            }

            if showDatePicker {
                FinanceDatePickerOverlay(
                    initialISO: sinceISO,
                    skin: skin,
                    lang: store.lang,
                    faDigits: store.faDigits,
                    onSelect: { picked in
                        sinceISO = picked
                        withAnimation(.easeOut(duration: 0.18)) {
                            showDatePicker = false
                        }
                    },
                    onCancel: {
                        withAnimation(.easeOut(duration: 0.18)) {
                            showDatePicker = false
                        }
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
            if let editing, !editing.isMarket, editing.amount > 0 {
                let disp = store.unit.toDisplay(editing.amount)
                balanceText = Formatters.groupNumber(disp, lang: store.lang, faDigits: store.faDigits)
            }
        }
        .alert(store.t("delete_q"), isPresented: $showDeleteConfirm) {
            Button(store.t("cancel"), role: .cancel) {}
            Button(store.t("delete"), role: .destructive) {
                if let editing {
                    store.deleteAsset(id: editing.id)
                    Haptics.warning()
                    dismiss()
                }
            }
        }
    }

    @ViewBuilder
    private func liveSection(
        skin: AppSkin,
        palette p: ThemePalette,
        prices: [String: MarketPrice]
    ) -> some View {
        let groupOptions: [(value: MarketGroup, label: String)] = MarketGroup.allCases.map {
            ($0, store.t($0.localizationKey))
        }
        let items = MarketService.items(in: group)

        SegmentedBar(
            options: groupOptions,
            selection: $group,
            skin: skin
        )

        FlowChipLayout(spacing: 6, rowSpacing: 6) {
            ForEach(items) { item in
                let isSelected = (item.key == selectedKey)
                Button {
                    Haptics.selection()
                    selectedKey = item.key
                } label: {
                    Text(item.displayName(lang: store.lang))
                        .lineLimit(1)
                        .financeChip(skin: skin, selected: isSelected)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)

        if let meta = selectedMeta {
            let marketPrice = prices[meta.key]
            let unitLabel = meta.displayUnit(lang: store.lang)

            HStack(spacing: 8) {
                Text(store.t("unit_price", unitLabel))
                    .font(.vazirFootnote)
                    .foregroundColor(p.muted)
                Spacer(minLength: 8)
                if let marketPrice {
                    BiDiNumberText(
                        store.money(marketPrice.toman, withUnit: true),
                        font: .vazir(14, weight: .semibold),
                        color: p.text
                    )
                } else {
                    Text(store.t("no_price"))
                        .font(.vazir(13.5, weight: .semibold))
                        .foregroundColor(p.muted)
                }
            }
            .financeField(skin: skin)

            FinanceSheetTextFieldRow(
                label: store.t("quantity"),
                placeholder: unitLabel,
                text: $qtyText,
                skin: skin,
                keyboardType: .decimalPad,
                onTextChange: { raw in
                    let clean = Formatters.sanitizeDecimal(raw, maxLength: 14)
                    if qtyText != clean {
                        qtyText = clean
                    }
                }
            )

            HStack(spacing: 8) {
                Text(store.t("current_value"))
                    .font(.vazirFootnote)
                    .foregroundColor(p.muted)
                Spacer(minLength: 8)
                if let marketPrice {
                    let rawComputed = (parsedQuantity * Double(marketPrice.toman)).rounded()
                    if rawComputed.isFinite && rawComputed >= 0 && rawComputed < Double(Int64.max / 20) {
                        BiDiNumberText(
                            store.money(Int64(rawComputed), withUnit: true),
                            font: .vazir(15, weight: .bold),
                            color: p.text
                        )
                    } else {
                        Text("—")
                            .font(.vazir(15, weight: .bold))
                            .foregroundColor(p.text)
                    }
                } else {
                    Text("—")
                        .font(.vazir(15, weight: .bold))
                        .foregroundColor(p.text)
                }
            }
            .financeField(skin: skin)

            FinanceSheetDateRow(
                label: store.t("bought_on"),
                iso: sinceISO,
                skin: skin,
                lang: store.lang,
                faDigits: store.faDigits
            ) {
                withAnimation(.easeOut(duration: 0.2)) {
                    showDatePicker = true
                }
            }
        } else {
            EmptyStateView(text: store.t("pick_item"), skin: skin, verticalPadding: 14)
        }
    }

    @ViewBuilder
    private func manualSection(skin: AppSkin) -> some View {
        FinanceSheetTextFieldRow(
            label: store.t("name"),
            placeholder: store.t("asset_hint"),
            text: $manualName,
            skin: skin
        )

        FlowChipLayout(spacing: 6, rowSpacing: 6) {
            ForEach(AssetKind.manualKinds) { kind in
                let isSelected = (kind == manualKind)
                Button {
                    Haptics.selection()
                    manualKind = kind
                } label: {
                    HStack(spacing: 6) {
                        AppIconView(
                            name: AppIcons.forAsset(kind: kind),
                            size: 14,
                            strokeWidth: 1.8
                        )
                        Text(store.t(kind.localizationKey))
                            .lineLimit(1)
                    }
                    .financeChip(skin: skin, selected: isSelected)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)

        FinanceSheetAmountFieldRow(
            label: store.t("balance"),
            placeholder: store.unit.label(lang: store.lang),
            text: $balanceText,
            skin: skin,
            lang: store.lang,
            faDigits: store.faDigits
        )
    }

    private func handleModeSwitch(to nextMode: Int, prices: [String: MarketPrice]) {
        guard nextMode == 0, selectedKey == nil, let editing else { return }
        if let guessed = MarketService.guessKey(from: editing.name),
           let meta = MarketService.item(for: guessed) {
            selectedKey = guessed
            group = meta.group
            if let price = prices[guessed], price.toman > 0 {
                let est = ((Double(editing.amount) / Double(price.toman)) * 100.0).rounded() / 100.0
                if est > 0 {
                    qtyText = Self.formatEditableQuantity(est)
                }
            }
        }
    }

    private func save() {
        guard canSave else { return }
        dismissSheetKeyboard()
        if mode == 0 {
            guard let key = selectedKey, parsedQuantity > 0 else { return }
            store.saveMarketAsset(
                editing: editing,
                marketKey: key,
                quantity: parsedQuantity,
                since: sinceISO,
                note: note
            )
        } else {
            let toman = Formatters.parseDisplayAmount(balanceText, unit: store.unit)
            store.saveManualAsset(
                editing: editing,
                name: manualName,
                kind: manualKind,
                amountToman: toman,
                note: note
            )
        }
        Haptics.success()
        dismiss()
    }

    private static func formatEditableQuantity(_ value: Double) -> String {
        let rounded = (value * 10000.0).rounded() / 10000.0
        guard rounded > 0 else { return "" }
        if rounded == rounded.rounded() {
            return String(Int64(rounded))
        }
        var s = String(format: "%.4f", rounded)
        while s.hasSuffix("0") { s.removeLast() }
        if s.hasSuffix(".") { s.removeLast() }
        return s
    }
}
