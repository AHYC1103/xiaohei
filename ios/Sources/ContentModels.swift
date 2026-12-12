import Foundation

/// 文章正文 + 元信息（POST /Blog/GetBlog）
struct BlogArticle: Decodable, Equatable {
    let id: String
    let title: String
    let content: String
    let author: String
    let views: Int
    let likes: Int
    let comments: Int
    let time: String
    let cover: String

    enum CodingKeys: String, CodingKey {
        case id, title, content, author, views, likes, comments, time, cover
    }

    init(id: String, title: String, content: String, author: String,
         views: Int, likes: Int, comments: Int, time: String, cover: String) {
        self.id = id
        self.title = title
        self.content = content
        self.author = author
        self.views = views
        self.likes = likes
        self.comments = comments
        self.time = time
        self.cover = cover
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(String.self, forKey: .id)) ?? ""
        title = (try? c.decode(String.self, forKey: .title)) ?? ""
        content = (try? c.decode(String.self, forKey: .content)) ?? ""
        author = (try? c.decode(String.self, forKey: .author)) ?? ""
        views = (try? c.decode(Int.self, forKey: .views)) ?? 0
        likes = (try? c.decode(Int.self, forKey: .likes)) ?? 0
        comments = (try? c.decode(Int.self, forKey: .comments)) ?? 0
        time = (try? c.decode(String.self, forKey: .time)) ?? ""
        cover = (try? c.decode(String.self, forKey: .cover)) ?? ""
    }

    var dateText: String { time.count >= 10 ? String(time.prefix(10)) : time }
    var clockText: String { time.count >= 16 ? String(time.dropFirst(11).prefix(5)) : "" }
}

/// 一条评论（一级评论带 replies）
struct BlogComment: Identifiable, Decodable, Equatable {
    let id: String
    let parentID: String
    let parentName: String
    let name: String
    let content: String
    let likes: Int
    let time: String
    let files: [String]
    var replies: [BlogComment]

    enum CodingKeys: String, CodingKey {
        case id, name, content, likes, time, files, replies
        case parentID = "parent_id"
        case parentName = "parent_name"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(String.self, forKey: .id)) ?? ""
        parentID = (try? c.decode(String.self, forKey: .parentID)) ?? "0000000000"
        parentName = (try? c.decode(String.self, forKey: .parentName)) ?? ""
        name = (try? c.decode(String.self, forKey: .name)) ?? ""
        content = (try? c.decode(String.self, forKey: .content)) ?? ""
        likes = (try? c.decode(Int.self, forKey: .likes)) ?? 0
        time = (try? c.decode(String.self, forKey: .time)) ?? ""
        files = (try? c.decode([String].self, forKey: .files)) ?? []
        replies = (try? c.decode([BlogComment].self, forKey: .replies)) ?? []
    }

    var isRoot: Bool { parentID == "0000000000" || parentID.isEmpty }
    var dateText: String { time.count >= 10 ? String(time.prefix(10)) : time }
    var clockText: String { time.count >= 16 ? String(time.dropFirst(11).prefix(5)) : "" }
}
