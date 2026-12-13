import SwiftUI

/// 评论数据层：一层列表 + 每条带 replies。
@MainActor
final class CommentStore: ObservableObject {
    @Published private(set) var items: [BlogComment] = []
    @Published private(set) var loading = false

    func load(blogID: String) async {
        loading = items.isEmpty
        defer { loading = false }
        if let list = try? await APIClient.commentList(blogID: blogID) {
            items = list
        }
    }

    func like(_ comment: BlogComment) async {
        guard let n = try? await APIClient.likeComment(id: comment.id) else { return }
        patch(comment.id) { c in
            BlogComment(likes: n, from: c)
        }
    }

    func delete(_ comment: BlogComment, blogID: String) async {
        guard (try? await APIClient.deleteComment(name: comment.name, id: comment.id)) != nil else { return }
        await load(blogID: blogID)
    }

    private func patch(_ id: String, _ transform: (BlogComment) -> BlogComment) {
        items = items.map { root in
            if root.id == id { return transform(root) }
            var copy = root
            copy.replies = root.replies.map { $0.id == id ? transform($0) : $0 }
            return copy
        }
    }
}

extension BlogComment {
    /// 复制一份，只改点赞数（结构体没有成员初始化器，这里手动造）
    init(likes: Int, from c: BlogComment) {
        self.id = c.id
        self.parentID = c.parentID
        self.parentName = c.parentName
        self.name = c.name
        self.content = c.content
        self.likes = likes
        self.time = c.time
        self.files = c.files
        self.replies = c.replies
    }
}

/// 评论区：一级评论 + 楼中楼（只做两层）
struct CommentSection: View {
    let comments: [BlogComment]
    let loading: Bool
    let currentUser: String
    let onReply: (BlogComment) -> Void
    let onLike: (BlogComment) -> Void
    let onDelete: (BlogComment) -> Void

    private var total: Int {
        comments.reduce(0) { $0 + 1 + $1.replies.count }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 6) {
                Text("评论")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.text)
                Text("\(total)")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(Theme.secondaryText)
                Spacer()
            }

            Rectangle()
                .fill(Theme.separator)
                .frame(height: 1)

            if loading {
                ProgressView().tint(Theme.pink).frame(maxWidth: .infinity)
            } else if comments.isEmpty {
                Text("还没有评论，来说一句")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.secondaryText)
                    .padding(.vertical, 10)
            } else {
                ForEach(comments) { c in
                    VStack(alignment: .leading, spacing: 10) {
                        CommentRow(
                            comment: c,
                            currentUser: currentUser,
                            onReply: { onReply(c) },
                            onLike: { onLike(c) },
                            onDelete: { onDelete(c) }
                        )

                        if !c.replies.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                ForEach(c.replies) { r in
                                    CommentRow(
                                        comment: r,
                                        currentUser: currentUser,
                                        isReply: true,
                                        onReply: { onReply(r) },
                                        onLike: { onLike(r) },
                                        onDelete: { onDelete(r) }
                                    )
                                }
                            }
                            .padding(.leading, 12)
                            .overlay(alignment: .leading) {
                                Rectangle()
                                    .fill(Theme.separator)
                                    .frame(width: 2)
                            }
                            .padding(.leading, 2)
                        }
                    }
                }
            }
        }
        .padding(.bottom, 10)
    }
}

private struct CommentRow: View {
    let comment: BlogComment
    let currentUser: String
    var isReply = false
    let onReply: () -> Void
    let onLike: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            Circle()
                .fill(Theme.fill)
                .frame(width: isReply ? 24 : 28, height: isReply ? 24 : 28)
                .overlay(
                    Text(String(comment.name.prefix(1)))
                        .font(.system(size: isReply ? 10 : 11, weight: .semibold))
                        .foregroundStyle(Theme.blueDark)
                )

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(comment.name)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.text)
                    if !comment.parentName.isEmpty && isReply {
                        Text("回复 \(comment.parentName)")
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.secondaryText)
                    }
                    Text(comment.clockText)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(Theme.secondaryText.opacity(0.8))
                }

                Text(comment.content)
                    .font(.system(size: 13.5))
                    .foregroundStyle(Theme.text)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 14) {
                    Button(action: onLike) {
                        HStack(spacing: 3) {
                            Image(systemName: "hand.thumbsup")
                                .font(.system(size: 10))
                            Text("\(comment.likes)")
                                .font(.system(size: 10))
                        }
                        .foregroundStyle(Theme.secondaryText)
                    }
                    Button(action: onReply) {
                        Text("回复")
                            .font(.system(size: 10))
                            .foregroundStyle(Theme.secondaryText)
                    }
                    if comment.name == currentUser {
                        Button(action: onDelete) {
                            Text("删除")
                                .font(.system(size: 10))
                                .foregroundStyle(Theme.danger.opacity(0.85))
                        }
                    }
                }
                .padding(.top, 1)
            }
            Spacer(minLength: 0)
        }
    }
}
