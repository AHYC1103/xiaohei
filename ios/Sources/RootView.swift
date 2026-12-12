import SwiftUI

struct RootView: View {
    @EnvironmentObject private var session: Session

    var body: some View {
        Group {
            if let user = session.user {
                TabView {
                    BlogView(user: user)
                        .tabItem { Label("博客", systemImage: "doc.richtext") }

                    AccountView(user: user)
                        .tabItem { Label("账号", systemImage: "person.crop.circle") }
                }
            } else {
                AuthView()
            }
        }
        .tint(Theme.blue)
        .background(Theme.background)
        .animation(.easeInOut(duration: 0.2), value: session.user)
    }
}
