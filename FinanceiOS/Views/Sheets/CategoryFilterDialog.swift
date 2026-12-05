import SwiftUI

/// Centered card dialog for filtering transactions by category (`All` + all active categories).
public struct CategoryFilterDialog: View {
    public let onDismiss: () -> Void

    @EnvironmentObject private var store: AppStore

    public init(onDismiss: @escaping () -> Void) {
        self.onDismiss = onDismiss
    }

    public var body: some View {
        let skin = store.skin
        let p = skin.palette
        let categories = store.categories(kind: nil, includeArchived: false)

        FinanceDialogCard(skin: skin) {
            Text(store.t("filter_cat"))
                .font(.vazirTitle)
                .foregroundColor(p.text)

            ViewThatFits(in: .vertical) {
                chipCloud(categories: categories, skin: skin)

                ScrollView(showsIndicators: false) {
                    chipCloud(categories: categories, skin: skin)
                }
                .frame(maxHeight: 340)
            }

            HStack(spacing: 4) {
                Spacer()

                FinanceDialogActionButton(
                    title: store.t("close"),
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

    private func chipCloud(categories: [Category], skin: AppSkin) -> some View {
        FlowChipLayout(spacing: 6, rowSpacing: 6) {
            Button {
                Haptics.selection()
                store.txCategoryFilter = nil
                onDismiss()
            } label: {
                Text(store.t("all"))
                    .lineLimit(1)
                    .financeChip(skin: skin, selected: store.txCategoryFilter == nil)
            }
            .buttonStyle(.plain)

            ForEach(categories) { cat in
                let isSelected = (store.txCategoryFilter == cat.id)
                Button {
                    Haptics.selection()
                    store.txCategoryFilter = cat.id
                    onDismiss()
                } label: {
                    HStack(spacing: 6) {
                        AppIconView(
                            name: AppIcons.forCategory(
                                nameFa: cat.nameFa,
                                nameEn: cat.nameEn,
                                kind: cat.kind
                            ),
                            size: 13,
                            strokeWidth: 1.8
                        )
                        Text(cat.displayName(lang: store.lang))
                            .lineLimit(1)
                    }
                    .financeChip(skin: skin, selected: isSelected)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
