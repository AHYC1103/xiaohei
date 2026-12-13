import SwiftUI

struct RootView: View {
    @EnvironmentObject private var session: Session

    var body: some View {
        Group {
            if let user = session.user {
                TabView {
                    FeedView(user: user)
                        .tabItem { Label("推荐", systemImage: "play.rectangle.fill") }

                    BlogView(user: user)
                        .tabItem { Label("博客", systemImage: "square.grid.2x2") }

                    AccountView(user: user)
                        .tabItem { Label("我的", systemImage: "person.crop.circle") }
                }
                .tint(Theme.blueDark)
            } else {
                AuthView()
            }
        }
        .background(Theme.background)
        .animation(.easeInOut(duration: 0.2), value: session.user)
    }
}
