import SwiftUI

@main
struct SimpleAuthApp: App {
    @StateObject private var session = Session()
    @AppStorage("appearance") private var appearanceRaw = AppearanceMode.system.rawValue

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(session)
                .preferredColorScheme((AppearanceMode(rawValue: appearanceRaw) ?? .system).scheme)
        }
    }
}
