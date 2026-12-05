import SwiftUI

/// Centered card dialog for 2-step 4-digit PIN creation (`New PIN` -> `Enter it again`, mismatch resets).
public struct PinSetupDialog: View {
    public let onDismiss: () -> Void

    @EnvironmentObject private var store: AppStore

    @State private var firstPIN: String = ""
    @State private var currentPIN: String = ""
    @State private var errorMessage: String = ""

    public init(onDismiss: @escaping () -> Void) {
        self.onDismiss = onDismiss
    }

    private var promptText: String {
        if !errorMessage.isEmpty {
            return errorMessage
        }
        return firstPIN.isEmpty ? store.t("pin_new") : store.t("pin_again")
    }

    public var body: some View {
        let skin = store.skin
        let p = skin.palette

        FinanceDialogCard(skin: skin) {
            Text(store.t("pin_lock"))
                .font(.vazirTitle)
                .foregroundColor(p.text)

            Text(promptText)
                .font(.vazir(13.5, weight: errorMessage.isEmpty ? .regular : .medium))
                .foregroundColor(errorMessage.isEmpty ? p.muted : p.negative)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.top, 2)

            PinDotsView(
                filledCount: currentPIN.count,
                length: 4,
                skin: skin
            )
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)

            PinKeypadView(
                skin: skin,
                lang: store.lang,
                faDigits: store.faDigits,
                biometricIcon: nil,
                onDigit: handleDigit,
                onBackspace: handleBackspace,
                onBiometric: nil
            )

            HStack(spacing: 4) {
                Spacer()

                FinanceDialogActionButton(
                    title: store.t("cancel"),
                    role: .normal,
                    skin: skin
                ) {
                    Haptics.light()
                    onDismiss()
                }
            }
            .padding(.top, 4)
        }
        .environment(\.layoutDirection, store.lang.layoutDirection)
    }

    private func handleDigit(_ digit: String) {
        guard currentPIN.count < 4 else { return }
        errorMessage = ""
        currentPIN.append(digit)

        guard currentPIN.count == 4 else { return }

        if firstPIN.isEmpty {
            firstPIN = currentPIN
            currentPIN = ""
            Haptics.selection()
        } else if firstPIN == currentPIN {
            if store.saveNewPIN(currentPIN) {
                Haptics.success()
                onDismiss()
            } else {
                firstPIN = ""
                currentPIN = ""
                errorMessage = store.t("pin_mismatch")
                Haptics.error()
            }
        } else {
            firstPIN = ""
            currentPIN = ""
            errorMessage = store.t("pin_mismatch")
            Haptics.error()
        }
    }

    private func handleBackspace() {
        errorMessage = ""
        if !currentPIN.isEmpty {
            currentPIN.removeLast()
        }
    }
}
