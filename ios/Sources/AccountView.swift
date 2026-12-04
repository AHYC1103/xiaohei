import SwiftUI

/// 已登录时的设置页（主界面），带退出登录
struct AccountView: View {
    let user: APIUser

    @EnvironmentObject private var session: Session
    @AppStorage("darkMode") private var darkMode = false
    @AppStorage("apiBaseURL") private var apiBaseURL = APIClient.defaultBaseURL

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("名称", value: user.name)
                    LabeledContent("ID") {
                        Text(user.id)
                            .font(.body.monospaced())
                    }
                } header: {
                    Text("账号")
                }

                Section {
                    Toggle("深色模式", isOn: $darkMode)
                } header: {
                    Text("外观")
                }

                Section {
                    TextField(APIClient.defaultBaseURL, text: $apiBaseURL)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.callout.monospaced())
                } header: {
                    Text("接口地址")
                } footer: {
                    Text("修改后自动保存。真机调试填电脑的局域网地址，例如 http://192.168.1.10:8000")
                }

                Section {
                    Button {
                        session.signOut()
                    } label: {
                        Text("退出登录")
                            .font(.body.bold())
                            .frame(maxWidth: .infinity)
                    }
                    .listRowBackground(Theme.danger)
                    .foregroundStyle(.white)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
