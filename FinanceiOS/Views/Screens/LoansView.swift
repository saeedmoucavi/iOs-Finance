import SwiftUI

/// Loans sub-screen: 3-column summary strip and expandable loan cards with installments.
public struct LoansView: View {
    @EnvironmentObject var store: AppStore
    @State private var didInitializeExpansion = false

    public init() {}

    public var body: some View {
        let skin = store.skin
        let p = skin.palette
        let isRTL = store.lang.isRTL
        let loans = store.loans()
        let totals = store.loanTotalsCurrentMonth()
        let todayISO = JalaliCalendar.todayISO()
        let hasArchived = store.db.loans(includeArchived: true).contains(where: \.archived)

        ZStack {
            SkinWallpaperView(skin: skin)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    TopBarHeader(
                        title: store.t("nav_loans"),
                        skin: skin,
                        isRTL: isRTL,
                        onBack: { store.pop() }
                    ) {
                        HStack(spacing: 8) {
                            Button {
                                Haptics.light()
                                store.push(.loanPlan)
                            } label: {
                                AppIconView(name: "calendar", size: 17, strokeWidth: 1.8)
                            }
                            .financeRingButton(skin: skin, size: 36)
                            .accessibilityLabel(store.t("loan_plan"))

                            Button {
                                Haptics.light()
                                store.presentLoanForm()
                            } label: {
                                AppIconView(name: "plus", size: 17, strokeWidth: 1.9)
                            }
                            .financeRingButton(skin: skin, size: 36)
                            .accessibilityLabel(store.t("new_loan"))
                        }
                    }

                    // 3-column Hero Strip (Remaining, Due This Month, Active Count)
                    heroStrip(totals: totals, skin: skin)
                        .staggeredAppear(index: 0)

                    if loans.isEmpty {
                        EmptyStateView(
                            text: store.t("no_loans_long"),
                            skin: skin,
                            icon: "bank"
                        )
                    } else {
                        ForEach(Array(loans.enumerated()), id: \.element.id) { index, loan in
                            loanCard(loan: loan, todayISO: todayISO, skin: skin)
                                .staggeredAppear(index: min(index + 1, 6))
                        }
                    }

                    if hasArchived || store.showArchivedLoans {
                        Button {
                            Haptics.selection()
                            withAnimation(.easeInOut(duration: 0.2)) {
                                store.showArchivedLoans.toggle()
                            }
                        } label: {
                            Text(store.t(store.showArchivedLoans ? "hide_archived" : "show_archived"))
                                .font(.vazir(12.5, weight: .medium))
                                .foregroundColor(p.textSecondary)
                                .padding(.vertical, 6)
                                .padding(.horizontal, 12)
                        }
                        .buttonStyle(.plain)
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .onAppear {
            if !didInitializeExpansion {
                didInitializeExpansion = true
                if store.expandedLoanId == nil {
                    store.expandedLoanId = store.loans().first?.id
                }
            }
        }
    }

    // MARK: - Hero Strip

    @ViewBuilder
    private func heroStrip(totals: LoanTotals, skin: AppSkin) -> some View {
        let p = skin.palette
        HStack(spacing: 12) {
            heroCell(
                label: store.t("remaining_total"),
                value: store.compact(totals.remaining),
                palette: p
            )
            .frame(maxWidth: .infinity, alignment: .leading)

            heroCell(
                label: store.t("this_month"),
                value: store.compact(totals.dueThisMonth),
                palette: p
            )
            .frame(maxWidth: .infinity, alignment: .leading)

            heroCell(
                label: store.t("active_loans"),
                value: store.num(totals.activeCount),
                palette: p
            )
            .frame(minWidth: 56, alignment: .leading)
        }
        .financeHeroCard(skin: skin, padding: 15)
    }

    private func heroCell(label: String, value: String, palette p: ThemePalette) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.vazirCaption)
                .foregroundColor(p.heroMuted)
                .lineLimit(1)
            BiDiNumberText(
                value,
                font: .vazir(17, weight: .semibold),
                color: p.heroInk
            )
        }
    }

    // MARK: - Loan Card

    @ViewBuilder
    private func loanCard(loan: Loan, todayISO: String, skin: AppSkin) -> some View {
        let p = skin.palette
        let isOpen = (store.expandedLoanId == loan.id)
        let frac = loan.progress
        let pctText = store.pct(Int(floor(frac * 100.0)))

        let subtitle: String = {
            if isOpen {
                return store.t("monthly_inst", store.money(loan.installmentAmount), store.num(loan.dueDay))
            }
            var base = store.t("x_of_y", store.num(loan.doneCount), store.num(loan.totalCount))
            if let next = loan.nextDueDate, !next.isEmpty {
                base += " · " + store.t("next_on", store.dayMonth(next))
            }
            return base
        }()

        VStack(alignment: .leading, spacing: 0) {
            Button {
                Haptics.selection()
                withAnimation(.easeInOut(duration: 0.22)) {
                    store.expandedLoanId = isOpen ? nil : loan.id
                }
            } label: {
                HStack(spacing: 10) {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(LoanOrbs.color(for: loan.id, isDark: skin.isDark))
                        .overlay(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .strokeBorder(
                                    skin.isBrutal ? Color(hex: "#111111") : .clear,
                                    lineWidth: skin.isBrutal ? 1.5 : 0
                                )
                        )
                        .frame(width: 22, height: 22)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(loan.lender)
                                .font(.vazir(14.5, weight: .bold))
                                .foregroundColor(p.text)
                                .lineLimit(1)

                            if loan.archived {
                                Text(store.t("archived"))
                                    .font(.vazir(10.5, weight: .semibold))
                                    .foregroundColor(p.muted)
                                    .padding(.vertical, 2)
                                    .padding(.horizontal, 7)
                                    .background(
                                        Capsule().fill(p.field)
                                    )
                            }
                        }

                        Text(subtitle)
                            .font(.vazirCaption)
                            .foregroundColor(p.muted)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    MiniRingView(
                        fraction: frac,
                        size: isOpen ? 46 : 40,
                        label: isOpen ? pctText : nil,
                        skin: skin
                    )
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isOpen {
                expandedBody(loan: loan, todayISO: todayISO, skin: skin)
            }
        }
        .financeCard(skin: skin, padding: 14)
    }

    @ViewBuilder
    private func expandedBody(loan: Loan, todayISO: String, skin: AppSkin) -> some View {
        let p = skin.palette
        let insts = store.installments(loanId: loan.id)
        let firstOpenIdx = insts.firstIndex(where: { !$0.isPaid })
        let firstOpenId = firstOpenIdx.map { insts[$0].id }
        let showAll = store.showAllInstallmentsLoanIds.contains(loan.id)

        let visible: [Installment] = {
            guard !showAll && insts.count > 5 else { return insts }
            let rawStart = firstOpenIdx.map { $0 - 1 } ?? (insts.count - 3)
            let from = max(0, min(rawStart, insts.count - 4))
            return Array(insts[from..<min(insts.count, from + 4)])
        }()

        VStack(alignment: .leading, spacing: 0) {
            Text("\(store.t("paid_of", store.num(loan.doneCount), store.num(loan.totalCount))) · \(store.t("remaining")) \(store.compact(loan.remaining))")
                .font(.vazir(11.5))
                .foregroundColor(p.textSecondary)
                .padding(.top, 10)
                .padding(.bottom, 4)

            ForEach(Array(visible.enumerated()), id: \.element.id) { idx, inst in
                if idx > 0 {
                    Rectangle()
                        .fill(p.divider)
                        .frame(height: 1)
                }
                installmentRow(
                    inst: inst,
                    isNext: inst.id == firstOpenId,
                    todayISO: todayISO,
                    skin: skin
                )
            }

            HStack(spacing: 8) {
                if insts.count > 5 {
                    Button {
                        Haptics.selection()
                        withAnimation(.easeInOut(duration: 0.2)) {
                            if showAll {
                                store.showAllInstallmentsLoanIds.remove(loan.id)
                            } else {
                                store.showAllInstallmentsLoanIds.insert(loan.id)
                            }
                        }
                    } label: {
                        Text(showAll ? store.t("show_less") : store.t("show_all", store.num(insts.count)))
                            .font(.vazir(12, weight: .medium))
                            .foregroundColor(p.textSecondary)
                            .padding(.vertical, 4)
                            .padding(.horizontal, 6)
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                Button {
                    Haptics.light()
                    store.presentLoanForm(editing: loan)
                } label: {
                    AppIconView(name: "edit", size: 14, strokeWidth: 1.8)
                }
                .financeRingButton(skin: skin, size: 30)
                .accessibilityLabel(store.t("edit_loan"))
            }
            .padding(.top, 8)
        }
    }

    @ViewBuilder
    private func installmentRow(
        inst: Installment,
        isNext: Bool,
        todayISO: String,
        skin: AppSkin
    ) -> some View {
        let p = skin.palette
        let isOpen = !inst.isPaid
        let days = JalaliCalendar.daysBetween(from: todayISO, to: inst.dueDate)
        let dotColor: Color = {
            if !isOpen { return FlowColors.income }
            if days < 0 { return FlowColors.expense }
            if isNext { return FlowColors.installments }
            return p.hairline
        }()

        Button {
            Haptics.light()
            store.presentPayInstallment(inst)
        } label: {
            HStack(spacing: 8) {
                Circle()
                    .fill(dotColor)
                    .frame(width: 8, height: 8)

                Text(store.t("inst_n", store.num(inst.seq)))
                    .font(.vazir(12.5))
                    .foregroundColor(isOpen ? p.text : p.muted)
                    .fixedSize()

                Text(store.dateLong(inst.dueDate))
                    .font(.vazir(12))
                    .foregroundColor(p.muted)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if isOpen {
                    BiDiNumberText(
                        store.money(inst.remaining),
                        font: .vazir(12.5, weight: .semibold),
                        color: p.text
                    )

                    payPillBadge(skin: skin)
                } else {
                    Text(store.t("paid_check"))
                        .font(.vazir(12, weight: .semibold))
                        .foregroundColor(p.positive)
                }
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func payPillBadge(skin: AppSkin) -> some View {
        let p = skin.palette
        let r: CGFloat = skin.isBrutal ? 10 : 15
        let shape = RoundedRectangle(cornerRadius: r, style: .continuous)

        return Text(store.t("pay"))
            .font(.vazir(12, weight: .semibold))
            .foregroundColor(p.accent)
            .padding(.vertical, 5)
            .padding(.horizontal, 12)
            .background {
                if skin.isSoft {
                    shape
                        .fill(p.card)
                        .shadow(color: p.softDarkShadow, radius: 4, x: 3, y: 3)
                        .shadow(color: p.softLightShadow, radius: 4, x: -3, y: -3)
                } else {
                    shape
                        .fill(skin.isGlass ? p.glassSoft : Color.clear)
                        .overlay(
                            shape.strokeBorder(
                                skin.isBrutal ? Color(hex: "#111111") : p.hairline,
                                lineWidth: skin.isBrutal ? 2 : 1
                            )
                        )
                }
            }
    }
}
