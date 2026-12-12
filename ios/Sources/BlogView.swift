import SwiftUI

/// 博客首页：文章卡片。数据全在客户端渲染，服务端只给 posts.json。
struct BlogView: View {
    let user: APIUser

    @StateObject private var store = BlogStore()
    /// 点了哪张卡（用状态驱动跳转，避免 List 里 NavigationLink 自带的箭头）
    @State private var selectedPost: BlogPost?

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                content
            }
            .navigationTitle("博客")
            .navigationBarTitleDisplayMode(.inline)
            .task { await store.loadIndex() }
        }
    }

    @ViewBuilder
    private var content: some View {
        if !store.posts.isEmpty {
            postList
        } else if case .failed(let message) = store.state {
            VStack(spacing: 10) {
                Image(systemName: "wifi.exclamationmark")
                    .font(.system(size: 30))
                    .foregroundStyle(Theme.secondaryText)
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.center)
                Button("重试") { Task { await store.loadIndex(force: true) } }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.blue)
            }
            .padding(30)
        } else if case .loading = store.state {
            ProgressView().tint(Theme.blue)
        } else {
            ProgressView().tint(Theme.blue)
        }
    }

    private var postList: some View {
        List {
            if store.fromCache {
                Text("离线内容 · 上次同步的")
                    .font(.caption2)
                    .foregroundStyle(Theme.secondaryText)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
            ForEach(store.posts) { post in
                Button {
                    selectedPost = post
                } label: {
                    BlogCard(post: post)
                }
                .buttonStyle(.plain)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .refreshable { await store.loadIndex(force: true) }
        .navigationDestination(isPresented: Binding(
            get: { selectedPost != nil },
            set: { if !$0 { selectedPost = nil } }
        )) {
            if let post = selectedPost {
                BlogPostView(post: post, store: store)
            }
        }
    }
}

/// 一行一张卡：左文右图（有封面才出图）
private struct BlogCard: View {
    let post: BlogPost

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(post.dateText)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(Theme.secondaryText)
                    Text(post.clockText)
                        .font(.system(size: 10))
                        .foregroundStyle(Theme.secondaryText)
                        .padding(.horizontal, 7).padding(.vertical, 1)
                        .overlay(Capsule().stroke(Theme.separator, lineWidth: 1))
                }
                Text(post.title)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .lineLimit(2)
                Text(post.author)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.secondaryText)
                Text("\(post.views) 阅读 · \(post.likes) 赞 · \(post.comments) 评论")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.secondaryText.opacity(0.85))
            }
            Spacer(minLength: 0)

            if let url = imageURL(post.cover) {
                AsyncImage(url: url) { phase in
                    if case .success(let img) = phase {
                        img.resizable().scaledToFill()
                    } else {
                        Theme.fill
                    }
                }
                .frame(width: 76, height: 76)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }
        }
        .padding(14)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.separator, lineWidth: 0.5))
    }

    private func imageURL(_ path: String) -> URL? {
        BlogStore.fileURL(path)
    }
}
