import SwiftUI

/// Centered card dialog with auto-focused text field for creating or renaming categories & payment methods.
public struct NameDialog: View {
    public let title: String
    public let initialValue: String
    public let placeholder: String
    public let onSave: (String) -> Void
    public let onDismiss: () -> Void

    @EnvironmentObject private var store: AppStore

    @State private var text: String
    @FocusState private var isFocused: Bool

    public init(
        title: String,
        initialValue: String,
        placeholder: String,
        onSave: @escaping (String) -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.title = title
        self.initialValue = initialValue
        self.placeholder = placeholder
        self.onSave = onSave
        self.onDismiss = onDismiss
        self._text = State(initialValue: initialValue)
    }

    private var trimmed: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSave: Bool {
        !trimmed.isEmpty
    }

    public var body: some View {
        let skin = store.skin
        let p = skin.palette

        FinanceDialogCard(skin: skin) {
            Text(title)
                .font(.vazirTitle)
                .foregroundColor(p.text)
                .lineLimit(2)

            TextField(
                "",
                text: $text,
                prompt: Text(placeholder.isEmpty ? store.t("name") : placeholder)
                    .foregroundColor(p.muted.opacity(0.6))
            )
            .font(.vazirInput)
            .foregroundColor(p.text)
            .focused($isFocused)
            .submitLabel(.done)
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .onSubmit {
                submit()
            }
            .financeField(skin: skin)

            HStack(spacing: 4) {
                Spacer()

                FinanceDialogActionButton(
                    title: store.t("cancel"),
                    role: .normal,
                    skin: skin
                ) {
                    isFocused = false
                    Haptics.light()
                    onDismiss()
                }

                FinanceDialogActionButton(
                    title: store.t("save"),
                    role: .primary,
                    skin: skin,
                    isDisabled: !canSave
                ) {
                    submit()
                }
            }
            .padding(.top, 4)
        }
        .environment(\.layoutDirection, store.lang.layoutDirection)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                isFocused = true
            }
        }
    }

    private func submit() {
        guard canSave else { return }
        isFocused = false
        Haptics.success()
        onSave(trimmed)
        onDismiss()
    }
}
