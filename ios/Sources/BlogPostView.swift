import SwiftUI
import Markdown

// Markdown 也导出 Text，这里统一用 SwiftUI 的
private typealias Text = SwiftUI.Text

/// 文章页：标题居中、作者栏、正文、点赞、评论区。
struct BlogPostView: View {
    let post: BlogPost
    let store: BlogStore
    let user: APIUser

    @State private var article: BlogArticle?
    @State private var document: Markdown.Document?
    @State private var errorText: String?
    @State private var loading = true
    @State private var likes = 0
    @State private var liked = false
    @State private var commentText = ""
    @State private var replyTo: BlogComment?
    @State private var sending = false
    @State private var commentError: String?
    @StateObject private var comments = CommentStore()
    @FocusState private var inputFocused: Bool

    private var title: String { article?.title ?? post.title }
    private var author: String { article?.author ?? post.author }
    private var dateText: String { article?.dateText ?? post.dateText }
    private var clockText: String { article?.clockText ?? post.clockText }
    private var views: Int { article?.views ?? post.views }

    var body: some View {
        ZStack(alignment: .bottom) {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    body_

                    if let errorText {
                        Text(errorText)
                            .font(.footnote)
                            .foregroundStyle(Theme.secondaryText)
                            .padding(.top, 12)
                    }

                    likeRow
                    CommentSection(
                        comments: comments.items,
                        loading: comments.loading,
                        currentUser: user.name,
                        onReply: { target in
                            replyTo = target
                            inputFocused = true
                        },
                        onLike: { c in
                            Task { await comments.like(c) }
                        },
                        onDelete: { c in
                            Task { await comments.delete(c, blogID: post.id) }
                        }
                    )
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 96)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollDismissesKeyboard(.interactively)

            inputBar
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if document == nil && article == nil { await load() }
        }
        .task {
            if comments.items.isEmpty { await comments.load(blogID: post.id) }
        }
    }

    // MARK: - 头部

    private var header: some View {
        VStack(spacing: 10) {
            Text(title)
                .font(.system(size: 23, weight: .bold))
                .foregroundStyle(Theme.text)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)

            HStack(spacing: 6) {
                Text(author)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.text)
                Text(dateText)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Theme.secondaryText)
                Text(clockText)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Theme.secondaryText)
                Text("· \(views) 阅读")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.secondaryText)
            }
            .frame(maxWidth: .infinity)

            Rectangle()
                .fill(Theme.separator)
                .frame(height: 1)
                .padding(.top, 4)
        }
    }

    // MARK: - 正文

    @ViewBuilder
    private var body_: some View {
        if loading {
            ProgressView()
                .tint(Theme.pink)
                .frame(maxWidth: .infinity)
                .padding(.top, 40)
        } else if let document {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(document.children.enumerated()), id: \.offset) { _, block in
                    BlockView(block: block, resolveImage: { APIClient.blogFileURL($0) })
                }
            }
            .padding(.top, 14)
            .textSelection(.enabled)
        }
    }

    // MARK: - 点赞

    private var likeRow: some View {
        HStack {
            Spacer()
            Button {
                guard !liked else { return }
                liked = true
                likes += 1
                Task {
                    do {
                        let n = try await store.like(id: post.id)
                        await MainActor.run { likes = n }
                    } catch {
                        await MainActor.run {
                            liked = false
                            likes = max(likes - 1, 0)
                        }
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: liked ? "heart.fill" : "heart")
                        .font(.system(size: 14))
                    Text("\(likes)")
                        .font(.system(size: 13, weight: .medium))
                }
                .foregroundStyle(liked ? Theme.red : Theme.secondaryText)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(Theme.surface, in: Capsule())
                .overlay(Capsule().stroke(Theme.separator, lineWidth: 1))
            }
            Spacer()
        }
        .padding(.vertical, 22)
    }

    // MARK: - 评论输入

    private var inputBar: some View {
        VStack(spacing: 0) {
            if let replyTo {
                HStack(spacing: 6) {
                    Text("回复 \(replyTo.name)")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.blueDark)
                    Spacer()
                    Button {
                        self.replyTo = nil
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Theme.secondaryText)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
            }

            if let commentError {
                Text(commentError)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.danger)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 18)
                    .padding(.top, 6)
            }

            HStack(spacing: 10) {
                TextField(replyTo == nil ? "说点什么…" : "回复 \(replyTo?.name ?? "")…", text: $commentText, axis: .vertical)
                    .font(.system(size: 14))
                    .lineLimit(1...4)
                    .focused($inputFocused)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(Theme.separator, lineWidth: 1)
                    )

                Button {
                    send()
                } label: {
                    if sending {
                        ProgressView().tint(Theme.onAccent)
                            .frame(width: 36, height: 36)
                            .background(Theme.pink, in: Circle())
                    } else {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(Theme.onAccent)
                            .frame(width: 36, height: 36)
                            .background(canSend ? Theme.pink : Theme.fill, in: Circle())
                    }
                }
                .disabled(!canSend || sending)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
        }
        .background(.ultraThinMaterial)
    }

    private var canSend: Bool {
        !commentText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // MARK: - 动作

    private func load() async {
        loading = true
        do {
            let art = try await store.article(for: post.id)
            await MainActor.run {
                article = art
                likes = art.likes
                document = Markdown.Document(parsing: art.content, options: [.parseBlockDirectives])
                loading = false
            }
        } catch {
            await MainActor.run {
                errorText = (error as? LocalizedError)?.errorDescription ?? "正文没拿到"
                loading = false
            }
        }
    }

    private func send() {
        let text = commentText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !sending else { return }

        // 服务端按 1 KB 卡正文
        guard text.utf8.count <= 1024 else {
            commentError = "正文最多 1 KB"
            return
        }

        sending = true
        commentError = nil
        let parent = replyTo

        Task {
            do {
                _ = try await APIClient.addComment(
                    blogID: post.id,
                    name: user.name,
                    content: text,
                    parentID: parent?.id ?? ""
                )
                await comments.load(blogID: post.id)
                await MainActor.run {
                    sending = false
                    commentText = ""
                    replyTo = nil
                    inputFocused = false
                }
            } catch {
                await MainActor.run {
                    sending = false
                    commentError = (error as? APIError)?.message ?? "发送失败"
                }
            }
        }
    }
}
