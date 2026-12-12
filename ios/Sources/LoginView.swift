import SwiftUI

struct LoginView: View {
    @EnvironmentObject private var session: Session

    /// 切到注册页，由 AuthView 注入
    var onRegister: () -> Void = {}

    @State private var name = ""
    @State private var password = ""
    @State private var showPassword = false
    @State private var errorText: String?
    @State private var isLoading = false
    @FocusState private var focused: Field?

    private enum Field { case name, password }

    var body: some View {
        VStack(spacing: 22) {
            brand
            fields

            if let errorText {
                ErrorBanner(text: errorText)
            }

            PrimaryButton(title: "登录", isLoading: isLoading, action: submit)

            TextLinkButton(prefix: "还没有账号？", title: "注册一个", action: onRegister)
                .padding(.top, 2)
        }
        .animation(.easeOut(duration: 0.2), value: errorText)
    }

    // MARK: - 头部

    private var brand: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(Theme.surface)
                    .frame(width: 86, height: 86)
                    .overlay(
                        Circle().strokeBorder(Theme.pink.opacity(0.55), lineWidth: 1.5)
                    )
                    .shadow(color: Theme.pink.opacity(0.40), radius: 20, y: 9)

                Image(systemName: "pawprint.fill")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(Theme.blueDark)
            }

            VStack(spacing: 6) {
                Text("简登录")
                    .font(.system(size: 27, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.text)

                Text("登进来，继续写")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.secondaryText)
            }
        }
        .padding(.top, 6)
        .padding(.bottom, 2)
    }

    // MARK: - 输入

    private var fields: some View {
        VStack(spacing: 12) {
            FieldShell(icon: "person.fill", focused: focused == .name) {
                TextField("名称", text: $name)
                    .font(.system(size: 15))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .textContentType(.username)
                    .submitLabel(.next)
                    .focused($focused, equals: .name)
                    .onSubmit { focused = .password }
            }

            FieldShell(icon: "lock.fill", focused: focused == .password) {
                Group {
                    if showPassword {
                        TextField("密码", text: $password)
                    } else {
                        SecureField("密码", text: $password)
                    }
                }
                .font(.system(size: 15))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .textContentType(.password)
                .submitLabel(.go)
                .focused($focused, equals: .password)
                .onSubmit(submit)
            } trailing: {
                Button {
                    showPassword.toggle()
                } label: {
                    Image(systemName: showPassword ? "eye.slash.fill" : "eye.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.secondaryText)
                        .frame(width: 26, height: 26)
                }
                .accessibilityLabel(showPassword ? "隐藏密码" : "显示密码")
            }
        }
    }

    // MARK: - 提交

    private func submit() {
        guard !isLoading else { return }
        focused = nil
        errorText = nil

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedName.isEmpty else {
            errorText = "请输入名称"
            return
        }
        guard !password.isEmpty else {
            errorText = "请输入密码"
            return
        }

        isLoading = true
        let secret = password

        Task {
            do {
                let user = try await APIClient.login(name: trimmedName, password: secret)
                await MainActor.run {
                    isLoading = false
                    session.signIn(user: APIUser(id: user.id, name: user.name))
                }
            } catch let error as APIError {
                await MainActor.run {
                    isLoading = false
                    errorText = error.message
                }
            } catch {
                await MainActor.run {
                    isLoading = false
                    errorText = error.localizedDescription
                }
            }
        }
    }
}
