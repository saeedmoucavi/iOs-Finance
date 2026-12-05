import SwiftUI

@main
struct FinanceiOSApp: App {
    @StateObject private var store = AppStore()

    var body: some Scene {
        WindowGroup {
            AppRootContainer(store: store)
        }
    }
}

/// Captures system color scheme and scene phase cleanly above `.preferredColorScheme`
/// so "auto" mode tracks live iOS Light/Dark transitions while explicit skins force
/// the matching status bar and system sheet appearance.
private struct AppRootContainer: View {
    @ObservedObject var store: AppStore
    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        RootShellView()
            .environmentObject(store)
            .environment(\.layoutDirection, store.lang.layoutDirection)
            .preferredColorScheme(
                store.settings.themePreference == "auto" ? nil : store.skin.preferredColorScheme
            )
            .tint(store.skin.palette.accent)
            .onAppear {
                store.updateSystemColorScheme(systemColorScheme)
                store.onAppear()
            }
            .onChange(of: systemColorScheme) { newScheme in
                store.updateSystemColorScheme(newScheme)
            }
            .onChange(of: scenePhase) { newPhase in
                store.handleScenePhase(newPhase)
            }
            .onOpenURL { url in
                store.stageImport(from: url)
            }
    }
}
