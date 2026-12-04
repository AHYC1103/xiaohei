import SwiftUI

struct RootView: View {
    @EnvironmentObject private var session: Session
    @AppStorage("darkMode") private var darkMode = false

    var body: some View {
        Group {
            if let user = session.user {
                AccountView(user: user)
            } else {
                AuthView()
            }
        }
        .tint(Theme.blue)
        .background(Theme.background)
        .preferredColorScheme(darkMode ? .dark : .light)
        .animation(.easeInOut(duration: 0.2), value: session.user)
    }
}
