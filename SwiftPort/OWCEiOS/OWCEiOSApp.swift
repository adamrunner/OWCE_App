import SwiftUI

@main
struct OWCEiOSApp: App {
    @StateObject private var settings = AppSettings()

    var body: some Scene {
        WindowGroup {
            BoardListView()
                .environmentObject(settings)
        }
    }
}
