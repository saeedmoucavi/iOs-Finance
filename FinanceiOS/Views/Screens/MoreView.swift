import SwiftUI

public struct MoreView: View {
    @EnvironmentObject private var store: AppStore

    public init() {}

    public var body: some View {
        let _ = store.revision
        let skin = store.skin
        let p = skin.palette
        let loanDebt = store.loanTotalsCurrentMonth().remaining
        let netDebts = store.debtTotals().net

        ScrollView(showsIndicators: false) {
            VStack(spacing: 12) {
                TopBarHeader(
                    title: store.t("nav_more"),
                    skin: skin,
                    isRTL: store.lang.isRTL
                )

                // 2 Summary Tiles
                HStack(spacing: 10) {
                    summaryTile(
                        icon: "bank",
                        bg: p.negativeBg,
                        tint: p.negative,
                        label: store.t("loan_debt"),
                        value: store.compact(loanDebt),
                        skin: skin,
                        palette: p
                    ) {
                        store.push(.loans)
                    }

                    summaryTile(
                        icon: "swap",
                        bg: p.goldBg,
                        tint: p.gold,
                        label: store.t("debts"),
                        value: store.compact(netDebts),
                        skin: skin,
                        palette: p
                    ) {
                        store.push(.debts)
                    }
                }

                // Menu Card 1: Loans, Reports, Calendar (.ics), Lists
                menuCard(skin: skin) {
                    menuRow(
                        icon: "bank",
                        title: store.t("nav_loans"),
                        subtitle: store.t("loans_menu_sub"),
                        skin: skin,
                        palette: p
                    ) {
                        store.push(.loans)
                    }
                    menuDivider(palette: p)
                    menuRow(
                        icon: "chart",
                        title: store.t("reports"),
                        subtitle: store.t("reports_sub"),
                        skin: skin,
                        palette: p
                    ) {
                        store.push(.reports)
                    }
                    menuDivider(palette: p)
                    menuRow(
                        icon: "calendar",
                        title: store.t("calendar"),
                        subtitle: store.t("calendar_sub"),
                        skin: skin,
                        palette: p
                    ) {
                        store.exportCalendarICS()
                    }
                    menuDivider(palette: p)
                    menuAccessoryRow(
                        icon: "phone",
                        title: store.t("sms_capture"),
                        subtitle: store.t("sms_capture_sub"),
                        skin: skin,
                        palette: p,
                        action: { store.presentSmsCapture() }
                    ) {
                        let smsPending = store.pendingSmsCount()
                        if smsPending > 0 {
                            Text(store.num(smsPending))
                                .font(.vazir(12, weight: .bold))
                                .foregroundColor(p.gold)
                                .padding(.vertical, 3)
                                .padding(.horizontal, 9)
                                .background(Capsule().fill(p.goldBg))
                        } else {
                            Text(store.t(store.smsEnabled ? "sms_on" : "sms_off"))
                                .font(.vazir(12))
                                .foregroundColor(p.textSecondary)
                                .lineLimit(1)
                        }
                    }
                    menuDivider(palette: p)
                    menuRow(
                        icon: "list",
                        title: store.t("lists"),
                        subtitle: store.t("lists_sub"),
                        skin: skin,
                        palette: p
                    ) {
                        store.push(.lists)
                    }
                }

                // Menu Card 2: Appearance, UI Architecture, Language & Currency, PIN, Biometrics, Daily Reminders
                menuCard(skin: skin) {
                    menuAccessoryRow(
                        icon: "sparkles",
                        title: store.t("appearance"),
                        subtitle: store.t("appearance_sub"),
                        skin: skin,
                        palette: p,
                        action: { store.push(.settings) }
                    ) {
                        Text(store.t(skin.titleKey))
                            .font(.vazir(11.5))
                            .foregroundColor(p.textSecondary)
                            .lineLimit(1)
                            .frame(maxWidth: 118, alignment: .trailing)
                    }

                    menuDivider(palette: p)

                    menuAccessoryRow(
                        icon: "layers",
                        title: store.t("ui_arch"),
                        subtitle: store.t("ui_arch_sub"),
                        skin: skin,
                        palette: p,
                        action: { store.presentStyleSheet() }
                    ) {
                        Text(store.t(store.arch.titleKey))
                            .font(.vazir(11.5))
                            .foregroundColor(p.textSecondary)
                            .lineLimit(1)
                            .frame(maxWidth: 118, alignment: .trailing)
                    }

                    menuDivider(palette: p)

                    menuRow(
                        icon: "globe",
                        title: store.t("lang_unit"),
                        subtitle: "\(store.lang.isFa ? "فارسی" : "English") · \(store.unit.label(lang: store.lang))",
                        skin: skin,
                        palette: p
                    ) {
                        store.push(.settings)
                    }

                    menuDivider(palette: p)

                    menuAccessoryRow(
                        icon: "lock",
                        title: store.t("pin_lock"),
                        subtitle: store.t("pin_lock_sub"),
                        skin: skin,
                        palette: p
                    ) {
                        FinanceToggle(
                            isOn: Binding(
                                get: { store.hasPIN },
                                set: { enabled in
                                    if enabled {
                                        store.presentPinSetup()
                                    } else {
                                        store.disablePIN()
                                    }
                                }
                            ),
                            skin: skin
                        )
                    }

                    if store.hasPIN && store.availableBiometry != .none {
                        menuDivider(palette: p)

                        menuAccessoryRow(
                            icon: store.availableBiometry == .faceID ? "faceid" : "touchid",
                            title: store.t("bio_lock"),
                            subtitle: store.t("bio_lock_sub"),
                            skin: skin,
                            palette: p
                        ) {
                            FinanceToggle(
                                isOn: Binding(
                                    get: { store.settings.biometricLockEnabled },
                                    set: { store.setBiometricLock($0) }
                                ),
                                skin: skin
                            )
                        }
                    }

                    menuDivider(palette: p)

                    menuAccessoryRow(
                        icon: "bell",
                        title: store.t("notify"),
                        subtitle: store.t("reminders_sub", store.num(store.settings.reminderDays)),
                        skin: skin,
                        palette: p
                    ) {
                        FinanceToggle(
                            isOn: Binding(
                                get: { store.settings.notificationsEnabled },
                                set: { _ in
                                    Task {
                                        await store.toggleNotifications()
                                    }
                                }
                            ),
                            skin: skin
                        )
                    }
                }

                // Menu Card 3: Import & Backup
                menuCard(skin: skin) {
                    menuRow(
                        icon: "download",
                        title: store.t("import_pc"),
                        subtitle: store.t("import_pc_sub"),
                        skin: skin,
                        palette: p
                    ) {
                        store.showImportPicker = true
                    }
                    menuDivider(palette: p)
                    menuRow(
                        icon: "share",
                        title: store.t("backup_send"),
                        subtitle: store.t("backup_send_sub"),
                        skin: skin,
                        palette: p
                    ) {
                        store.exportBackup()
                    }
                }

                // Storage Note & Version Footer
                VStack(spacing: 4) {
                    Text(store.t("storage_note"))
                    Text(store.t("about_line"))
                }
                .font(.vazirCaption)
                .foregroundColor(p.muted)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .padding(.vertical, 4)
                .padding(.horizontal, 8)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 120)
        }
    }

    // MARK: - Helpers

    private func summaryTile(
        icon: String,
        bg: Color,
        tint: Color,
        label: String,
        value: String,
        skin: AppSkin,
        palette p: ThemePalette,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            Haptics.light()
            action()
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                TintedIconBadge(
                    icon: icon,
                    background: bg,
                    tint: tint,
                    size: 36,
                    iconSize: 16,
                    skin: skin
                )

                Text(label)
                    .font(.vazir(12))
                    .foregroundColor(p.textSecondary)
                    .lineLimit(1)
                    .padding(.top, 4)

                BiDiNumberText(value, font: .vazir(17, weight: .semibold), color: p.text)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .financeTile(skin: skin, padding: 14)
        }
        .buttonStyle(.plain)
    }

    private func menuCard<Content: View>(skin: AppSkin, @ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) {
            content()
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 8)
        .financeCard(skin: skin, padding: 0)
    }

    private func menuDivider(palette p: ThemePalette) -> some View {
        Rectangle()
            .fill(p.divider)
            .frame(height: 1)
    }

    private func menuRow(
        icon: String,
        title: String,
        subtitle: String,
        skin: AppSkin,
        palette p: ThemePalette,
        action: @escaping () -> Void
    ) -> some View {
        menuAccessoryRow(icon: icon, title: title, subtitle: subtitle, skin: skin, palette: p, action: action) {
            EmptyView()
        }
    }

    @ViewBuilder
    private func menuAccessoryRow<Trailing: View>(
        icon: String,
        title: String,
        subtitle: String,
        skin: AppSkin,
        palette p: ThemePalette,
        action: (() -> Void)? = nil,
        @ViewBuilder trailing: () -> Trailing
    ) -> some View {
        let rowContent = HStack(spacing: 12) {
            TintedIconBadge(
                icon: icon,
                background: p.field,
                tint: p.accent,
                size: 36,
                iconSize: 16,
                skin: skin
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.vazirRowTitle)
                    .foregroundColor(p.text)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.vazirCaption)
                    .foregroundColor(p.muted)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            trailing()
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 8)
        .contentShape(Rectangle())

        if let action {
            Button {
                Haptics.light()
                action()
            } label: {
                rowContent
            }
            .buttonStyle(.plain)
        } else {
            rowContent
        }
    }
}
