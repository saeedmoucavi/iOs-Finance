import SwiftUI

/// Debt / credit creation & editing sheet (I lent / I borrowed) with optional due date & delete confirm.
public struct DebtSheet: View {
    public let editing: Debt?
    public let defaultDirection: DebtDirection

    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    private enum DateTarget {
        case date
        case due
    }

    @State private var direction: DebtDirection
    @State private var person: String
    @State private var amountText: String = ""
    @State private var dateISO: String
    @State private var dueISO: String?
    @State private var note: String

    @State private var activeDateTarget: DateTarget? = nil
    @State private var showDeleteConfirm: Bool = false
    @State private var didInit: Bool = false

    public init(editing: Debt? = nil, defaultDirection: DebtDirection = .receivable) {
        self.editing = editing
        self.defaultDirection = defaultDirection
        self._direction = State(initialValue: editing?.direction ?? defaultDirection)
        self._person = State(initialValue: editing?.counterparty ?? "")
        self._dateISO = State(initialValue: editing?.date ?? JalaliCalendar.todayISO())
        self._dueISO = State(initialValue: editing?.dueDate)
        self._note = State(initialValue: editing?.note ?? "")
    }

    private var parsedToman: Int64 {
        Formatters.parseDisplayAmount(amountText, unit: store.unit)
    }

    private var canSave: Bool {
        !person.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && parsedToman > 0
    }

    public var body: some View {
        let skin = store.skin
        let p = skin.palette

        ZStack {
            FinanceSheetBackdrop(skin: skin)

            VStack(spacing: 0) {
                FinanceSheetHeader(
                    title: store.t(editing != nil ? "edit_debt" : "new_debt"),
                    skin: skin,
                    onClose: { dismiss() }
                )

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 12) {
                        SegmentedBar(
                            options: [
                                (DebtDirection.receivable, store.t("i_lent")),
                                (DebtDirection.payable, store.t("i_borrowed"))
                            ],
                            selection: $direction,
                            skin: skin
                        )

                        FinanceSheetTextFieldRow(
                            label: store.t("person"),
                            placeholder: store.t("person_hint"),
                            text: $person,
                            skin: skin
                        )

                        FinanceSheetAmountFieldRow(
                            label: store.t("amount"),
                            placeholder: store.unit.label(lang: store.lang),
                            text: $amountText,
                            skin: skin,
                            lang: store.lang,
                            faDigits: store.faDigits
                        )

                        FinanceSheetDateRow(
                            label: store.t("date"),
                            iso: dateISO,
                            skin: skin,
                            lang: store.lang,
                            faDigits: store.faDigits
                        ) {
                            withAnimation(.easeOut(duration: 0.2)) {
                                activeDateTarget = .date
                            }
                        }

                        FinanceSheetDateRow(
                            label: store.t("due_date"),
                            iso: dueISO,
                            skin: skin,
                            lang: store.lang,
                            faDigits: store.faDigits
                        ) {
                            withAnimation(.easeOut(duration: 0.2)) {
                                activeDateTarget = .due
                            }
                        }

                        if dueISO != nil {
                            Button {
                                Haptics.light()
                                dueISO = nil
                            } label: {
                                Text(store.t("clear_date"))
                                    .font(.vazirFootnote)
                                    .foregroundColor(p.textSecondary)
                                    .padding(.vertical, 4)
                                    .padding(.horizontal, 8)
                            }
                            .buttonStyle(.plain)
                        }

                        FinanceSheetTextFieldRow(
                            label: store.t("note"),
                            placeholder: store.t("optional"),
                            text: $note,
                            skin: skin
                        )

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

            if let target = activeDateTarget {
                FinanceDatePickerOverlay(
                    initialISO: target == .date ? dateISO : dueISO,
                    skin: skin,
                    lang: store.lang,
                    faDigits: store.faDigits,
                    allowClear: target == .due && dueISO != nil,
                    onSelect: { picked in
                        if target == .date {
                            dateISO = picked
                        } else {
                            dueISO = picked
                        }
                        withAnimation(.easeOut(duration: 0.18)) {
                            activeDateTarget = nil
                        }
                    },
                    onClear: target == .due ? {
                        dueISO = nil
                        withAnimation(.easeOut(duration: 0.18)) {
                            activeDateTarget = nil
                        }
                    } : nil,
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
            if let editing, editing.amount > 0 {
                let disp = store.unit.toDisplay(editing.amount)
                amountText = Formatters.groupNumber(disp, lang: store.lang, faDigits: store.faDigits)
            }
        }
        .alert(store.t("delete_q"), isPresented: $showDeleteConfirm) {
            Button(store.t("cancel"), role: .cancel) {}
            Button(store.t("delete"), role: .destructive) {
                if let editing {
                    store.deleteDebt(id: editing.id)
                    Haptics.warning()
                    dismiss()
                }
            }
        }
    }

    private func save() {
        guard canSave else { return }
        dismissSheetKeyboard()
        store.saveDebt(
            editing: editing,
            direction: direction,
            counterparty: person,
            amountToman: parsedToman,
            date: dateISO,
            dueDate: dueISO,
            note: note
        )
        Haptics.success()
        dismiss()
    }
}
