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

    /// 数据源。以后换域名只改这一处。
    /// 数据源：PythonAnywhere 上的博客接口（末尾斜杠必须有，否则相对路径会被拼到域名根，404）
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
        cfg.timeoutIntervalForRequest = 8
        session = URLSession(configuration: cfg)

        let support = FileManager.default.urls(for: .applicationSupportDirectory,
                                               in: .userDomainMask)[0]
        cacheDir = support.appendingPathComponent("blog", isDirectory: true)
        try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
    }

    // MARK: - 索引

    func loadIndex(force: Bool = false) async {
        if !force, !posts.isEmpty { return }
        state = .loading

        // 1) 先用磁盘缓存顶上，界面立刻有东西
        if let cached = readCache("posts.json"), let index = try? decodeIndex(cached) {
            posts = index.list
            fromCache = true
            state = .loaded
        }

        // 2) 再拉网络（带了 If-None-Match 就自动 304）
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
                fromCache = true          // 有旧数据就继续显示，不打断
            }
        }
    }

    // MARK: - 正文

    /// 取文章原文（Markdown）。优先缓存，断网也能读已经读过的。
    func markdown(for post: BlogPost) async throws -> String {
        let cacheKey = "md-\(post.id).txt"
        do {
            let data = try await self.post("Blog/GetBlog", body: ["id": post.id])
            let text = try decodeContent(data)
            writeCache(cacheKey, Data(text.utf8))
            return text
        } catch {
            if let cached = readCache(cacheKey) {
                return String(decoding: cached, as: UTF8.self)
            }
            throw error
        }
    }

    // MARK: - 网络

    /// 统一 POST：body 是 JSON 对象，接口永远回 200，看 ok 字段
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

    private func get(_ path: String) async throws -> Data {
        let rel = path.hasPrefix("/") ? String(path.dropFirst()) : path
        guard let url = URL(string: rel, relativeTo: BlogStore.base) else { throw BlogError.badURL }
        var request = URLRequest(url: url)
        request.cachePolicy = .useProtocolCachePolicy
        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw BlogError.http(http.statusCode)
        }
        return data
    }

    private func decodeIndex(_ data: Data) throws -> BlogIndex {
        do {
            let r = try JSONDecoder().decode(BlogIndex.self, from: data)
            guard r.ok else { throw BlogError.server(r.error ?? "接口返回失败") }
            return r
        } catch let e as BlogError {
            throw e
        } catch {
            throw BlogError.decode(String(describing: error))
        }
    }

    private func decodeContent(_ data: Data) throws -> String {
        do {
            let r = try JSONDecoder().decode(BlogDetail.self, from: data)
            guard r.ok, let blog = r.blog else { throw BlogError.server(r.error ?? "文章不存在") }
            return blog.content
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
