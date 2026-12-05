import SwiftUI

/// Payment plan sub-screen: all active loans' installments grouped by Jalali month or by year.
public struct LoanPlanView: View {
    @EnvironmentObject var store: AppStore

    public init() {}

    public var body: some View {
        let skin = store.skin
        let p = skin.palette
        let isRTL = store.lang.isRTL
        let summary = store.loanPlanSummary()
        let todayISO = JalaliCalendar.todayISO()

        ZStack {
            SkinWallpaperView(skin: skin)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    TopBarHeader(
                        title: store.t("loan_plan"),
                        skin: skin,
                        isRTL: isRTL,
                        onBack: { store.pop() }
                    )

                    if summary.isEmpty {
                        EmptyStateView(
                            text: store.t("no_loans_long"),
                            skin: skin,
                            icon: "calendar"
                        )
                    } else {
                        SegmentedBar(
                            options: [
                                (value: false, label: store.t("plan_by_month")),
                                (value: true, label: store.t("plan_by_year"))
                            ],
                            selection: $store.loanPlanYearly,
                            skin: skin
                        )

                        if !store.loanPlanYearly {
                            PeriodStepper(
                                label: "\(store.t("year")) \(store.num(store.loanPlanYear))",
                                skin: skin,
                                isRTL: isRTL,
                                onPrevious: {
                                    store.loanPlanYear -= 1
                                    store.expandedPlanBucketId = nil
                                },
                                onNext: {
                                    store.loanPlanYear += 1
                                    store.expandedPlanBucketId = nil
                                }
                            )
                        }

                        heroCard(summary: summary, skin: skin)
                            .staggeredAppear(index: 0)

                        breakdownCard(summary: summary, todayISO: todayISO, skin: skin, isRTL: isRTL)
                            .staggeredAppear(index: 1)

                        if store.loanPlanYearly {
                            Text(store.t("plan_year_hint"))
                                .font(.vazirSubheadline)
                                .foregroundColor(p.muted)
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: .infinity)
                                .padding(.top, 2)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
    }

    // MARK: - Hero Card

    @ViewBuilder
    private func heroCard(summary: LoanPlanSummary, skin: AppSkin) -> some View {
        let p = skin.palette
        let scopeTitle = store.loanPlanYearly
            ? store.t("plan_all")
            : "\(store.t("year")) \(store.num(store.loanPlanYear))"
        let paidPct = store.pct(Int(floor(summary.paidFraction * 100.0)))

        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text(scopeTitle)
                    .font(.vazirSubheadline)
                    .foregroundColor(p.heroMuted)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text("\(paidPct) \(store.t("plan_paid"))")
                    .font(.vazir(11, weight: .semibold))
                    .foregroundColor(p.heroInk)
                    .padding(.vertical, 3)
                    .padding(.horizontal, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(p.heroTint)
                    )
            }

            BiDiNumberText(
                store.money(summary.left),
                font: .vazirHero,
                color: p.heroInk
            )
            .padding(.top, 6)

            Text("\(store.t("plan_left_long")) · \(store.unit.label(lang: store.lang))")
                .font(.vazirSubheadline)
                .foregroundColor(p.heroMuted)

            PlanSplitBarView(
                paid: summary.paid,
                overdue: summary.overdue,
                upcoming: summary.upcoming,
                maxTotal: nil,
                height: 10,
                onHero: true,
                skin: skin
            )
            .padding(.top, 14)
            .padding(.bottom, 12)
            .id("hero-\(store.loanPlanYearly)-\(store.loanPlanYear)-\(summary.paid)-\(summary.overdue)-\(summary.upcoming)")

            HStack(alignment: .top, spacing: 10) {
                heroStat(
                    label: store.t("plan_paid"),
                    value: store.compact(summary.paid),
                    color: FlowColors.income,
                    palette: p
                )
                heroStat(
                    label: store.t("plan_overdue"),
                    value: store.compact(summary.overdue),
                    color: FlowColors.expense,
                    palette: p
                )
                heroStat(
                    label: store.t("plan_upcoming"),
                    value: store.compact(summary.upcoming),
                    color: FlowColors.installments,
                    palette: p
                )
            }
        }
        .financeHeroCard(skin: skin, padding: 18)
    }

    private func heroStat(label: String, value: String, color: Color, palette p: ThemePalette) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 5) {
                Circle()
                    .fill(color)
                    .frame(width: 7, height: 7)
                Text(label)
                    .font(.vazirCaption)
                    .foregroundColor(p.heroMuted)
                    .lineLimit(1)
            }
            BiDiNumberText(
                value,
                font: .vazirHeadline,
                color: p.heroInk
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Breakdown Card

    @ViewBuilder
    private func breakdownCard(
        summary: LoanPlanSummary,
        todayISO: String,
        skin: AppSkin,
        isRTL: Bool
    ) -> some View {
        let p = skin.palette
        let buckets = summary.buckets

        VStack(spacing: 0) {
            ForEach(Array(buckets.enumerated()), id: \.element.id) { index, bucket in
                let isHighlighted = bucket.isCurrent && bucket.count > 0
                let prevHighlighted = index > 0 && buckets[index - 1].isCurrent && buckets[index - 1].count > 0
                if index > 0 && !isHighlighted && !prevHighlighted {
                    Rectangle()
                        .fill(p.divider)
                        .frame(height: 1)
                }

                bucketRow(
                    bucket: bucket,
                    maxBucketTotal: summary.maxBucketTotal,
                    todayISO: todayISO,
                    skin: skin,
                    isRTL: isRTL
                )
            }
        }
        .financeCard(skin: skin, padding: 14)
    }

    @ViewBuilder
    private func bucketRow(
        bucket: LoanPlanBucket,
        maxBucketTotal: Int64,
        todayISO: String,
        skin: AppSkin,
        isRTL: Bool
    ) -> some View {
        let p = skin.palette
        let nowTag: String? = bucket.isCurrent
            ? store.t(store.loanPlanYearly ? "plan_this_year" : "this_month")
            : nil

        if bucket.count == 0 {
            HStack(spacing: 8) {
                Text(bucket.label)
                    .font(.vazir(13.5, weight: .medium))
                    .foregroundColor(p.muted)

                if let nowTag {
                    currentBadge(text: nowTag, palette: p)
                }

                Spacer()

                Text(store.t("plan_none"))
                    .font(.vazir(11.5))
                    .foregroundColor(p.muted)
            }
            .padding(.vertical, 9)
            .padding(.horizontal, 2)
        } else {
            let isExpanded = !store.loanPlanYearly && store.expandedPlanBucketId == bucket.id

            VStack(alignment: .leading, spacing: 8) {
                Button {
                    if store.loanPlanYearly {
                        Haptics.light()
                        withAnimation(.easeInOut(duration: 0.2)) {
                            store.loanPlanYear = bucket.year
                            store.loanPlanYearly = false
                            store.expandedPlanBucketId = nil
                        }
                    } else {
                        Haptics.selection()
                        withAnimation(.easeInOut(duration: 0.22)) {
                            store.expandedPlanBucketId = isExpanded ? nil : bucket.id
                        }
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Text(bucket.label)
                                .font(.vazirRowTitle)
                                .foregroundColor(p.text)

                            if let nowTag {
                                currentBadge(text: nowTag, palette: p)
                            }

                            Spacer(minLength: 4)

                            Text(store.t("x_of_y", store.num(bucket.doneCount), store.num(bucket.count)))
                                .font(.vazirCaption)
                                .foregroundColor(p.muted)

                            if store.loanPlanYearly {
                                AppIconView(
                                    name: isRTL ? "chev_left" : "chev_right",
                                    size: 14,
                                    strokeWidth: 1.8,
                                    color: p.muted
                                )
                            } else {
                                AppIconView(
                                    name: "chev_left",
                                    size: 14,
                                    strokeWidth: 1.8,
                                    color: p.muted
                                )
                                .rotationEffect(.degrees(isExpanded ? 90 : -90))
                            }
                        }

                        PlanSplitBarView(
                            paid: bucket.paid,
                            overdue: bucket.overdue,
                            upcoming: bucket.upcoming,
                            maxTotal: maxBucketTotal,
                            height: 8,
                            onHero: false,
                            skin: skin
                        )
                        .id("bar-\(bucket.id)-\(bucket.paid)-\(bucket.overdue)-\(bucket.upcoming)-\(maxBucketTotal)")

                        HStack(spacing: 6) {
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(FlowColors.income)
                                    .frame(width: 7, height: 7)
                                Text(store.t("plan_paid"))
                                    .font(.vazir(11.5))
                                    .foregroundColor(p.textSecondary)
                                BiDiNumberText(
                                    store.money(bucket.paid),
                                    font: .vazir(11.5, weight: .semibold),
                                    color: p.text
                                )
                            }

                            Spacer(minLength: 6)

                            HStack(spacing: 5) {
                                Circle()
                                    .fill(bucket.overdue > 0 ? FlowColors.expense : FlowColors.installments)
                                    .frame(width: 7, height: 7)
                                Text(store.t("plan_left"))
                                    .font(.vazir(11.5))
                                    .foregroundColor(p.textSecondary)
                                BiDiNumberText(
                                    store.money(bucket.left),
                                    font: .vazir(11.5, weight: .semibold),
                                    color: bucket.overdue > 0 ? p.negative : p.text
                                )
                            }
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if isExpanded {
                    expandedInstallments(bucket.installments, todayISO: todayISO, skin: skin)
                }
            }
            .padding(.vertical, 12)
            .padding(.horizontal, bucket.isCurrent ? 10 : 2)
            .background {
                if bucket.isCurrent {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(p.field)
                }
            }
            .padding(.vertical, bucket.isCurrent ? 2 : 0)
        }
    }

    private func currentBadge(text: String, palette p: ThemePalette) -> some View {
        Text(text)
            .font(.vazir(10.5, weight: .semibold))
            .foregroundColor(p.gold)
            .padding(.vertical, 2)
            .padding(.horizontal, 8)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(p.goldBg)
            )
    }

    @ViewBuilder
    private func expandedInstallments(
        _ installments: [Installment],
        todayISO: String,
        skin: AppSkin
    ) -> some View {
        let p = skin.palette
        VStack(alignment: .leading, spacing: 9) {
            DashedDivider()
                .stroke(p.hairline, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                .frame(height: 1)

            ForEach(installments) { inst in
                let noteAndColor: (String, Color) = {
                    if inst.isPaid {
                        return (store.t("plan_done"), p.positive)
                    } else if inst.dueDate < todayISO {
                        return (store.t("plan_overdue"), p.negative)
                    } else {
                        return (store.dayMonth(inst.dueDate), p.muted)
                    }
                }()

                Button {
                    Haptics.light()
                    store.presentPayInstallment(inst)
                } label: {
                    HStack(spacing: 8) {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(LoanOrbs.color(for: inst.loanId, isDark: skin.isDark))
                            .frame(width: 12, height: 12)

                        Text("\(inst.lender) · \(store.t("inst_n", store.num(inst.seq)))")
                            .font(.vazir(12))
                            .foregroundColor(p.text)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        Text(noteAndColor.0)
                            .font(.vazirCaption)
                            .foregroundColor(noteAndColor.1)
                            .fixedSize()

                        BiDiNumberText(
                            store.money(inst.amount),
                            font: .vazir(12, weight: .semibold),
                            color: p.text
                        )
                    }
                    .padding(.vertical, 2)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 2)
    }
}

private struct DashedDivider: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}
