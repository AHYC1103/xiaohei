import Foundation

/// 一篇文章的索引信息（服务端只给数据，渲染在客户端）
struct BlogPost: Identifiable, Decodable, Equatable {
    let id: String
    let title: String
    let desc: String
    let cover: String
    let date: String
    let time: String
    let words: Int
    let minutes: Int

    enum CodingKeys: String, CodingKey {
        case id, title, desc, cover, date, time, words, minutes
    }
}

/// POST /Blog/GetBlogInfo
struct BlogIndex: Decodable {
    let ok: Bool
    let count: Int?
    let blogs: [BlogPost]?
    let error: String?

    var list: [BlogPost] { blogs ?? [] }
}

/// POST /Blog/GetBlog
struct BlogDetail: Decodable {
    let ok: Bool
    let blog: BlogBody?
    let error: String?
}

struct BlogBody: Decodable {
    let id: String
    let title: String
    let content: String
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
