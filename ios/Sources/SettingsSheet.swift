import SwiftUI

/// 未登录时的设置页（弹窗）
struct SettingsSheet: View {
    @AppStorage("darkMode") private var darkMode = false
    @AppStorage("apiBaseURL") private var apiBaseURL = APIClient.defaultBaseURL

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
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
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .compatTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}
