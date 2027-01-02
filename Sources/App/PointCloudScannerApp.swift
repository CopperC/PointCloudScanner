import SwiftUI

@main
struct PointCloudScannerApp: App {
    @AppStorage(AppAppearanceTheme.storageKey) private var themeRaw = AppAppearanceTheme.systemAuto.rawValue
    @State private var viewModel = ScanLibraryViewModel()

    var body: some Scene {
        let activeTheme = AppAppearanceTheme(rawValue: themeRaw) ?? .systemAuto
        WindowGroup {
            ThemedRootContainer(activeTheme: activeTheme, viewModel: viewModel)
                .preferredColorScheme(activeTheme.preferredColorScheme)
        }
    }
}

private struct ThemedRootContainer: View {
    let activeTheme: AppAppearanceTheme
    @Bindable var viewModel: ScanLibraryViewModel
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        RootNavigationView(viewModel: viewModel)
            .tint(activeTheme.accentColor(for: colorScheme))
    }
}
