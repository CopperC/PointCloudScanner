import SwiftUI

@main
struct PointCloudScannerApp: App {
    @State private var viewModel = ScanLibraryViewModel()

    var body: some Scene {
        WindowGroup {
            RootNavigationView(viewModel: viewModel)
        }
    }
}
