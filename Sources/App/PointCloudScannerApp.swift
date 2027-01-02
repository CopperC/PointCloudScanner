import SwiftUI

@main
struct PointCloudScannerApp: App {
    @AppStorage(AppAppearanceTheme.storageKey) private var themeRaw = AppAppearanceTheme.hpsDark.rawValue
    @State private var viewModel = ScanLibraryViewModel()

    var body: some Scene {
        let activeTheme = AppAppearanceTheme(rawValue: themeRaw) ?? .hpsDark
        WindowGroup {
            RootNavigationView(viewModel: viewModel)
                .preferredColorScheme(activeTheme.preferredColorScheme)
                .tint(activeTheme.accentColor)
        }
    }
}
