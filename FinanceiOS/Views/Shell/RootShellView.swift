import SwiftUI

public struct RootShellView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showCategoryFilter: Bool = false

    public init() {}

    public var body: some View {
        let skin = store.skin

        ZStack {
            SkinWallpaperView(skin: skin)

            NavigationStack(path: $store.navPath) {
                ZStack {
                    SkinWallpaperView(skin: skin)
                    currentTabScreen
                }
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: SubRoute.self) { route in
                    ZStack {
                        SkinWallpaperView(skin: store.skin)
                        destinationView(for: route)
                    }
                    .toolbar(.hidden, for: .navigationBar)
                }
            }

            if store.navPath.isEmpty && !(store.selectedTab == .home && store.arch.usesCustomNav) {
                VStack {
                    Spacer(minLength: 0)
                    BottomNavBarView(
                        selectedTab: store.selectedTab,
                        skin: skin,
                        lang: store.lang,
                        onSelectTab: { tab in
                            store.selectTab(tab)
                        },
                        onTapAdd: {
                            store.presentAddTransaction()
                        }
                    )
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if hasActiveModalDialog {
                centeredModalOverlay
                    .zIndex(50)
            }

            ToastOverlay(
                message: store.toastMessage,
                skin: skin,
                bottomPadding: store.navPath.isEmpty ? 104 : 32
            )
            .zIndex(80)

            if store.isLocked {
                LockScreenView()
                    .transition(.opacity)
                    .zIndex(100)
            }
        }
        .animation(.easeOut(duration: 0.2), value: store.navPath.isEmpty)
        .animation(.easeOut(duration: 0.22), value: hasActiveModalDialog)
        .animation(.easeOut(duration: 0.22), value: store.isLocked)
        .onChange(of: store.isLocked) { locked in
            if locked {
                showCategoryFilter = false
            }
        }
        .sheet(item: modalSheetBinding) { sheet in
            sheetView(for: sheet)
                .environmentObject(store)
                .environment(\.layoutDirection, store.lang.layoutDirection)
                .preferredColorScheme(
                    store.settings.themePreference == "auto" ? nil : store.skin.preferredColorScheme
                )
        }
        .background {
            Color.clear
                .sheet(isPresented: shareSheetBinding) {
                    if let url = store.shareURL {
                        ShareSheet(items: [url]) { _ in
                            store.shareURL = nil
                        }
                    }
                }
        }
        .background {
            Color.clear
                .sheet(isPresented: $store.showImportPicker) {
                    DocumentPicker(
                        onPick: { url in
                            store.showImportPicker = false
                            store.stageImport(from: url)
                        },
                        onCancel: {
                            store.showImportPicker = false
                        }
                    )
                }
        }
        .alert(store.t("import_q"), isPresented: $store.showImportConfirmation) {
            Button(store.t("import_do"), role: .destructive) {
                store.confirmImport()
            }
            Button(store.t("cancel"), role: .cancel) {
                store.cancelImport()
            }
        } message: {
            Text(store.t("import_help"))
        }
    }

    // MARK: - Tab Content & Destinations

    @ViewBuilder
    private var currentTabScreen: some View {
        switch store.selectedTab {
        case .home:
            HomeView()
        case .tx:
            TransactionsView(onOpenCategoryFilter: {
                showCategoryFilter = true
            })
        case .assets:
            AssetsView()
        case .more:
            MoreView()
        }
    }

    @ViewBuilder
    private func destinationView(for route: SubRoute) -> some View {
        switch route {
        case .loans:
            LoansView()
        case .loanPlan:
            LoanPlanView()
        case .debts:
            DebtsView()
        case .reports:
            ReportsView()
        case .lists:
            ListsView()
        case .settings:
            SettingsView()
        }
    }

    // MARK: - Sheet Routing

    private var isPinSetupPresented: Bool {
        if case .pinSetup = store.activeSheet { return true }
        return false
    }

    private var modalSheetBinding: Binding<ActiveSheet?> {
        Binding(
            get: {
                guard let sheet = store.activeSheet else { return nil }
                if case .pinSetup = sheet { return nil }
                return sheet
            },
            set: { newValue in
                if newValue == nil {
                    if let current = store.activeSheet, case .pinSetup = current {
                        return
                    }
                    store.activeSheet = nil
                } else {
                    store.activeSheet = newValue
                }
            }
        )
    }

    private var shareSheetBinding: Binding<Bool> {
        Binding(
            get: { store.shareURL != nil },
            set: { presented in
                if !presented {
                    store.shareURL = nil
                }
            }
        )
    }

    @ViewBuilder
    private func sheetView(for sheet: ActiveSheet) -> some View {
        switch sheet {
        case .addTransaction(let initialMode, let editing, let pendingQueue):
            let kind: TxKind = editing?.kind ?? (initialMode == 1 ? .income : .expense)
            QuickAddSheet(initialKind: kind, editing: editing, pendingQueue: pendingQueue)
        case .assetForm(let editing):
            AssetSheet(editing: editing)
        case .assetConvert(let asset):
            AssetConvertSheet(asset: asset)
        case .debtForm(let editing):
            DebtSheet(editing: editing, defaultDirection: store.debtTab)
        case .loanForm(let editing):
            LoanSheet(editing: editing)
        case .styleSheet:
            QuickStyleSheet()
        case .smsCapture:
            SmsCaptureSheet()
        case .pinSetup:
            EmptyView()
        }
    }

    // MARK: - Centered Dialog Modal Overlay

    private var hasActiveModalDialog: Bool {
        store.activeDialog != nil || isPinSetupPresented || showCategoryFilter
    }

    private func dismissCurrentDialog() {
        if store.activeDialog != nil {
            store.activeDialog = nil
        } else if isPinSetupPresented {
            store.activeSheet = nil
        } else if showCategoryFilter {
            showCategoryFilter = false
        }
    }

    private var centeredModalOverlay: some View {
        let p = store.skin.palette
        return ZStack {
            p.scrim
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {
                    dismissCurrentDialog()
                }

            Group {
                if let dialog = store.activeDialog {
                    switch dialog {
                    case .payInstallment(let installment):
                        PayInstallmentDialog(
                            installment: installment,
                            lender: installment.lender,
                            onDismiss: { store.activeDialog = nil }
                        )
                    case .adjustAsset(let asset, let sign):
                        AssetAdjustDialog(
                            asset: asset,
                            isPositive: sign > 0,
                            onDismiss: { store.activeDialog = nil }
                        )
                    case .settleDebt(let debt):
                        DebtSettleDialog(
                            debt: debt,
                            onDismiss: { store.activeDialog = nil }
                        )
                    case .bucketCap(let index):
                        BucketCapDialog(
                            index: index,
                            onDismiss: { store.activeDialog = nil }
                        )
                    }
                } else if isPinSetupPresented {
                    PinSetupDialog(onDismiss: {
                        store.activeSheet = nil
                    })
                } else if showCategoryFilter {
                    CategoryFilterDialog(onDismiss: {
                        showCategoryFilter = false
                    })
                }
            }
            .frame(maxWidth: 380)
            .padding(.horizontal, 20)
            .transition(.scale(scale: 0.94).combined(with: .opacity))
        }
        .transition(.opacity)
    }
}

// MARK: - Custom Bottom Navigation Bar (Docked vs Floating Pill + Raised Center FAB)

private struct BottomNavBarView: View {
    let selectedTab: RootTab
    let skin: AppSkin
    let lang: AppLanguage
    let onSelectTab: (RootTab) -> Void
    let onTapAdd: () -> Void

    private let barHeight: CGFloat = 66
    private let fabSize: CGFloat = 56
    private let fabOverhang: CGFloat = 22

    var body: some View {
        let p = skin.palette
        let isFloating = skin.isFloatingNav

        ZStack(alignment: .top) {
            HStack(spacing: 0) {
                navButton(tab: .home, icon: "home", labelKey: "nav_home")
                navButton(tab: .tx, icon: "receipt", labelKey: "nav_tx")

                Color.clear
                    .frame(width: fabSize, height: 1)

                navButton(tab: .assets, icon: "safe", labelKey: "nav_assets")
                navButton(tab: .more, icon: "more", labelKey: "nav_more")
            }
            .padding(.horizontal, 8)
            .frame(height: barHeight)
            .background {
                navBarSurface(palette: p, isFloating: isFloating)
            }
            .padding(.top, fabOverhang)

            Button {
                Haptics.medium()
                onTapAdd()
            } label: {
                AppIconView(name: "plus", size: 24, strokeWidth: 2.2, color: p.fabIcon)
                    .frame(width: fabSize, height: fabSize)
                    .background {
                        fabBackground(palette: p)
                    }
            }
            .buttonStyle(FABPressStyle())
            .accessibilityLabel("+")
        }
        .padding(.horizontal, isFloating ? 12 : 0)
        .padding(.bottom, isFloating ? 10 : 0)
    }

    @ViewBuilder
    private func navButton(tab: RootTab, icon: String, labelKey: String) -> some View {
        let p = skin.palette
        let isActive = (selectedTab == tab)

        Button {
            guard !isActive else { return }
            Haptics.selection()
            onSelectTab(tab)
        } label: {
            VStack(spacing: 3) {
                AppIconView(
                    name: icon,
                    size: 23,
                    strokeWidth: isActive ? 2.0 : 1.8,
                    color: isActive ? p.navActive : p.muted
                )
                Text(L.t(labelKey, lang: lang))
                    .font(.vazir(10.5, weight: isActive ? .bold : .medium))
                    .foregroundColor(isActive ? p.navActive : p.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                if !skin.isBrutal {
                    activeIndicator(isActive: isActive, palette: p)
                }
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity)
            .background {
                if skin.isBrutal && isActive {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color(hex: "#FFD43B"))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(Color(hex: "#111111"), lineWidth: 2)
                        )
                        .padding(.horizontal, 4)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func activeIndicator(isActive: Bool, palette p: ThemePalette) -> some View {
        if skin.isSoft {
            Circle()
                .fill(isActive ? p.navActive : Color.clear)
                .frame(width: 6, height: 6)
                .scaleEffect(isActive ? 1.0 : 0.2)
                .animation(.easeOut(duration: 0.2), value: isActive)
        } else {
            Capsule()
                .fill(p.navActive)
                .frame(width: isActive ? 14 : 0, height: 3)
                .animation(.easeOut(duration: 0.2), value: isActive)
        }
    }

    @ViewBuilder
    private func navBarSurface(palette p: ThemePalette, isFloating: Bool) -> some View {
        if isFloating {
            let r = p.radii.navBar
            let shape = RoundedRectangle(cornerRadius: r, style: .continuous)
            if skin.isGlass {
                GlassSurfaceBackground(skin: skin, cornerRadius: r)
            } else if skin.isBrutal {
                shape
                    .fill(p.navBackground)
                    .overlay(shape.strokeBorder(Color(hex: "#111111"), lineWidth: 2.5))
                    .shadow(color: p.navShadowColor, radius: 0, x: 4, y: 4)
            } else if skin.isSoft {
                shape
                    .fill(p.navBackground)
                    .shadow(color: p.softDarkShadow, radius: 8, x: 6, y: 6)
                    .shadow(color: p.softLightShadow, radius: 8, x: -6, y: -6)
            } else {
                shape
                    .fill(p.navBackground)
                    .shadow(
                        color: p.navShadowColor,
                        radius: p.navShadowRadius,
                        x: p.navShadowX,
                        y: p.navShadowY
                    )
            }
        } else {
            TopRoundedRectangle(radius: 26)
                .fill(p.navBackground)
                .shadow(
                    color: p.navShadowColor,
                    radius: p.navShadowRadius,
                    x: p.navShadowX,
                    y: p.navShadowY
                )
                .ignoresSafeArea(edges: .bottom)
        }
    }

    @ViewBuilder
    private func fabBackground(palette p: ThemePalette) -> some View {
        let gradient = LinearGradient(
            colors: [p.fabTop, p.fabBottom],
            startPoint: .top,
            endPoint: .bottom
        )

        if skin.isBrutal {
            let shape = RoundedRectangle(cornerRadius: p.radii.fab, style: .continuous)
            shape
                .fill(gradient)
                .overlay(shape.strokeBorder(Color(hex: "#111111"), lineWidth: 2.5))
                .shadow(color: Color(hex: "#111111"), radius: 0, x: 3, y: 3)
        } else if skin.isSoft {
            Circle()
                .fill(gradient)
                .shadow(color: p.softButtonDarkShadow, radius: 6, x: 6, y: 6)
                .shadow(color: p.softLightShadow, radius: 6, x: -6, y: -6)
        } else {
            Circle()
                .fill(gradient)
                .shadow(color: Color(hex: "#1E2330", alpha: 0.30), radius: 11, x: 0, y: 10)
        }
    }
}

private struct FABPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.93 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

private struct TopRoundedRectangle: Shape {
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        let r = min(radius, min(rect.width / 2, rect.height))
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        path.addArc(
            center: CGPoint(x: rect.minX + r, y: rect.minY + r),
            radius: r,
            startAngle: .degrees(180),
            endAngle: .degrees(270),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        path.addArc(
            center: CGPoint(x: rect.maxX - r, y: rect.minY + r),
            radius: r,
            startAngle: .degrees(270),
            endAngle: .degrees(0),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
