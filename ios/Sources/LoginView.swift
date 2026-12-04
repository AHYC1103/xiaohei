import SwiftUI

struct LoginView: View {
    @EnvironmentObject private var session: Session

    @State private var name = ""
    @State private var password = ""
    @State private var errorText: String?
    @State private var isLoading = false
    @FocusState private var focused: Field?

    private enum Field { case name, password }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                FieldLabel(text: "名称")
                TextField("输入名称", text: $name)
                    .textContentType(.username)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.next)
                    .focused($focused, equals: .name)
                    .onSubmit { focused = .password }
                    .inputFieldStyle()
            }

            VStack(alignment: .leading, spacing: 6) {
                FieldLabel(text: "密码")
                SecureField("输入密码", text: $password)
                    .textContentType(.password)
                    .submitLabel(.go)
                    .focused($focused, equals: .password)
                    .onSubmit { submit() }
                    .inputFieldStyle()
            }

            if let errorText {
                Text(errorText)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }

            PrimaryButton(title: "登录", isLoading: isLoading, action: submit)
                .padding(.top, 4)

            Spacer()
        }
    }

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
                let id = try await APIClient.login(name: trimmedName, password: secret)
                await MainActor.run {
                    isLoading = false
                    session.signIn(user: APIUser(id: id, name: trimmedName))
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
