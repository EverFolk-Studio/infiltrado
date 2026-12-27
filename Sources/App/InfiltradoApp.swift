import SwiftUI

@main
struct InfiltradoApp: App {
    init() {
        DiagnosticsMonitor.shared.start()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}
