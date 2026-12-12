import SwiftUI

/// 首页：搜索 + 两列瀑布流。
struct BlogView: View {
    let user: APIUser

    @StateObject private var store = BlogStore()
    @State private var keyword = ""
    @State private var showCompose = false
    @State private var selectedPost: BlogPost?

    private var filtered: [BlogPost] {
        let k = keyword.trimmingCharacters(in: .whitespaces)
        guard !k.isEmpty else { return store.posts }
        return store.posts.filter {
            $0.title.localizedCaseInsensitiveContains(k) ||
            $0.author.localizedCaseInsensitiveContains(k)
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                VStack(spacing: 0) {
                    searchBar
                    content
                }
            }
            .navigationTitle("博客")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .compatTrailing) {
                    Button {
                        showCompose = true
                    } label: {
                        Image(systemName: "square.and.pencil")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.blueDark)
                    }
                    .accessibilityLabel("写文章")
                }
            }
            .task { await store.loadIndex() }
            .sheet(isPresented: $showCompose) {
                ComposeView(user: user) {
                    Task { await store.loadIndex(force: true) }
                }
            }
            .navigationDestination(isPresented: Binding(
                get: { selectedPost != nil },
                set: { if !$0 { selectedPost = nil } }
            )) {
                if let post = selectedPost {
                    BlogPostView(post: post, store: store, user: user)
                }
            }
        }
    }

    // MARK: - 搜索

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.secondaryText)
            TextField("搜标题或作者", text: $keyword)
                .font(.system(size: 14))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !keyword.isEmpty {
                Button {
                    keyword = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.secondaryText)
                }
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 40)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Theme.separator, lineWidth: 1)
        )
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 10)
    }

    // MARK: - 内容

    @ViewBuilder
    private var content: some View {
        if !filtered.isEmpty {
            waterFall
        } else if case .failed(let message) = store.state {
            VStack(spacing: 10) {
                Image(systemName: "wifi.exclamationmark")
                    .font(.system(size: 28))
                    .foregroundStyle(Theme.secondaryText)
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.center)
                Button("重试") { Task { await store.loadIndex(force: true) } }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.blueDark)
            }
            .padding(30)
            .frame(maxHeight: .infinity)
        } else if case .loading = store.state {
            ProgressView().tint(Theme.pink)
                .frame(maxHeight: .infinity)
        } else {
            VStack(spacing: 8) {
                Image(systemName: "doc.text")
                    .font(.system(size: 28))
                    .foregroundStyle(Theme.secondaryText)
                Text(keyword.isEmpty ? "还没有文章" : "没搜到")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
            }
            .frame(maxHeight: .infinity)
        }
    }

    private var waterFall: some View {
        ScrollView {
            if store.fromCache {
                Text("离线内容 · 上次同步的")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 6)
            }

            LazyVGrid(columns: [
                GridItem(.flexible(), spacing: 12),
                GridItem(.flexible(), spacing: 12)
            ], spacing: 12) {
                ForEach(filtered) { post in
                    Button {
                        selectedPost = post
                    } label: {
                        PostCard(post: post)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 28)
        }
        .refreshable { await store.loadIndex(force: true) }
    }
}

/// 瀑布流里的一张卡：有封面出图，没封面只出字
private struct PostCard: View {
    let post: BlogPost

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let url = APIClient.blogFileURL(post.cover) {
                AsyncImage(url: url) { phase in
                    if case .success(let img) = phase {
                        img.resizable().scaledToFill()
                    } else {
                        Theme.fill
                    }
                }
                .frame(height: 118)
                .frame(maxWidth: .infinity)
                .clipped()
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(post.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 6) {
                    Text(post.author)
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.secondaryText)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Text("\(post.views)")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(Theme.secondaryText.opacity(0.8))
                    Image(systemName: "eye")
                        .font(.system(size: 9))
                        .foregroundStyle(Theme.secondaryText.opacity(0.8))
                }
            }
            .padding(11)
        }
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Theme.separator, lineWidth: 0.6)
        )
    }
}
