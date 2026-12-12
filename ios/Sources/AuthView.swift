import SwiftUI

enum AuthMode: String, CaseIterable, Identifiable {
    case login = "登录"
    case register = "注册"

    var id: String { rawValue }
}

struct AuthView: View {
    @AppStorage("appearance") private var appearanceRaw = AppearanceMode.system.rawValue
    @Environment(\.colorScheme) private var colorScheme
    @State private var mode: AuthMode = .login
    @State private var showSettings = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            // 顶部一团柔光，让纯色背景不闷
            Circle()
                .fill(Theme.pink.opacity(0.30))
                .frame(width: 360, height: 360)
                .blur(radius: 80)
                .offset(y: -250)
                .allowsHitTesting(false)

            VStack(spacing: 0) {
                topBar

                ScrollView {
                    VStack(spacing: 22) {
                        switch mode {
                        case .login:
                            LoginView(onRegister: { switchTo(.register) })
                                .transition(.asymmetric(
                                    insertion: .move(edge: .leading).combined(with: .opacity),
                                    removal: .opacity
                                ))
                        case .register:
                            RegisterView(onLogin: { switchTo(.login) })
                                .transition(.asymmetric(
                                    insertion: .move(edge: .trailing).combined(with: .opacity),
                                    removal: .opacity
                                ))
                        }

                        Text("2.0.0 (20)")
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.secondaryText.opacity(0.65))
                            .padding(.top, 10)
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 14)
                    .padding(.bottom, 44)
                }
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheet()
        }
    }

    private func switchTo(_ target: AuthMode) {
        guard mode != target else { return }
        withAnimation(.easeInOut(duration: 0.22)) { mode = target }
    }

    /// 深浅色切换 + 设置
    private var topBar: some View {
        HStack(spacing: 10) {
            iconButton(
                systemName: colorScheme == .dark ? "moon.fill" : "sun.max.fill",
                label: colorScheme == .dark ? "切换到浅色" : "切换到深色"
            ) {
                appearanceRaw = (colorScheme == .dark ? AppearanceMode.light : AppearanceMode.dark).rawValue
            }

            Spacer()

            iconButton(systemName: "gearshape.fill", label: "设置") {
                showSettings = true
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 8)
    }

    private func iconButton(systemName: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.text)
                .frame(width: 36, height: 36)
                .background(Theme.fill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .accessibilityLabel(label)
    }
}
