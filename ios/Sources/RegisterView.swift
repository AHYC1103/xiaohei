import SwiftUI

struct RegisterView: View {
    @EnvironmentObject private var session: Session

    /// 切回登录页，由 AuthView 注入
    var onLogin: () -> Void = {}

    @State private var name = ""
    @State private var password = ""
    @State private var confirm = ""
    @State private var errorText: String?
    @State private var isLoading = false
    @FocusState private var focused: Field?

    private enum Field { case name, password, confirm }

    var body: some View {
        VStack(spacing: 22) {
            header
            fields

            if let errorText {
                ErrorBanner(text: errorText)
            }

            PrimaryButton(title: "注册", isLoading: isLoading, action: submit)

            TextLinkButton(prefix: "已经有账号了？", title: "去登录", action: onLogin)
                .padding(.top, 2)
        }
        .animation(.easeOut(duration: 0.2), value: errorText)
    }

    // MARK: - 头部

    private var header: some View {
        VStack(spacing: 6) {
            Text("注册")
                .font(.system(size: 27, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.text)

            Text("名称和密码必填，其它之后在账号页补")
                .font(.system(size: 13))
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 18)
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
                SecureField("密码", text: $password)
                    .font(.system(size: 15))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .textContentType(.newPassword)
                    .submitLabel(.next)
                    .focused($focused, equals: .password)
                    .onSubmit { focused = .confirm }
            }

            FieldShell(icon: "lock.rotation", focused: focused == .confirm) {
                SecureField("再输一次密码", text: $confirm)
                    .font(.system(size: 15))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .textContentType(.newPassword)
                    .submitLabel(.go)
                    .focused($focused, equals: .confirm)
                    .onSubmit(submit)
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
        guard trimmedName.count <= 340 else {
            errorText = "名称最多 340 字"
            return
        }
        guard !password.isEmpty else {
            errorText = "请输入密码"
            return
        }
        guard password == confirm else {
            errorText = "两次输入的密码不一样"
            return
        }

        isLoading = true
        let secret = password

        Task {
            do {
                let user = try await APIClient.register(name: trimmedName, password: secret)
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
