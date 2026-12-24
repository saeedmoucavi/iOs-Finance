import SwiftUI
import UIKit

// MARK: - Shared Internal Sheet Primitives

@MainActor
internal func dismissSheetKeyboard() {
    UIApplication.shared.sendAction(
        #selector(UIResponder.resignFirstResponder),
        to: nil,
        from: nil,
        for: nil
    )
}

internal struct FinanceSheetBackdrop: View {
    let skin: AppSkin

    var body: some View {
        let p = skin.palette
        ZStack {
            if skin.isGlass {
                SkinWallpaperView(skin: skin)
                p.card
                    .opacity(skin.isDark ? 0.58 : 0.78)
                    .ignoresSafeArea()
            } else {
                p.card.ignoresSafeArea()
            }
        }
    }
}

internal struct FinanceSheetHeader: View {
    let title: String
    let skin: AppSkin
    let onClose: () -> Void

    var body: some View {
        let p = skin.palette
        VStack(spacing: 10) {
            Capsule()
                .fill(p.hairline)
                .frame(width: 40, height: 4)
                .padding(.top, 10)

            HStack(spacing: 10) {
                Text(title)
                    .font(.vazirTitle)
                    .foregroundColor(p.text)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    Haptics.light()
                    dismissSheetKeyboard()
                    onClose()
                } label: {
                    AppIconView(name: "close", size: 15, strokeWidth: 1.9)
                }
                .financeRingButton(skin: skin, size: 30)
            }
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 10)
    }
}

internal struct FinanceSheetFooter<Content: View>: View {
    let skin: AppSkin
    private let content: Content

    init(skin: AppSkin, @ViewBuilder content: () -> Content) {
        self.skin = skin
        self.content = content()
    }

    var body: some View {
        let p = skin.palette
        VStack(spacing: 0) {
            if !skin.isSoft {
                Rectangle()
                    .fill(p.divider)
                    .frame(height: 1)
            }
            content
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 14)
        }
        .background(
            Group {
                if skin.isGlass {
                    p.card.opacity(skin.isDark ? 0.78 : 0.90)
                } else {
                    p.card
                }
            }
            .ignoresSafeArea(edges: .bottom)
        )
    }
}

internal struct FinanceSheetTextFieldRow: View {
    let label: String
    let placeholder: String
    @Binding var text: String
    let skin: AppSkin
    var keyboardType: UIKeyboardType = .default
    var submitLabel: SubmitLabel = .done
    var onTextChange: ((String) -> Void)? = nil

    var body: some View {
        let p = skin.palette
        HStack(spacing: 8) {
            Text(label)
                .font(.vazirFootnote)
                .foregroundColor(p.muted)
                .frame(width: 78, alignment: .leading)
                .lineLimit(1)
                .minimumScaleFactor(0.85)

            TextField(
                "",
                text: $text,
                prompt: Text(placeholder).foregroundColor(p.muted.opacity(0.6))
            )
            .font(.vazirInput)
            .foregroundColor(p.text)
            .keyboardType(keyboardType)
            .submitLabel(submitLabel)
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .onChange(of: text) { newValue in
                onTextChange?(newValue)
            }
        }
        .financeField(skin: skin)
    }
}

internal struct FinanceSheetAmountFieldRow: View {
    let label: String
    let placeholder: String
    @Binding var text: String
    let skin: AppSkin
    let lang: AppLanguage
    let faDigits: Bool

    var body: some View {
        FinanceSheetTextFieldRow(
            label: label,
            placeholder: placeholder,
            text: $text,
            skin: skin,
            keyboardType: .numberPad,
            onTextChange: { raw in
                let clean = Formatters.sanitizeAmountDigits(raw, maxLength: 15)
                let formatted: String
                if let val = Int64(clean), val > 0 {
                    formatted = Formatters.groupNumber(val, lang: lang, faDigits: faDigits)
                } else {
                    formatted = ""
                }
                if text != formatted {
                    text = formatted
                }
            }
        )
    }
}

internal struct FinanceSheetDateRow: View {
    let label: String
    let iso: String?
    let skin: AppSkin
    let lang: AppLanguage
    let faDigits: Bool
    let onTap: () -> Void

    private var displayValue: String {
        guard let iso, !iso.isEmpty else {
            return L.t("none", lang: lang)
        }
        let formatted = Formatters.formatDateLong(iso, lang: lang, faDigits: faDigits)
        if iso == JalaliCalendar.todayISO() {
            return "\(formatted) · \(L.t("today", lang: lang))"
        }
        return formatted
    }

    var body: some View {
        let p = skin.palette
        Button {
            Haptics.light()
            dismissSheetKeyboard()
            onTap()
        } label: {
            HStack(spacing: 8) {
                Text(label)
                    .font(.vazirFootnote)
                    .foregroundColor(p.muted)
                    .frame(width: 78, alignment: .leading)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                Text(displayValue)
                    .font(.vazir(15, weight: .medium))
                    .foregroundColor((iso?.isEmpty == false) ? p.text : p.muted)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)

                AppIconView(name: "calendar", size: 16, strokeWidth: 1.8, color: p.muted)
            }
            .financeField(skin: skin)
        }
        .buttonStyle(.plain)
    }
}

internal struct FinanceDatePickerOverlay: View {
    let initialISO: String?
    let skin: AppSkin
    let lang: AppLanguage
    let faDigits: Bool
    var allowClear: Bool = false
    let onSelect: (String) -> Void
    var onClear: (() -> Void)? = nil
    let onCancel: () -> Void

    var body: some View {
        ZStack {
            skin.palette.scrim
                .ignoresSafeArea()
                .onTapGesture {
                    onCancel()
                }

            JalaliDatePickerView(
                initialISO: initialISO,
                skin: skin,
                lang: lang,
                faDigits: faDigits,
                allowClear: allowClear,
                onSelect: onSelect,
                onClear: onClear,
                onCancel: onCancel
            )
            .frame(maxWidth: 380)
            .padding(20)
            .transition(.scale(scale: 0.94).combined(with: .opacity))
        }
    }
}

// MARK: - QuickAddSheet

/// Quick-add sheet for Expense, Income, or Installment Payment with embedded 3x4 numeric keypad.
public struct QuickAddSheet: View {
    public let initialKind: TxKind
    public let editing: Transaction?
    public let pendingQueue: Bool

    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var mode: Int
    @State private var digits: String = ""
    @State private var selectedCategoryId: Int64?
    @State private var showAllCategories: Bool = false
    @State private var isPendingSms: Bool = false
    @State private var selectedInstallment: Installment?
    @State private var selectedAccountId: Int64?
    @State private var dateISO: String
    @State private var note: String
    @State private var showDatePicker: Bool = false
    @State private var showDeleteConfirm: Bool = false
    @State private var didInit: Bool = false

    public init(initialKind: TxKind = .expense, editing: Transaction? = nil, pendingQueue: Bool = false) {
        self.initialKind = initialKind
        self.editing = editing
        self.pendingQueue = pendingQueue
        let startMode: Int
        if let editing {
            startMode = editing.kind == .income ? 1 : 0
        } else {
            startMode = initialKind == .income ? 1 : 0
        }
        self._mode = State(initialValue: startMode)
        self._selectedCategoryId = State(initialValue: editing?.categoryId)
        self._selectedAccountId = State(initialValue: editing?.accountId)
        self._dateISO = State(initialValue: editing?.date ?? JalaliCalendar.todayISO())
        self._note = State(initialValue: editing?.note ?? "")
    }

    private var activeKind: TxKind {
        mode == 1 ? .income : .expense
    }

    private var rawDisplayAmount: Int64 {
        Int64(digits) ?? 0
    }

    private var parsedToman: Int64 {
        store.unit.fromDisplay(rawDisplayAmount)
    }

    private var amountDisplayText: String {
        if rawDisplayAmount > 0 {
            return Formatters.groupNumber(rawDisplayAmount, lang: store.lang, faDigits: store.faDigits)
        }
        return store.num(0)
    }

    private var amountSubtitleText: String {
        let unitLabel = store.unit.label(lang: store.lang)
        if rawDisplayAmount >= 1000 {
            return "\(store.compact(parsedToman)) \(unitLabel)"
        }
        return unitLabel
    }

    private var canSave: Bool {
        rawDisplayAmount > 0
            && parsedToman > 0
            && (mode != 2 || selectedInstallment != nil)
            && (!isPendingSms || selectedCategoryId != nil)
    }

    private var headerTitle: String {
        if isPendingSms {
            let left = pendingQueue ? store.pendingSmsCount() : 0
            return left > 1
                ? "\(store.t("complete_sms_tx")) (\(store.num(left)))"
                : store.t("complete_sms_tx")
        }
        return store.t(editing != nil ? "edit_tx" : "new_tx")
    }

    private var modeOptions: [(value: Int, label: String)] {
        if editing != nil {
            return [
                (0, store.t("expense")),
                (1, store.t("income"))
            ]
        }
        return [
            (0, store.t("expense")),
            (1, store.t("income")),
            (2, store.t("pay_inst"))
        ]
    }

    public var body: some View {
        let skin = store.skin
        let p = skin.palette
        let accounts = store.accounts()

        ZStack {
            FinanceSheetBackdrop(skin: skin)

            VStack(spacing: 0) {
                FinanceSheetHeader(
                    title: headerTitle,
                    skin: skin,
                    onClose: { dismiss() }
                )

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 12) {
                        SegmentedBar(
                            options: modeOptions,
                            selection: $mode,
                            skin: skin
                        ) { _ in
                            selectedInstallment = nil
                            if !isPendingSms {
                                showAllCategories = false
                            } else {
                                selectedCategoryId = nil
                            }
                            syncCategorySelection()
                        }

                        VStack(spacing: 2) {
                            BiDiNumberText(
                                amountDisplayText,
                                font: .vazirKeypadAmount,
                                color: p.text,
                                lineLimit: 1,
                                minimumScaleFactor: 0.55
                            )
                            Text(amountSubtitleText)
                                .font(.vazirFootnote)
                                .foregroundColor(p.muted)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)

                        if mode == 2 {
                            installmentsSection(skin: skin, palette: p)
                        } else {
                            categoriesSection(skin: skin)
                        }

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
                                Text(store.t("method"))
                                    .font(.vazirFootnote)
                                    .foregroundColor(p.muted)
                                    .padding(.top, 8)

                                FlowChipLayout(spacing: 6, rowSpacing: 6) {
                                    ForEach(accounts) { account in
                                        let isSelected = account.id == selectedAccountId
                                        Button {
                                            Haptics.selection()
                                            selectedAccountId = account.id
                                        } label: {
                                            Text(account.displayName(lang: store.lang))
                                                .financeChip(skin: skin, selected: isSelected)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }

                        if mode != 2 {
                            FinanceSheetTextFieldRow(
                                label: store.t("note"),
                                placeholder: store.t("optional"),
                                text: $note,
                                skin: skin
                            )
                        }

                        CustomAmountKeypad(
                            digits: $digits,
                            maxDigits: 13,
                            skin: skin,
                            lang: store.lang,
                            faDigits: store.faDigits
                        )
                        .padding(.top, 2)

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
                            .padding(.top, 2)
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
                    initialISO: dateISO,
                    skin: skin,
                    lang: store.lang,
                    faDigits: store.faDigits,
                    onSelect: { picked in
                        dateISO = picked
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
            if let editing {
                let disp = store.unit.toDisplay(editing.amount)
                digits = disp > 0 ? String(disp) : ""
                let pending = editing.kind == .expense && editing.categoryId == nil && store.isPendingSmsTx(id: editing.id)
                isPendingSms = pending
                showAllCategories = pending
                selectedCategoryId = pending ? nil : editing.categoryId
                selectedAccountId = editing.accountId
            } else {
                selectedAccountId = store.accounts().first?.id
            }
            syncCategorySelection()
        }
        .alert(store.t("delete_tx_q"), isPresented: $showDeleteConfirm) {
            Button(store.t("cancel"), role: .cancel) {}
            Button(store.t("delete"), role: .destructive) {
                if let editing {
                    store.deleteTransaction(id: editing.id)
                    Haptics.warning()
                    dismiss()
                    if pendingQueue && store.pendingSmsCount() > 0 {
                        DispatchQueue.main.async {
                            store.openPendingSmsQueue()
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func categoriesSection(skin: AppSkin) -> some View {
        let p = skin.palette
        let cats = store.sortedCategoriesForQuickAdd(kind: activeKind)
        let effectiveCatId: Int64? = {
            if isPendingSms {
                return cats.contains(where: { $0.id == selectedCategoryId }) ? selectedCategoryId : nil
            }
            return cats.contains(where: { $0.id == selectedCategoryId }) ? selectedCategoryId : cats.first?.id
        }()
        let shown: [Category] = {
            var base = (showAllCategories || isPendingSms) ? cats : Array(cats.prefix(3))
            if let cid = effectiveCatId,
               !base.contains(where: { $0.id == cid }),
               let match = cats.first(where: { $0.id == cid }) {
                base.append(match)
            }
            return base
        }()

        VStack(alignment: .leading, spacing: 8) {
            if isPendingSms {
                Text(store.t("pick_category_hint"))
                    .font(.vazir(12, weight: .semibold))
                    .foregroundColor(p.gold)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }

            FlowChipLayout(spacing: 6, rowSpacing: 6) {
                ForEach(shown) { cat in
                    let isSelected = (cat.id == effectiveCatId)
                    Button {
                        Haptics.selection()
                        selectedCategoryId = cat.id
                        if !isPendingSms {
                            withAnimation(.easeOut(duration: 0.18)) {
                                showAllCategories = false
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            AppIconView(
                                name: AppIcons.forCategory(nameFa: cat.nameFa, nameEn: cat.nameEn, kind: cat.kind),
                                size: 14,
                                strokeWidth: 1.8
                            )
                            Text(cat.displayName(lang: store.lang))
                                .lineLimit(1)
                        }
                        .financeChip(skin: skin, selected: isSelected)
                    }
                    .buttonStyle(.plain)
                }

                if !isPendingSms && cats.count > 3 {
                    Button {
                        Haptics.light()
                        withAnimation(.easeOut(duration: 0.2)) {
                            showAllCategories.toggle()
                        }
                    } label: {
                        HStack(spacing: 6) {
                            AppIconView(
                                name: showAllCategories ? "up" : "more",
                                size: 14,
                                strokeWidth: 1.8
                            )
                            Text(store.t(showAllCategories ? "fewer_cats" : "other_cats"))
                                .lineLimit(1)
                        }
                        .financeChip(skin: skin, selected: false)
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private func installmentsSection(skin: AppSkin, palette p: ThemePalette) -> some View {
        let list = store.nextOpenInstallments()
        if list.isEmpty {
            EmptyStateView(text: store.t("no_open_inst"), skin: skin, verticalPadding: 14)
        } else {
            let rowRadius: CGFloat = skin.isBrutal ? 12 : 18
            VStack(spacing: 8) {
                ForEach(list) { inst in
                    let isSelected = (selectedInstallment?.id == inst.id)
                    let shape = RoundedRectangle(cornerRadius: rowRadius, style: .continuous)
                    Button {
                        Haptics.selection()
                        selectedInstallment = inst
                        let remDisplay = store.unit.toDisplay(inst.remaining)
                        digits = remDisplay > 0 ? String(String(remDisplay).prefix(13)) : ""
                    } label: {
                        HStack(spacing: 10) {
                            RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                                .fill(LoanOrbs.color(for: inst.loanId, isDark: skin.isDark))
                                .frame(width: 18, height: 18)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(inst.lender)
                                    .font(.vazir(13, weight: .semibold))
                                    .foregroundColor(p.text)
                                    .lineLimit(1)

                                Text("\(store.t("inst_n", store.num(inst.seq))) · \(store.dayMonth(inst.dueDate))")
                                    .font(.vazirCaption)
                                    .foregroundColor(p.muted)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            BiDiNumberText(
                                store.money(inst.remaining),
                                font: .vazir(13, weight: .bold),
                                color: p.text
                            )
                        }
                        .padding(.vertical, 10)
                        .padding(.horizontal, 12)
                        .background {
                            if skin.isSoft && isSelected {
                                SoftPressedBackground(palette: p, cornerRadius: rowRadius)
                            } else {
                                shape
                                    .fill(isSelected ? p.field : Color.clear)
                                    .overlay(
                                        shape.strokeBorder(
                                            isSelected ? p.accent : (skin.isBrutal ? Color(hex: "#111111") : p.divider),
                                            lineWidth: skin.isBrutal ? 2 : (isSelected ? 1.5 : 1)
                                        )
                                    )
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func syncCategorySelection() {
        guard mode != 2, !isPendingSms else { return }
        let cats = store.sortedCategoriesForQuickAdd(kind: activeKind)
        if !cats.contains(where: { $0.id == selectedCategoryId }) {
            selectedCategoryId = cats.first?.id
        }
    }

    private func save() {
        guard canSave else { return }
        dismissSheetKeyboard()
        if mode == 2 {
            guard let inst = selectedInstallment else { return }
            store.addQuickInstallmentPayment(
                installmentId: inst.id,
                additionalToman: parsedToman,
                date: dateISO,
                accountId: selectedAccountId
            )
        } else {
            let cats = store.sortedCategoriesForQuickAdd(kind: activeKind)
            let resolvedCatId = cats.contains(where: { $0.id == selectedCategoryId })
                ? selectedCategoryId
                : (isPendingSms ? nil : cats.first?.id)
            store.saveTransaction(
                editingId: editing?.id,
                kind: activeKind,
                date: dateISO,
                amountToman: parsedToman,
                categoryId: resolvedCatId,
                accountId: selectedAccountId,
                note: note
            )
        }
        Haptics.success()
        dismiss()
        if pendingQueue && store.pendingSmsCount() > 0 {
            DispatchQueue.main.async {
                store.openPendingSmsQueue()
            }
        }
    }
}
