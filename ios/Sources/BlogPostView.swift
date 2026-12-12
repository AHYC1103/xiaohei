import SwiftUI
import Markdown

// Markdown 也导出 Text，这里统一用 SwiftUI 的
private typealias Text = SwiftUI.Text

/// 文章页：把 Markdown 解析成块，逐块渲染。
struct BlogPostView: View {
    let post: BlogPost
    let store: BlogStore

    @State private var document: Markdown.Document?
    @State private var errorText: String?
    @State private var loading = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text(post.title)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(Theme.text)
                    .padding(.top, 6)

                HStack(spacing: 8) {
                    Text(post.date).font(.system(size: 11, design: .monospaced))
                    Text(post.time).font(.system(size: 11, design: .monospaced))
                    Text("约 \(post.minutes) 分钟 · \(post.words) 字").font(.system(size: 11))
                }
                .foregroundStyle(Theme.secondaryText)

                Rectangle().fill(Theme.separator).frame(height: 1).padding(.vertical, 8)

                if loading {
                    ProgressView().tint(Theme.blue).frame(maxWidth: .infinity).padding(.top, 40)
                } else if let errorText {
                    Text(errorText)
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                } else if let document {
                    ForEach(Array(document.children.enumerated()), id: \.offset) { _, block in
                        BlockView(block: block, resolveImage: resolve)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 40)
            .frame(maxWidth: .infinity, alignment: .leading)
            .textSelection(.enabled)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard document == nil else { return }
            do {
                let text = try await store.markdown(for: post)
                document = Markdown.Document(parsing: text, options: [.parseBlockDirectives])
                loading = false
            } catch {
                errorText = (error as? LocalizedError)?.errorDescription ?? "正文没拿到"
                loading = false
            }
        }
    }

    /// Markdown 里的图片是相对路径（Image/png.png），补成绝对地址
    private func resolve(_ path: String) -> URL? {
        guard !path.isEmpty else { return nil }
        if path.hasPrefix("http") { return URL(string: path) }
        let rel = path.hasPrefix("/") ? String(path.dropFirst()) : path
        return URL(string: "blog/" + rel, relativeTo: BlogStore.base)
    }
}
