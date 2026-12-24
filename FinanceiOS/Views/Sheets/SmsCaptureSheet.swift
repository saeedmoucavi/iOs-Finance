import SwiftUI
import UIKit

/// Settings & manual-import sheet for Iranian Bank Withdrawal SMS Capture.
public struct SmsCaptureSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var rawText: String = ""

    public init() {}

    public var body: some View {
        let _ = store.revision
        let skin = store.skin
        let p = skin.palette
        let enabled = store.smsEnabled
        let pending = store.pendingSmsCount()

        ZStack {
            FinanceSheetBackdrop(skin: skin)

            VStack(spacing: 0) {
                FinanceSheetHeader(
                    title: store.t("sms_capture"),
                    skin: skin,
                    onClose: { dismiss() }
                )

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(store.t("sms_enable_title"))
                                    .font(.vazir(14, weight: .semibold))
                                    .foregroundColor(p.text)
                                Text(store.t("sms_enable_sub"))
                                    .font(.vazirCaption)
                                    .foregroundColor(p.muted)
                                    .lineSpacing(3)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            FinanceToggle(
                                isOn: Binding(
                                    get: { store.smsEnabled },
                                    set: { store.setSmsEnabled($0) }
                                ),
                                skin: skin
                            )
                        }

                        if pending > 0 {
                            Button {
                                Haptics.light()
                                dismiss()
                                DispatchQueue.main.async {
                                    store.openPendingSmsQueue()
                                }
                            } label: {
                                HStack(spacing: 8) {
                                    AppIconView(name: "phone", size: 17, strokeWidth: 1.8, color: p.gold)
                                    Text(store.t("sms_pending_btn", store.num(pending)))
                                        .foregroundColor(p.gold)
                                }
                            }
                            .financeSecondaryButton(skin: skin)
                        }

                        if enabled {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(store.t("sms_unit_title"))
                                    .font(.vazirFootnote)
                                    .foregroundColor(p.muted)
                                SegmentedBar(
                                    options: [
                                        (CurrencyUnit.rial, store.t("rial")),
                                        (CurrencyUnit.toman, store.t("toman"))
                                    ],
                                    selection: Binding(
                                        get: { store.smsUnit },
                                        set: { store.setSmsUnit($0) }
                                    ),
                                    skin: skin
                                )
                            }

                            VStack(alignment: .leading, spacing: 8) {
                                Text(store.t("sms_ios_title"))
                                    .font(.vazir(13, weight: .semibold))
                                    .foregroundColor(p.text)

                                Text(store.t("sms_ios_steps"))
                                    .font(.vazirCaption)
                                    .foregroundColor(p.textSecondary)
                                    .lineSpacing(3)

                                Text(verbatim: BankSmsService.shortcutURLTemplate)
                                    .font(.system(size: 12, design: .monospaced))
                                    .foregroundColor(p.muted)
                                    .padding(.vertical, 7)
                                    .padding(.horizontal, 10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(p.card)
                                    )
                                    .environment(\.layoutDirection, .leftToRight)

                                Button {
                                    Haptics.light()
                                    UIPasteboard.general.string = BankSmsService.shortcutURLTemplate
                                    store.showToast(store.t("sms_url_copied"))
                                } label: {
                                    HStack(spacing: 5) {
                                        AppIconView(name: "share", size: 13, strokeWidth: 1.9)
                                        Text(store.t("sms_copy_url"))
                                    }
                                }
                                .financeMiniButton(skin: skin)
                            }
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(p.field)
                            )

                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(store.t("sms_paste_title"))
                                        .font(.vazir(13, weight: .semibold))
                                        .foregroundColor(p.text)
                                    Spacer()
                                    Button {
                                        Haptics.light()
                                        if let clip = UIPasteboard.general.string,
                                           !clip.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                            rawText = clip
                                        } else {
                                            store.showToast(store.t("sms_clip_empty"))
                                        }
                                    } label: {
                                        HStack(spacing: 4) {
                                            AppIconView(name: "download", size: 13, strokeWidth: 1.9)
                                            Text(store.t("sms_from_clip"))
                                        }
                                    }
                                    .financeMiniButton(skin: skin)
                                }

                                ZStack(alignment: .topLeading) {
                                    if rawText.isEmpty {
                                        Text(store.t("sms_paste_hint"))
                                            .font(.vazirSubheadline)
                                            .foregroundColor(p.muted.opacity(0.65))
                                            .padding(.top, 10)
                                            .padding(.horizontal, 10)
                                    }
                                    TextEditor(text: $rawText)
                                        .font(.vazirSubheadline)
                                        .foregroundColor(p.text)
                                        .scrollContentBackground(.hidden)
                                        .frame(minHeight: 84, maxHeight: 140)
                                        .padding(4)
                                }
                                .background(
                                    RoundedRectangle(cornerRadius: p.radii.field, style: .continuous)
                                        .fill(p.field)
                                )
                            }
                        } else {
                            EmptyStateView(text: store.t("sms_disabled_hint"), skin: skin, verticalPadding: 14)
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 16)
                }

                if enabled {
                    FinanceSheetFooter(skin: skin) {
                        Button {
                            submit()
                        } label: {
                            Text(store.t("sms_parse_btn"))
                        }
                        .financePrimaryButton(skin: skin, height: 54)
                        .disabled(rawText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
        }
        .presentationDragIndicator(.hidden)
        .environment(\.layoutDirection, store.lang.layoutDirection)
        .preferredColorScheme(skin.preferredColorScheme)
    }

    private func submit() {
        dismissSheetKeyboard()
        let res = store.importSmsText(rawText, respectEnabledSetting: false)
        if res.added > 0 {
            Haptics.success()
            dismiss()
            store.showToast(store.t("sms_added_toast", store.num(res.added)))
        } else if res.duplicate > 0 {
            Haptics.warning()
            store.showToast(store.t("sms_duplicate_toast"))
        } else {
            Haptics.error()
            store.showToast(store.t("sms_unrecognized_toast"))
        }
    }
}
