import SwiftUI

public struct LockScreenView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var pinEntry: String = ""
    @State private var errorMessage: String? = nil
    @State private var shakeTrigger: CGFloat = 0
    @State private var didAutoPromptBiometrics: Bool = false

    public init() {}

    public var body: some View {
        let skin = store.skin
        let p = skin.palette
        let canUseBiometrics = store.settings.biometricLockEnabled && store.availableBiometry != .none
        let bioIcon: String? = canUseBiometrics
            ? (store.availableBiometry == .faceID ? "faceid" : "touchid")
            : nil

        ZStack {
            SkinWallpaperView(skin: skin)

            VStack(spacing: 16) {
                Spacer(minLength: 24)

                lockBadge(skin: skin, palette: p)

                Text(store.t("app_title"))
                    .font(.vazir(20, weight: .bold))
                    .foregroundColor(p.text)

                Text(errorMessage ?? store.t("pin_enter"))
                    .font(.vazirBody)
                    .foregroundColor(errorMessage != nil ? p.negative : p.muted)
                    .multilineTextAlignment(.center)
                    .animation(.easeOut(duration: 0.16), value: errorMessage)

                PinDotsView(filledCount: pinEntry.count, length: 4, skin: skin)
                    .modifier(ShakeEffect(animatableData: shakeTrigger))
                    .padding(.vertical, 6)

                PinKeypadView(
                    skin: skin,
                    lang: store.lang,
                    faDigits: store.faDigits,
                    biometricIcon: bioIcon,
                    onDigit: handleDigit,
                    onBackspace: handleBackspace,
                    onBiometric: canUseBiometrics ? triggerBiometricUnlock : nil
                )
                .frame(maxWidth: 260)
                .padding(.top, 4)

                Spacer(minLength: 24)
            }
            .padding(24)
        }
        .onAppear {
            guard !didAutoPromptBiometrics,
                  store.settings.biometricLockEnabled,
                  store.availableBiometry != .none else {
                return
            }
            didAutoPromptBiometrics = true
            Task {
                try? await Task.sleep(nanoseconds: 250_000_000)
                guard store.isLocked else { return }
                let unlocked = await store.attemptBiometricUnlock()
                if unlocked {
                    Haptics.success()
                }
            }
        }
    }

    @ViewBuilder
    private func lockBadge(skin: AppSkin, palette p: ThemePalette) -> some View {
        let radius: CGFloat = skin.isBrutal ? 16 : 24
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)

        ZStack {
            if skin.isSoft {
                shape
                    .fill(
                        LinearGradient(
                            colors: [p.accentTop, p.accent],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .shadow(color: p.softButtonDarkShadow, radius: 6, x: 5, y: 5)
                    .shadow(color: p.softLightShadow, radius: 6, x: -5, y: -5)
            } else if skin.isBrutal {
                shape
                    .fill(Color(hex: "#FFD43B"))
                    .overlay(shape.strokeBorder(Color(hex: "#111111"), lineWidth: 2.5))
                    .shadow(color: Color(hex: "#111111"), radius: 0, x: 4, y: 4)
            } else {
                shape
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: "#3A414F"), Color(hex: "#1B1F26")],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(
                        shape.strokeBorder(
                            skin.isGlass ? p.glassLine : .clear,
                            lineWidth: skin.isGlass ? 1 : 0
                        )
                    )
                    .shadow(color: Color.black.opacity(0.22), radius: 12, x: 0, y: 6)
            }

            AppIconView(
                name: "lock",
                size: 32,
                strokeWidth: 1.9,
                color: skin.isBrutal ? Color(hex: "#111111") : .white
            )
        }
        .frame(width: 76, height: 76)
    }

    private func handleDigit(_ digit: String) {
        guard pinEntry.count < 4 else { return }
        errorMessage = nil
        pinEntry.append(digit)

        if pinEntry.count == 4 {
            let candidate = pinEntry
            if store.verifyAndUnlockPIN(candidate) {
                Haptics.success()
                pinEntry = ""
                errorMessage = nil
            } else {
                Haptics.error()
                errorMessage = store.t("pin_wrong")
                if !reduceMotion {
                    withAnimation(.easeOut(duration: 0.36)) {
                        shakeTrigger += 1
                    }
                }
                Task {
                    try? await Task.sleep(nanoseconds: 140_000_000)
                    pinEntry = ""
                }
            }
        }
    }

    private func handleBackspace() {
        guard !pinEntry.isEmpty else { return }
        pinEntry.removeLast()
        if pinEntry.isEmpty {
            errorMessage = nil
        }
    }

    private func triggerBiometricUnlock() {
        Task {
            let ok = await store.attemptBiometricUnlock()
            if ok {
                Haptics.success()
                pinEntry = ""
                errorMessage = nil
            }
        }
    }
}

private struct ShakeEffect: GeometryEffect {
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        let offset = sin(animatableData * .pi * 4) * 10
        return ProjectionTransform(CGAffineTransform(translationX: offset, y: 0))
    }
}
