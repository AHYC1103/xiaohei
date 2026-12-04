import SwiftUI

struct RegisterView: View {
    @EnvironmentObject private var session: Session

    @State private var name = ""
    @State private var password = ""
    @State private var errorText: String?
    @State private var isLoading = false
    @FocusState private var focused: Field?

    private enum Field { case name, password }

    private var nameRule: String { "仅限字母与数字，长度小于 64 位" }
    private var passwordRule: String { "长度至少 8 位" }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                FieldLabel(text: "名称")
                TextField("字母或数字", text: $name)
                    .textContentType(.username)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.next)
                    .focused($focused, equals: .name)
                    .onSubmit { focused = .password }
                    .inputFieldStyle()
                Text(nameRule)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 6) {
                FieldLabel(text: "密码")
                SecureField("至少 8 位", text: $password)
                    .textContentType(.newPassword)
                    .submitLabel(.go)
                    .focused($focused, equals: .password)
                    .onSubmit { submit() }
                    .inputFieldStyle()
                Text(passwordRule)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            if let errorText {
                Text(errorText)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }

            PrimaryButton(title: "注册", isLoading: isLoading, action: submit)
                .padding(.top, 4)

            Spacer()
        }
    }

    private func submit() {
        guard !isLoading else { return }
        focused = nil
        errorText = nil

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)

        guard trimmedName.range(of: "^[A-Za-z0-9]{1,63}$", options: .regularExpression) != nil else {
            errorText = "名称仅限字母与数字，长度小于 64 位"
            return
        }
        guard password.count >= 8 else {
            errorText = "密码长度至少 8 位"
            return
        }

        isLoading = true
        let secret = password

        Task {
            do {
                let id = try await APIClient.register(name: trimmedName, password: secret)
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
