import SwiftUI

/// Editable lists sub-screen: expense categories, income categories, and payment methods.
public struct ListsView: View {
    @EnvironmentObject var store: AppStore

    private enum DialogMode: Identifiable {
        case add
        case renameCategory(Category)
        case renameAccount(Account)

        var id: String {
            switch self {
            case .add: return "add"
            case .renameCategory(let cat): return "cat-\(cat.id)"
            case .renameAccount(let acc): return "acc-\(acc.id)"
            }
        }
    }

    @State private var dialogMode: DialogMode? = nil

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
                        title: store.t("lists"),
                        skin: skin,
                        isRTL: isRTL,
                        onBack: { store.pop() }
                    ) {
                        Button {
                            Haptics.light()
                            withAnimation(.easeOut(duration: 0.18)) {
                                dialogMode = .add
                            }
                        } label: {
                            AppIconView(name: "plus", size: 17, strokeWidth: 1.9)
                        }
                        .financeRingButton(skin: skin, size: 36)
                        .accessibilityLabel(store.t("add_item"))
                    }

                    SegmentedBar(
                        options: [
                            (value: 0, label: store.t("expense")),
                            (value: 1, label: store.t("income")),
                            (value: 2, label: store.t("methods"))
                        ],
                        selection: $store.listsTab,
                        skin: skin
                    )

                    Text(store.t("lists_help"))
                        .font(.vazirCaption)
                        .foregroundColor(p.muted)
                        .padding(.horizontal, 6)

                    listCard(skin: skin)
                        .staggeredAppear(index: 0)
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 32)
            }

            if let mode = dialogMode {
                ZStack {
                    p.scrim
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture {
                            withAnimation(.easeOut(duration: 0.18)) {
                                dialogMode = nil
                            }
                        }

                    NameDialog(
                        title: dialogTitle(for: mode),
                        initialValue: dialogInitialValue(for: mode),
                        placeholder: store.t("name"),
                        onSave: { newName in
                            saveDialog(mode: mode, rawName: newName)
                            withAnimation(.easeOut(duration: 0.18)) {
                                dialogMode = nil
                            }
                        },
                        onDismiss: {
                            withAnimation(.easeOut(duration: 0.18)) {
                                dialogMode = nil
                            }
                        }
                    )
                    .frame(maxWidth: 380)
                    .padding(.horizontal, 20)
                    .transition(.scale(scale: 0.94).combined(with: .opacity))
                }
                .transition(.opacity)
                .zIndex(50)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
    }

    // MARK: - List Card

    @ViewBuilder
    private func listCard(skin: AppSkin) -> some View {
        let p = skin.palette

        VStack(spacing: 0) {
            if store.listsTab < 2 {
                let kind: TxKind = (store.listsTab == 1) ? .income : .expense
                let items = store.categories(kind: kind, includeArchived: true)

                if items.isEmpty {
                    EmptyStateView(text: store.t("none"), skin: skin)
                } else {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, cat in
                        if index > 0 {
                            Rectangle()
                                .fill(p.divider)
                                .frame(height: 1)
                        }

                        listRow(
                            icon: AppIcons.forCategory(
                                nameFa: cat.nameFa,
                                nameEn: cat.nameEn,
                                kind: cat.kind
                            ),
                            name: cat.displayName(lang: store.lang),
                            isActive: !cat.archived,
                            skin: skin,
                            onRename: {
                                Haptics.light()
                                withAnimation(.easeOut(duration: 0.18)) {
                                    dialogMode = .renameCategory(cat)
                                }
                            },
                            onToggleActive: { active in
                                store.setCategoryArchived(id: cat.id, archived: !active)
                            }
                        )
                    }
                }
            } else {
                let accounts = store.accounts(includeArchived: true)

                if accounts.isEmpty {
                    EmptyStateView(text: store.t("none"), skin: skin)
                } else {
                    ForEach(Array(accounts.enumerated()), id: \.element.id) { index, acc in
                        if index > 0 {
                            Rectangle()
                                .fill(p.divider)
                                .frame(height: 1)
                        }

                        listRow(
                            icon: "wallet",
                            name: acc.displayName(lang: store.lang),
                            isActive: !acc.archived,
                            skin: skin,
                            onRename: {
                                Haptics.light()
                                withAnimation(.easeOut(duration: 0.18)) {
                                    dialogMode = .renameAccount(acc)
                                }
                            },
                            onToggleActive: { active in
                                store.setAccountArchived(id: acc.id, archived: !active)
                            }
                        )
                    }
                }
            }
        }
        .financeCard(skin: skin, padding: 8)
    }

    private func listRow(
        icon: String,
        name: String,
        isActive: Bool,
        skin: AppSkin,
        onRename: @escaping () -> Void,
        onToggleActive: @escaping (Bool) -> Void
    ) -> some View {
        let p = skin.palette

        return HStack(spacing: 10) {
            TintedIconBadge(
                icon: icon,
                background: p.field,
                tint: isActive ? p.accent : p.muted,
                size: 34,
                iconSize: 16,
                strokeWidth: 1.9,
                skin: skin
            )

            Text(name)
                .font(.vazir(14, weight: .medium))
                .foregroundColor(isActive ? p.text : p.muted)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)

            Button(action: onRename) {
                AppIconView(name: "edit", size: 14, strokeWidth: 1.8)
            }
            .financeRingButton(skin: skin, size: 30)
            .accessibilityLabel(store.t("rename"))

            FinanceToggle(
                isOn: Binding(
                    get: { isActive },
                    set: { onToggleActive($0) }
                ),
                skin: skin
            )
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 6)
    }

    // MARK: - Dialog Helpers

    private func dialogTitle(for mode: DialogMode) -> String {
        switch mode {
        case .add:
            return store.t("add_item")
        case .renameCategory, .renameAccount:
            return store.t("rename")
        }
    }

    private func dialogInitialValue(for mode: DialogMode) -> String {
        switch mode {
        case .add:
            return ""
        case .renameCategory(let cat):
            return cat.displayName(lang: store.lang)
        case .renameAccount(let acc):
            return acc.displayName(lang: store.lang)
        }
    }

    private func saveDialog(mode: DialogMode, rawName: String) {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        switch mode {
        case .add:
            if store.listsTab == 2 {
                store.addAccount(name: trimmed)
            } else {
                let kind: TxKind = (store.listsTab == 1) ? .income : .expense
                store.addCategory(name: trimmed, kind: kind)
            }
        case .renameCategory(let cat):
            store.renameCategory(id: cat.id, name: trimmed)
        case .renameAccount(let acc):
            store.renameAccount(id: acc.id, name: trimmed)
        }
    }
}
