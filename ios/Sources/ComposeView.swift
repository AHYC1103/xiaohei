import SwiftUI

/// 写文章：标题 + 正文，发布后回调刷新列表。
struct ComposeView: View {
    let user: APIUser
    var onPublished: () -> Void = {}

    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var content = ""
    @State private var errorText: String?
    @State private var sending = false
    @FocusState private var focusBody: Bool

    private var canPublish: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !sending
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                VStack(alignment: .leading, spacing: 14) {
                    TextField("标题", text: $title, axis: .vertical)
                        .font(.system(size: 20, weight: .semibold))
                        .lineLimit(1...3)
                        .padding(.top, 6)

                    Rectangle()
                        .fill(Theme.separator)
                        .frame(height: 1)

                    ZStack(alignment: .topLeading) {
                        if content.isEmpty {
                            Text("正文，支持 Markdown")
                                .font(.system(size: 15))
                                .foregroundStyle(Theme.secondaryText.opacity(0.7))
                                .padding(.top, 8)
                                .padding(.leading, 4)
                        }
                        TextEditor(text: $content)
                            .font(.system(size: 15))
                            .lineSpacing(5)
                            .scrollContentBackground(.hidden)
                            .focused($focusBody)
                    }

                    if let errorText {
                        Text(errorText)
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.danger)
                    }

                    HStack {
                        Text("\(content.count) 字")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(Theme.secondaryText)
                        Spacer()
                        Text("标题最多 340 字")
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.secondaryText.opacity(0.7))
                    }
                }
                .padding(.horizontal, 20)
            }
            .navigationTitle("写文章")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                        .foregroundStyle(Theme.secondaryText)
                }
                ToolbarItem(placement: .compatTrailing) {
                    Button {
                        publish()
                    } label: {
                        if sending {
                            ProgressView().tint(Theme.blueDark)
                        } else {
                            Text("发布")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(canPublish ? Theme.blueDark : Theme.secondaryText)
                        }
                    }
                    .disabled(!canPublish)
                }
            }
        }
    }

    private func publish() {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let body = content.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !t.isEmpty, !body.isEmpty else {
            errorText = "标题和正文都要写"
            return
        }
        guard t.count <= 340 else {
            errorText = "标题最多 340 字"
            return
        }

        sending = true
        errorText = nil

        Task {
            do {
                _ = try await APIClient.addBlog(name: user.name, title: t, content: body)
                await MainActor.run {
                    sending = false
                    onPublished()
                    dismiss()
                }
            } catch {
                await MainActor.run {
                    sending = false
                    errorText = (error as? APIError)?.message ?? "发布失败"
                }
            }
        }
    }
}
