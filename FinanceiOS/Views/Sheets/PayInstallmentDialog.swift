import SwiftUI

// MARK: - Shared Internal Dialog Primitives

internal struct FinanceDialogCard<Content: View>: View {
    let skin: AppSkin
    private let content: Content

    init(skin: AppSkin, @ViewBuilder content: () -> Content) {
        self.skin = skin
        self.content = content()
    }

    var body: some View {
        let p = skin.palette
        let r = p.radii.dialog
        let shape = RoundedRectangle(cornerRadius: r, style: .continuous)

        VStack(alignment: .leading, spacing: 12) {
            content
        }
        .padding(22)
        .frame(maxWidth: 380, alignment: .leading)
        .background {
            if skin.isBrutal {
                shape
                    .fill(p.card)
                    .overlay(shape.strokeBorder(Color(hex: "#111111"), lineWidth: 2.5))
                    .shadow(color: Color(hex: "#111111"), radius: 0, x: 4, y: 4)
            } else if skin.isSoft {
                shape
                    .fill(p.card)
                    .shadow(color: p.softDarkShadow, radius: 10, x: 6, y: 6)
                    .shadow(color: p.softLightShadow, radius: 10, x: -6, y: -6)
            } else if skin.isGlass {
                shape
                    .fill(p.card)
                    .overlay(shape.strokeBorder(p.glassLine, lineWidth: 1))
                    .shadow(color: p.glassShadow, radius: 20, x: 0, y: 12)
            } else {
                shape
                    .fill(p.card)
                    .shadow(
                        color: Color.black.opacity(skin.isDark ? 0.45 : 0.16),
                        radius: 20,
                        x: 0,
                        y: 10
                    )
            }
        }
        .contentShape(shape)
    }
}

internal struct FinanceDialogActionButton: View {
    enum Role {
        case normal
        case primary
        case danger
    }

    let title: String
    let role: Role
    let skin: AppSkin
    var isDisabled: Bool = false
    let action: () -> Void

    var body: some View {
        let p = skin.palette
        let color: Color = {
            switch role {
            case .normal: return p.textSecondary
            case .primary: return p.accent
            case .danger: return p.negative
            }
        }()

        Button {
            action()
        } label: {
            Text(title)
                .font(.vazir(14, weight: role == .primary ? .bold : .medium))
                .foregroundColor(color)
                .padding(.vertical, 9)
                .padding(.horizontal, 14)
                .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.42 : 1.0)
    }
}

// MARK: - PayInstallmentDialog

/// Centered card dialog for paying, updating, or undoing a single loan installment.
public struct PayInstallmentDialog: View {
    public let installment: Installment
    public let lender: String
    public let onDismiss: () -> Void

    @EnvironmentObject private var store: AppStore

    @State private var amountText: String = ""
    @State private var dateISO: String
    @State private var selectedAccountId: Int64?
    @State private var showDatePicker: Bool = false
    @State private var didInit: Bool = false

    public init(
        installment: Installment,
        lender: String,
        onDismiss: @escaping () -> Void
    ) {
        self.installment = installment
        self.lender = lender
        self.onDismiss = onDismiss
        let initialDate: String
        if let paidDate = installment.paidDate, !paidDate.isEmpty {
            initialDate = paidDate
        } else {
            initialDate = JalaliCalendar.todayISO()
        }
        self._dateISO = State(initialValue: initialDate)
        self._selectedAccountId = State(initialValue: installment.accountId)
    }

    private var resolvedLender: String {
        lender.isEmpty ? installment.lender : lender
    }

    public var body: some View {
        let skin = store.skin
        let p = skin.palette
        let accounts = store.accounts()

        Group {
            if showDatePicker {
                JalaliDatePickerView(
                    initialISO: dateISO,
                    skin: skin,
                    lang: store.lang,
                    faDigits: store.faDigits,
                    allowClear: false,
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
                .frame(maxWidth: 380)
                .transition(.scale(scale: 0.96).combined(with: .opacity))
            } else {
                FinanceDialogCard(skin: skin) {
                    Text("\(resolvedLender) · \(store.t("inst_n", store.num(installment.seq)))")
                        .font(.vazirTitle)
                        .foregroundColor(p.text)
                        .lineLimit(2)

                    Text(
                        store.t(
                            "due_on",
                            store.dateLong(installment.dueDate),
                            store.money(installment.amount, withUnit: true)
                        )
                    )
                    .font(.vazirSubheadline)
                    .foregroundColor(p.textSecondary)

                    FinanceSheetAmountFieldRow(
                        label: store.t("paid_amount"),
                        placeholder: store.unit.label(lang: store.lang),
                        text: $amountText,
                        skin: skin,
                        lang: store.lang,
                        faDigits: store.faDigits
                    )

                    FinanceSheetDateRow(
                        label: store.t("pay_date"),
                        iso: dateISO,
                        skin: skin,
                        lang: store.lang,
                        faDigits: store.faDigits
                    ) {
                        withAnimation(.easeOut(duration: 0.18)) {
                            showDatePicker = true
                        }
                    }

                    if !accounts.isEmpty {
                        FlowChipLayout(spacing: 6, rowSpacing: 6) {
                            ForEach(accounts) { account in
                                let isSelected = (account.id == selectedAccountId)
                                Button {
                                    Haptics.selection()
                                    selectedAccountId = account.id
                                } label: {
                                    Text(account.displayName(lang: store.lang))
                                        .lineLimit(1)
                                        .financeChip(skin: skin, selected: isSelected)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    HStack(spacing: 4) {
                        if installment.paid > 0 {
                            FinanceDialogActionButton(
                                title: store.t("undo_pay"),
                                role: .danger,
                                skin: skin
                            ) {
                                dismissSheetKeyboard()
                                store.undoInstallmentPayment(id: installment.id)
                                Haptics.warning()
                                onDismiss()
                            }
                        }

                        Spacer(minLength: 4)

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
                            title: store.t("pay"),
                            role: .primary,
                            skin: skin
                        ) {
                            submitPayment()
                        }
                    }
                    .padding(.top, 4)
                }
                .transition(.scale(scale: 0.96).combined(with: .opacity))
            }
        }
        .environment(\.layoutDirection, store.lang.layoutDirection)
        .onAppear {
            guard !didInit else { return }
            didInit = true
            let startToman = installment.paid > 0 ? installment.paid : installment.amount
            let disp = store.unit.toDisplay(startToman)
            if disp > 0 {
                amountText = Formatters.groupNumber(disp, lang: store.lang, faDigits: store.faDigits)
            }
            if selectedAccountId == nil {
                selectedAccountId = store.accounts().first?.id
            }
        }
    }

    private func submitPayment() {
        dismissSheetKeyboard()
        let rawToman = Formatters.parseDisplayAmount(amountText, unit: store.unit)
        let clamped = max(Int64(0), min(rawToman, installment.amount))
        store.payInstallment(
            id: installment.id,
            paidToman: clamped,
            date: dateISO,
            accountId: selectedAccountId,
            note: installment.note
        )
        Haptics.success()
        onDismiss()
    }
}
