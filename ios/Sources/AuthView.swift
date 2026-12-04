import SwiftUI

enum AuthMode: String, CaseIterable, Identifiable {
    case login = "登录"
    case register = "注册"

    var id: String { rawValue }
}

struct AuthView: View {
    @AppStorage("darkMode") private var darkMode = false
    @State private var mode: AuthMode = .login
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                topBar

                ScrollView {
                    Group {
                        switch mode {
                        case .login:
                            LoginView()
                        case .register:
                            RegisterView()
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 24)
                }
                .scrollDismissesKeyboard(.interactively)

                Spacer(minLength: 0)
            }
            .navigationTitle("简登录")
            .navigationBarTitleDisplayMode(.inline)
            .background(Theme.background)
            .sheet(isPresented: $showSettings) {
                SettingsSheet()
            }
        }
    }

    /// 深浅色切换图标 + 登录/注册 + 设置图标
    private var topBar: some View {
        HStack(spacing: 14) {
            Button {
                darkMode.toggle()
            } label: {
                Image(systemName: darkMode ? "sun.max.fill" : "moon.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(Theme.text)
                    .frame(width: 34, height: 34)
                    .background(Theme.fill, in: RoundedRectangle(cornerRadius: 10))
            }
            .accessibilityLabel(darkMode ? "切换到浅色" : "切换到深色")

            Picker("模式", selection: $mode) {
                ForEach(AuthMode.allCases) { item in
                    Text(item.rawValue).tag(item)
                }
            }
            .pickerStyle(.segmented)

            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(Theme.text)
                    .frame(width: 34, height: 34)
                    .background(Theme.fill, in: RoundedRectangle(cornerRadius: 10))
            }
            .accessibilityLabel("设置")
        }
        .padding(.horizontal, 20)
        .padding(.top, 6)
    }
}
