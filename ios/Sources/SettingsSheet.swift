import SwiftUI

/// 未登录时的设置页（弹窗）
struct SettingsSheet: View {
    @AppStorage("appearance") private var appearanceRaw = AppearanceMode.system.rawValue
    @AppStorage("apiBaseURL") private var apiBaseURL = APIClient.defaultBaseURL

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("外观", selection: $appearanceRaw) {
                        ForEach(AppearanceMode.allCases) { mode in
                            Label(mode.title, systemImage: mode.icon).tag(mode.rawValue)
                        }
                    }
                    .pickerStyle(.navigationLink)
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
