import SwiftUI

/// Loan creation & editing sheet with automatic installment schedule preview,
/// edit-only archive toggle, and warning delete confirmation.
public struct LoanSheet: View {
    public let editing: Loan?

    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    private enum DateTarget {
        case firstDue
        case taken
    }

    @State private var lender: String
    @State private var totalText: String = ""
    @State private var countText: String
    @State private var dueDayText: String
    @State private var firstDueISO: String
    @State private var takenISO: String
    @State private var note: String
    @State private var archived: Bool

    @State private var activeDateTarget: DateTarget? = nil
    @State private var showDeleteConfirm: Bool = false
    @State private var didInit: Bool = false

    public init(editing: Loan? = nil) {
        self.editing = editing
        let todayJ = JalaliCalendar.today()
        let nextMonth = JalaliCalendar.addMonths(year: todayJ.year, month: todayJ.month, delta: 1)
        let defaultFirstDue = JalaliCalendar.toGregorian(
            year: nextMonth.year,
            month: nextMonth.month,
            day: JalaliCalendar.clampDay(year: nextMonth.year, month: nextMonth.month, day: todayJ.day)
        )

        self._lender = State(initialValue: editing?.lender ?? "")
        self._countText = State(initialValue: editing.map { String($0.installmentCount) } ?? "")
        self._dueDayText = State(initialValue: String(editing?.dueDay ?? todayJ.day))
        self._firstDueISO = State(initialValue: editing?.firstDueDate ?? defaultFirstDue)
        self._takenISO = State(initialValue: editing?.takenDate ?? JalaliCalendar.todayISO())
        self._note = State(initialValue: editing?.note ?? "")
        self._archived = State(initialValue: editing?.archived ?? false)
    }

    private var totalToman: Int64 {
        Formatters.parseDisplayAmount(totalText, unit: store.unit)
    }

    private var parsedCount: Int {
        let digitsOnly = Formatters.toLatinDigits(countText).filter { $0 >= "0" && $0 <= "9" }
        return Int(digitsOnly) ?? 0
    }

    private var parsedDueDay: Int {
        let digitsOnly = Formatters.toLatinDigits(dueDayText).filter { $0 >= "0" && $0 <= "9" }
        let raw = Int(digitsOnly) ?? 1
        return max(1, min(31, raw))
    }

    private var isValid: Bool {
        !lender.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && totalToman > 0
            && (1...600).contains(parsedCount)
    }

    public var body: some View {
        let skin = store.skin
        let p = skin.palette
        let dueDayPlaceholder = Formatters.digits("1–31", lang: store.lang, faDigits: store.faDigits)

        ZStack {
            FinanceSheetBackdrop(skin: skin)

            VStack(spacing: 0) {
                FinanceSheetHeader(
                    title: store.t(editing != nil ? "edit_loan" : "new_loan"),
                    skin: skin,
                    onClose: { dismiss() }
                )

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 12) {
                        FinanceSheetTextFieldRow(
                            label: store.t("lender"),
                            placeholder: store.t("lender_hint"),
                            text: $lender,
                            skin: skin
                        )

                        VStack(alignment: .leading, spacing: 6) {
                            FinanceSheetAmountFieldRow(
                                label: store.t("loan_total"),
                                placeholder: store.unit.label(lang: store.lang),
                                text: $totalText,
                                skin: skin,
                                lang: store.lang,
                                faDigits: store.faDigits
                            )

                            Text(store.t("loan_total_help"))
                                .font(.vazirCaption)
                                .foregroundColor(p.muted)
                                .padding(.horizontal, 6)
                        }

                        FinanceSheetTextFieldRow(
                            label: store.t("inst_count"),
                            placeholder: "",
                            text: $countText,
                            skin: skin,
                            keyboardType: .numberPad,
                            onTextChange: { raw in
                                let clean = String(
                                    Formatters.toLatinDigits(raw)
                                        .filter { $0 >= "0" && $0 <= "9" }
                                        .prefix(3)
                                )
                                let display = Formatters.digits(clean, lang: store.lang, faDigits: store.faDigits)
                                if countText != display {
                                    countText = display
                                }
                            }
                        )

                        FinanceSheetTextFieldRow(
                            label: store.t("due_day"),
                            placeholder: dueDayPlaceholder,
                            text: $dueDayText,
                            skin: skin,
                            keyboardType: .numberPad,
                            onTextChange: { raw in
                                let clean = String(
                                    Formatters.toLatinDigits(raw)
                                        .filter { $0 >= "0" && $0 <= "9" }
                                        .prefix(2)
                                )
                                let display = Formatters.digits(clean, lang: store.lang, faDigits: store.faDigits)
                                if dueDayText != display {
                                    dueDayText = display
                                }
                            }
                        )

                        FinanceSheetDateRow(
                            label: store.t("first_due"),
                            iso: firstDueISO,
                            skin: skin,
                            lang: store.lang,
                            faDigits: store.faDigits
                        ) {
                            withAnimation(.easeOut(duration: 0.2)) {
                                activeDateTarget = .firstDue
                            }
                        }

                        FinanceSheetDateRow(
                            label: store.t("taken_date"),
                            iso: takenISO,
                            skin: skin,
                            lang: store.lang,
                            faDigits: store.faDigits
                        ) {
                            withAnimation(.easeOut(duration: 0.2)) {
                                activeDateTarget = .taken
                            }
                        }

                        FinanceSheetTextFieldRow(
                            label: store.t("note"),
                            placeholder: store.t("optional"),
                            text: $note,
                            skin: skin
                        )

                        HStack(spacing: 8) {
                            if totalToman > 0 && parsedCount > 0 {
                                Text(store.t("per_inst"))
                                    .font(.vazirSubheadline)
                                    .foregroundColor(p.textSecondary)
                                Spacer(minLength: 8)
                                BiDiNumberText(
                                    store.money(totalToman / Int64(parsedCount), withUnit: true),
                                    font: .vazir(15, weight: .bold),
                                    color: p.text
                                )
                            } else {
                                Text(store.t("per_inst"))
                                    .font(.vazirFootnote)
                                    .foregroundColor(p.muted)
                                Spacer()
                            }
                        }
                        .financeField(skin: skin)

                        if editing != nil {
                            HStack(spacing: 12) {
                                Text(store.t("archive_loan"))
                                    .font(.vazirBody)
                                    .foregroundColor(p.text)
                                    .frame(maxWidth: .infinity, alignment: .leading)

                                FinanceToggle(isOn: $archived, skin: skin)
                            }
                            .padding(.vertical, 4)
                            .padding(.horizontal, 4)

                            Button {
                                Haptics.warning()
                                dismissSheetKeyboard()
                                showDeleteConfirm = true
                            } label: {
                                HStack(spacing: 8) {
                                    AppIconView(name: "trash", size: 17, strokeWidth: 1.8)
                                    Text(store.t("delete_loan"))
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
                    .disabled(!isValid)
                }
            }

            if let target = activeDateTarget {
                FinanceDatePickerOverlay(
                    initialISO: target == .firstDue ? firstDueISO : takenISO,
                    skin: skin,
                    lang: store.lang,
                    faDigits: store.faDigits,
                    onSelect: { picked in
                        if target == .firstDue {
                            firstDueISO = picked
                        } else {
                            takenISO = picked
                        }
                        withAnimation(.easeOut(duration: 0.18)) {
                            activeDateTarget = nil
                        }
                    },
                    onCancel: {
                        withAnimation(.easeOut(duration: 0.18)) {
                            activeDateTarget = nil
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
            if let editing, editing.totalAmount > 0 {
                let disp = store.unit.toDisplay(editing.totalAmount)
                totalText = Formatters.groupNumber(disp, lang: store.lang, faDigits: store.faDigits)
            }
            if !countText.isEmpty {
                countText = Formatters.digits(countText, lang: store.lang, faDigits: store.faDigits)
            }
            if !dueDayText.isEmpty {
                dueDayText = Formatters.digits(dueDayText, lang: store.lang, faDigits: store.faDigits)
            }
        }
        .alert(store.t("delete_loan_q"), isPresented: $showDeleteConfirm) {
            Button(store.t("cancel"), role: .cancel) {}
            Button(store.t("delete"), role: .destructive) {
                if let editing {
                    store.deleteLoan(id: editing.id)
                    Haptics.warning()
                    dismiss()
                }
            }
        } message: {
            Text(store.t("delete_loan_help"))
        }
    }

    private func save() {
        guard isValid else { return }
        dismissSheetKeyboard()
        store.saveLoan(
            editing: editing,
            lender: lender,
            totalToman: totalToman,
            count: parsedCount,
            dueDay: parsedDueDay,
            firstDue: firstDueISO,
            taken: takenISO,
            note: note,
            archived: archived
        )
        Haptics.success()
        dismiss()
    }
}
