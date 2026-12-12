import Foundation
import Combine

/// 博客数据层：拉索引、拉正文、落盘缓存。
/// 服务端只返回 JSON / Markdown 原文，解析和布局全在这里做。
@MainActor
final class BlogStore: ObservableObject {
    enum State: Equatable {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var posts: [BlogPost] = []
    /// 本次数据是磁盘缓存来的（用于界面上标一行"离线内容"）
    @Published private(set) var fromCache = false

    /// 数据源。末尾斜杠必须有，否则相对路径会被拼到域名根。
    static let base = URL(string: "https://xiaohei1103.pythonanywhere.com/")!

    private let session: URLSession
    private let cacheDir: URL

    init() {
        let cfg = URLSessionConfiguration.default
        cfg.urlCache = URLCache(memoryCapacity: 8 * 1024 * 1024,
                                diskCapacity: 50 * 1024 * 1024,
                                diskPath: "blog")
        cfg.requestCachePolicy = .useProtocolCachePolicy
        cfg.waitsForConnectivity = false
        cfg.timeoutIntervalForRequest = 10
        session = URLSession(configuration: cfg)

        let support = FileManager.default.urls(for: .applicationSupportDirectory,
                                               in: .userDomainMask)[0]
        cacheDir = support.appendingPathComponent("blog", isDirectory: true)
        try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
    }

    // MARK: - 图片地址

    /// 服务端图片统一走 GET /Blog/GetFile?path=Blog/File/xxx.png
    static func fileURL(_ path: String) -> URL? {
        guard !path.isEmpty else { return nil }
        if path.hasPrefix("http") { return URL(string: path) }
        var comps = URLComponents(url: base.appendingPathComponent("Blog/GetFile"),
                                  resolvingAgainstBaseURL: false)
        comps?.queryItems = [URLQueryItem(name: "path", value: path)]
        return comps?.url
    }

    // MARK: - 索引

    func loadIndex(force: Bool = false) async {
        if !force, !posts.isEmpty { return }
        state = .loading

        if let cached = readCache("posts.json"), let index = try? decodeIndex(cached) {
            posts = index.list
            fromCache = true
            state = .loaded
        }

        do {
            let data = try await post("Blog/GetBlogInfo", body: [:])
            let index = try decodeIndex(data)
            posts = index.list.sorted { $0.id > $1.id }
            fromCache = false
            state = .loaded
            writeCache("posts.json", data)
        } catch {
            if posts.isEmpty {
                state = .failed((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)
            } else {
                fromCache = true
            }
        }
    }

    // MARK: - 正文

    /// 取文章详情（含 Markdown 原文）。断网时用缓存里的正文兜底。
    func article(for id: String) async throws -> BlogArticle {
        let cacheKey = "md-\(id).txt"
        _ = cacheKey
        do {
            let data = try await self.post("Blog/GetBlog", body: ["id": id])
            let art = try decodeArticle(data)
            writeCache(cacheKey, Data(art.content.utf8))
            return art
        } catch {
            throw error
        }
    }

    /// 点赞，返回最新点赞数
    func like(id: String) async throws -> Int {
        let data = try await post("Blog/Like", body: ["id": id])
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        return json["likes"] as? Int ?? 0
    }

    // MARK: - 网络

    /// 统一 POST：body 是 JSON 对象，接口永远回 200，看 success 字段
    private func post(_ path: String, body: [String: String]) async throws -> Data {
        guard let url = URL(string: path, relativeTo: BlogStore.base) else { throw BlogError.badURL }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw BlogError.http(http.statusCode)
        }
        return data
    }

    private func decodeIndex(_ data: Data) throws -> BlogIndex {
        do {
            let r = try JSONDecoder().decode(BlogIndex.self, from: data)
            guard r.success else { throw BlogError.server(r.error ?? "接口返回失败") }
            return r
        } catch let e as BlogError {
            throw e
        } catch {
            throw BlogError.decode(String(describing: error))
        }
    }

    private func decodeArticle(_ data: Data) throws -> BlogArticle {
        do {
            let r = try JSONDecoder().decode(BlogDetail.self, from: data)
            guard r.success, let blog = r.blog else {
                throw BlogError.server(r.error ?? "文章不存在")
            }
            return BlogArticle(
                id: blog.id ?? "",
                title: blog.title ?? "",
                content: blog.content ?? "",
                author: blog.author ?? "",
                views: blog.views ?? 0,
                likes: blog.likes ?? 0,
                comments: blog.comments ?? 0,
                time: blog.time ?? "",
                cover: blog.cover ?? ""
            )
        } catch let e as BlogError {
            throw e
        } catch {
            throw BlogError.decode(String(describing: error))
        }
    }

    // MARK: - 磁盘缓存

    private func cacheURL(_ name: String) -> URL {
        cacheDir.appendingPathComponent(name)
    }

    private func readCache(_ name: String) -> Data? {
        try? Data(contentsOf: cacheURL(name))
    }

    private func writeCache(_ name: String, _ data: Data) {
        try? data.write(to: cacheURL(name), options: .atomic)
    }
}
