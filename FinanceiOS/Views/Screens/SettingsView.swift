import SwiftUI

/// Settings sub-screen: 7-skin Appearance picker, Language & Currency, and Reminder preferences.
public struct SettingsView: View {
    @EnvironmentObject var store: AppStore

    public init() {}

    public var body: some View {
        let skin = store.skin
        let p = skin.palette
        let isRTL = store.lang.isRTL

        ZStack {
            SkinWallpaperView(skin: skin)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    TopBarHeader(
                        title: store.t("settings"),
                        skin: skin,
                        isRTL: isRTL,
                        onBack: { store.pop() }
                    )

                    // 1. Appearance (7 skins)
                    sectionHeader(store.t("appearance"), palette: p)
                    appearanceCard(skin: skin)
                        .staggeredAppear(index: 0)

                    // 2. Language & Currency
                    sectionHeader(store.t("lang_unit"), palette: p)
                    languageCurrencyCard(skin: skin)
                        .staggeredAppear(index: 1)

                    // 3. Reminders
                    sectionHeader(store.t("reminders"), palette: p)
                    remindersCard(skin: skin)
                        .staggeredAppear(index: 2)

                    Text(store.t("settings_note"))
                        .font(.vazirCaption)
                        .foregroundColor(p.muted)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
    }

    // MARK: - Section Header

    private func sectionHeader(_ title: String, palette p: ThemePalette) -> some View {
        Text(title)
            .font(.vazirFootnote)
            .foregroundColor(p.muted)
            .padding(.horizontal, 6)
            .padding(.top, 2)
    }

    // MARK: - Appearance Card (2-Column 7-Skin Grid)

    @ViewBuilder
    private func appearanceCard(skin: AppSkin) -> some View {
        let columns = [
            GridItem(.flexible(), spacing: 10),
            GridItem(.flexible(), spacing: 10)
        ]

        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(AppSkin.allCases) { candidate in
                skinTile(candidate: candidate, activeSkin: skin)
            }
        }
        .financeCard(skin: skin, padding: 14)
    }

    @ViewBuilder
    private func skinTile(candidate: AppSkin, activeSkin: AppSkin) -> some View {
        let p = activeSkin.palette
        let isSelected = (activeSkin == candidate)
        let sw = candidate.previewSwatches

        Button {
            Haptics.selection()
            withAnimation(.easeInOut(duration: 0.2)) {
                store.setSkin(candidate)
            }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                // Mini-phone preview built from candidate.previewSwatches
                miniPhonePreview(swatches: sw, dividerColor: p.divider)

                // Localized skin title + checkmark badge
                HStack(spacing: 6) {
                    Text(store.t(candidate.titleKey))
                        .font(.vazir(12.5, weight: .semibold))
                        .foregroundColor(p.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Spacer(minLength: 2)

                    ZStack {
                        if isSelected {
                            Circle()
                                .fill(p.accent)
                            AppIconView(name: "check", size: 10, strokeWidth: 2.6, color: p.onAccent)
                        } else {
                            Circle()
                                .strokeBorder(p.hairline, lineWidth: 1.5)
                        }
                    }
                    .frame(width: 18, height: 18)
                }
                .padding(.horizontal, 2)
            }
            .padding(8)
            .background {
                let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
                shape
                    .fill(p.field)
                    .overlay(
                        shape.strokeBorder(
                            isSelected ? p.accent : p.divider,
                            lineWidth: isSelected ? 2 : 1.5
                        )
                    )
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func miniPhonePreview(swatches sw: SkinPreviewSwatches, dividerColor: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return ZStack(alignment: .bottom) {
            // Page background
            if sw.isGradientPage {
                LinearGradient(
                    colors: [sw.pageStart, sw.pageEnd],
                    startPoint: .topLeading,
                    endPoint: UnitPoint(x: 0.65, y: 0.72)
                )
            } else {
                sw.pageStart
            }

            // Hero block + 2 card bars
            GeometryReader { geo in
                let innerWidth = max(0, geo.size.width - 18)
                VStack(alignment: .leading, spacing: 5) {
                    previewBlock(color: sw.hero, swatches: sw)
                        .frame(height: 30)

                    previewBlock(color: sw.card, swatches: sw)
                        .frame(height: 14)

                    previewBlock(color: sw.card, swatches: sw)
                        .frame(width: innerWidth * 0.70, height: 14)
                }
                .padding(9)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }

            // Bottom-center FAB dot
            Circle()
                .fill(sw.accent)
                .overlay(
                    Circle().strokeBorder(
                        sw.hasHardBorder ? Color(hex: "#111111") : .clear,
                        lineWidth: sw.hasHardBorder ? 1.5 : 0
                    )
                )
                .frame(width: 18, height: 18)
                .padding(.bottom, 8)
        }
        .frame(height: 92)
        .clipShape(shape)
        .overlay(
            shape.strokeBorder(dividerColor, lineWidth: 1)
        )
    }

    private func previewBlock(color: Color, swatches sw: SkinPreviewSwatches) -> some View {
        let blockShape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        return blockShape
            .fill(color)
            .overlay(
                blockShape.strokeBorder(
                    sw.hasHardBorder ? Color(hex: "#111111") : .clear,
                    lineWidth: sw.hasHardBorder ? 1.5 : 0
                )
            )
            .shadow(
                color: sw.isNeumorphic ? Color(hex: "#C5CAD4") : .clear,
                radius: sw.isNeumorphic ? 2.5 : 0,
                x: sw.isNeumorphic ? 2 : 0,
                y: sw.isNeumorphic ? 2 : 0
            )
            .shadow(
                color: sw.isNeumorphic ? Color.white : .clear,
                radius: sw.isNeumorphic ? 2.5 : 0,
                x: sw.isNeumorphic ? -2 : 0,
                y: sw.isNeumorphic ? -2 : 0
            )
    }

    // MARK: - Language & Currency Card

    @ViewBuilder
    private func languageCurrencyCard(skin: AppSkin) -> some View {
        let p = skin.palette

        VStack(alignment: .leading, spacing: 12) {
            SegmentedBar(
                options: [
                    (value: AppLanguage.fa, label: "فارسی"),
                    (value: AppLanguage.en, label: "English")
                ],
                selection: Binding(
                    get: { store.lang },
                    set: { store.setLanguage($0) }
                ),
                skin: skin
            )

            SegmentedBar(
                options: [
                    (value: CurrencyUnit.toman, label: store.t("toman")),
                    (value: CurrencyUnit.rial, label: store.t("rial"))
                ],
                selection: Binding(
                    get: { store.unit },
                    set: { store.setUnit($0) }
                ),
                skin: skin
            )

            if store.lang == .fa {
                HStack(spacing: 10) {
                    Text(store.t("fa_digits"))
                        .font(.vazir(14, weight: .medium))
                        .foregroundColor(p.text)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    FinanceToggle(
                        isOn: Binding(
                            get: { store.faDigits },
                            set: { store.setFaDigits($0) }
                        ),
                        skin: skin
                    )
                }
            }
        }
        .financeCard(skin: skin, padding: 14)
    }

    // MARK: - Reminders Card

    @ViewBuilder
    private func remindersCard(skin: AppSkin) -> some View {
        let p = skin.palette
        let days = store.settings.reminderDays

        VStack(alignment: .leading, spacing: 12) {
            // Days before stepper (1...15)
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.t("remind_before"))
                        .font(.vazir(14, weight: .medium))
                        .foregroundColor(p.text)
                    Text(store.t("remind_before_sub"))
                        .font(.vazirCaption)
                        .foregroundColor(p.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    Haptics.light()
                    store.adjustReminderDays(by: -1)
                } label: {
                    AppIconView(name: "minus", size: 14, strokeWidth: 1.9)
                }
                .financeRingButton(skin: skin, size: 30)
                .disabled(days <= 1)
                .opacity(days <= 1 ? 0.4 : 1.0)

                BiDiNumberText(
                    store.num(days),
                    font: .vazir(16, weight: .bold),
                    color: p.text
                )
                .frame(width: 28, alignment: .center)

                Button {
                    Haptics.light()
                    store.adjustReminderDays(by: 1)
                } label: {
                    AppIconView(name: "plus", size: 14, strokeWidth: 1.9)
                }
                .financeRingButton(skin: skin, size: 30)
                .disabled(days >= 15)
                .opacity(days >= 15 ? 0.4 : 1.0)
            }

            Rectangle()
                .fill(p.divider)
                .frame(height: 1)

            // Local daily notifications toggle
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.t("notify"))
                        .font(.vazir(14, weight: .medium))
                        .foregroundColor(p.text)
                    Text(store.t("notify_sub"))
                        .font(.vazirCaption)
                        .foregroundColor(p.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                FinanceToggle(
                    isOn: Binding(
                        get: { store.settings.notificationsEnabled },
                        set: { _ in
                            Task { await store.toggleNotifications() }
                        }
                    ),
                    skin: skin
                )
            }

            // Add to iPhone Calendar (.ics export)
            Button {
                Haptics.light()
                store.exportCalendarICS()
            } label: {
                HStack(spacing: 8) {
                    AppIconView(name: "calendar", size: 17, strokeWidth: 1.8)
                    Text(store.t("calendar"))
                }
            }
            .financeSecondaryButton(skin: skin)
        }
        .financeCard(skin: skin, padding: 14)
    }
}
