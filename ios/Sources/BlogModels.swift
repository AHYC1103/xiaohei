import Foundation

/// 一篇文章的索引信息（服务端只给数据，渲染在客户端）
struct BlogPost: Identifiable, Decodable, Equatable {
    let id: String
    let title: String
    let cover: String
    let author: String
    let views: Int
    let likes: Int
    let comments: Int
    /// "2026-12-12 16:20:00"
    let time: String

    enum CodingKeys: String, CodingKey {
        case id, title, cover, author, views, likes, comments, time
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(String.self, forKey: .id)) ?? ""
        title = (try? c.decode(String.self, forKey: .title)) ?? ""
        cover = (try? c.decode(String.self, forKey: .cover)) ?? ""
        author = (try? c.decode(String.self, forKey: .author)) ?? ""
        views = (try? c.decode(Int.self, forKey: .views)) ?? 0
        likes = (try? c.decode(Int.self, forKey: .likes)) ?? 0
        comments = (try? c.decode(Int.self, forKey: .comments)) ?? 0
        time = (try? c.decode(String.self, forKey: .time)) ?? ""
    }

    /// 2026-12-12
    var dateText: String {
        time.count >= 10 ? String(time.prefix(10)) : time
    }

    /// 16:20
    var clockText: String {
        guard time.count >= 16 else { return "" }
        return String(time.dropFirst(11).prefix(5))
    }
}

/// POST /Blog/GetBlogInfo
struct BlogIndex: Decodable {
    let success: Bool
    let total: Int?
    let blogs: [BlogPost]?
    let error: String?

    var list: [BlogPost] { blogs ?? [] }
}

/// POST /Blog/GetBlog
struct BlogDetail: Decodable {
    let success: Bool
    let blog: BlogDetailBody?
    let error: String?
}

struct BlogDetailBody: Decodable {
    let id: String?
    let title: String?
    let content: String?
    let cover: String?
    let time: String?
    let author: String?
    let views: Int?
    let likes: Int?
    let comments: Int?
}

enum BlogError: LocalizedError {
    case badURL
    case http(Int)
    case server(String)
    case decode(String)

    var errorDescription: String? {
        switch self {
        case .badURL: return "数据地址不对"
        case .http(let code): return "服务端返回 HTTP \(code)"
        case .server(let message): return message
        case .decode(let detail): return "数据解析失败：\(detail)"
        }
    }
}
