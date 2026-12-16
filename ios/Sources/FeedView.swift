// FeedView.swift
// 首页「推荐」：B 站那套列表形式的壳子，内容是自家文章
// @version 2026-41

import SwiftUI

private struct FeedRow: View {
    let post: BlogPost

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            cover
            VStack(alignment: .leading, spacing: 6) {
                Text(post.title)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.text)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)

                HStack(spacing: 4) {
                    Image(systemName: "person.fill")
                        .font(.system(size: 9))
                    Text(post.author)
                        .font(.system(size: 11.5))
                }
                .foregroundStyle(Theme.secondaryText)
                .lineLimit(1)

                HStack(spacing: 4) {
                    Image(systemName: "play.square")
                        .font(.system(size: 9))
                    Text("\(FeedRow.viewsText(post.views))播放 · \(FeedRow.agoText(post.time))")
                        .font(.system(size: 11.5))
                }
                .foregroundStyle(Theme.secondaryText)
                .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: 96)
    }

    private var cover: some View {
        ZStack(alignment: .bottomTrailing) {
            Group {
                if let url = APIClient.userFileURL(post.cover), !post.cover.isEmpty {
                    AsyncImage(url: url) { phase in
                        if case .success(let img) = phase {
                            img.resizable().scaledToFill()
                        } else {
                            placeholder
                        }
                    }
                } else {
                    placeholder
                }
            }
            .frame(width: 168, height: 95)
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))

            Text("图文")
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.92))
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(Color.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                .padding(5)
        }
    }

    private var placeholder: some View {
        ZStack {
            LinearGradient(
                colors: [Theme.pink.opacity(0.55), Theme.surface],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Image(systemName: "pawprint.fill")
                .font(.system(size: 20))
                .foregroundStyle(Theme.onAccent.opacity(0.35))
        }
    }

    static func viewsText(_ n: Int) -> String {
        if n >= 10000 { return String(format: "%.1f万", Double(n) / 10000) }
        return "\(n)"
    }

    static func agoText(_ raw: String) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        guard let date = f.date(from: raw) else { return raw }
        let dt = max(0, Date().timeIntervalSince(date))
        if dt < 3600 { return "\(Int(dt / 60))分钟前" }
        if dt < 86400 { return "\(Int(dt / 3600))小时前" }
        return "\(Int(dt / 86400))天前"
    }
}

/// 首页：上面「推荐 / 热门」两个分段，下面一列 16:9 封面 + 两行标题的卡片
struct FeedView: View {
    let user: APIUser

    @StateObject private var store = BlogStore()
    @State private var tab = 0
    @State private var selected: BlogPost?
    @State private var keyword = ""
    @State private var showCompose = false

    private var items: [BlogPost] {
        let sorted = store.posts.sorted { $0.id > $1.id }
        // 「热门」按阅读量排，「推荐」按时间排
        let ordered = tab == 0 ? sorted : sorted.sorted { $0.views > $1.views }
        let k = keyword.trimmingCharacters(in: .whitespaces)
        guard !k.isEmpty else { return ordered }
        return ordered.filter {
            $0.title.localizedCaseInsensitiveContains(k) ||
            $0.author.localizedCaseInsensitiveContains(k)
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                VStack(spacing: 0) {
                    searchRow
                    sectionBar

                    if items.isEmpty && keyword.isEmpty {
                        skeletonList
                    } else if items.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 26))
                                .foregroundStyle(Theme.secondaryText)
                            Text("没搜到")
                                .font(.footnote)
                                .foregroundStyle(Theme.secondaryText)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 14) {
                                ForEach(items) { post in
                                    Button {
                                        selected = post
                                    } label: {
                                        FeedRow(post: post)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.top, 10)
                            .padding(.bottom, 26)
                        }
                        .refreshable { await store.loadIndex(force: true) }
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .navigationBar)
            .task { await store.loadIndex() }
            .sheet(isPresented: $showCompose) {
                ComposeView(user: user) {
                    Task { await store.loadIndex(force: true) }
                }
            }
            .navigationDestination(isPresented: Binding(
                get: { selected != nil },
                set: { if !$0 { selected = nil } }
            )) {
                if let post = selected {
                    BlogPostView(post: post, store: store, user: user)
                }
            }
        }
    }

    // MARK: - 搜索 + 写文章

    private var searchRow: some View {
        HStack(spacing: 8) {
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
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 40)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Theme.separator, lineWidth: 1)
            )

            Button {
                showCompose = true
            } label: {
                Image(systemName: "square.and.pencil")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.blueDark)
                    .frame(width: 40, height: 40)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(Theme.separator, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("写文章")
        }
        .padding(.horizontal, 14)
        .padding(.top, 6)
        .padding(.bottom, 2)
    }

    private var sectionBar: some View {
        HStack(spacing: 26) {
            segment("推荐", index: 0)
            segment("热门", index: 1)
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.top, 6)
        .padding(.bottom, 8)
    }

    private func segment(_ title: String, index: Int) -> some View {
        Button {
            withAnimation(.easeOut(duration: 0.18)) { tab = index }
        } label: {
            VStack(spacing: 5) {
                Text(title)
                    .font(.system(size: 16, weight: tab == index ? .semibold : .regular))
                    .foregroundStyle(tab == index ? Theme.text : Theme.secondaryText)
                Capsule()
                    .fill(tab == index ? Theme.pink : .clear)
                    .frame(width: 18, height: 3)
            }
        }
        .buttonStyle(.plain)
    }

    /// 没数据时的占位骨架，把它当成“形式”本身
    private var skeletonList: some View {
        VStack(spacing: 14) {
            ForEach(0..<6, id: \.self) { _ in
                HStack(alignment: .top, spacing: 10) {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Theme.surface)
                        .frame(width: 168, height: 95)
                    VStack(alignment: .leading, spacing: 9) {
                        ForEach(0..<2, id: \.self) { _ in
                            Capsule().fill(Theme.surface).frame(height: 12)
                        }
                        Capsule().fill(Theme.surface.opacity(0.7)).frame(width: 90, height: 10)
                        Spacer(minLength: 0)
                        Capsule().fill(Theme.surface.opacity(0.7)).frame(width: 120, height: 10)
                    }
                    .frame(height: 95)
                }
                .frame(height: 96)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.top, 10)
    }
}
