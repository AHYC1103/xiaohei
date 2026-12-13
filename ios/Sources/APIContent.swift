import Foundation

/// 博客 / 评论 / 资料 三块的接口封装。
/// 全部 POST + JSON，服务端永远回 200，成败看 success。
extension APIClient {

    // MARK: - 文章

    /// 列表。name 为空拿全部，传 name 只看某个人的。
    static func blogList(name: String = "", page: Int? = nil, size: Int? = nil) async throws -> (total: Int, list: [BlogPost]) {
        var body: [String: Any] = [:]
        if !name.isEmpty { body["name"] = name }
        if let page, let size {
            body["page"] = page
            body["size"] = size
        }
        let data = try await post("/Blog/GetBlogInfo", body)
        struct Resp: Decodable {
            let total: Int?
            let blogs: [BlogPost]?
        }
        guard let r = try? JSONDecoder().decode(Resp.self, from: data) else { throw APIError.badResponse }
        return (r.total ?? (r.blogs?.count ?? 0), r.blogs ?? [])
    }

    static func blogDetail(id: String) async throws -> BlogArticle {
        let data = try await post("/Blog/GetBlog", ["id": id])
        struct Resp: Decodable { let blog: BlogArticle }
        guard let r = try? JSONDecoder().decode(Resp.self, from: data) else { throw APIError.badResponse }
        return r.blog
    }

    static func addBlog(name: String, title: String, content: String) async throws -> String {
        let data = try await post("/Blog/Add", ["name": name, "title": title, "content": content])
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        return json["id"] as? String ?? ""
    }

    static func likeBlog(id: String) async throws -> Int {
        let data = try await post("/Blog/Like", ["id": id])
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        return json["likes"] as? Int ?? 0
    }

    static func deleteBlog(name: String, id: String) async throws {
        _ = try await post("/Blog/Del", ["name": name, "id": id])
    }

    // MARK: - 评论

    static func commentList(blogID: String) async throws -> [BlogComment] {
        let data = try await post("/Comment/GetInfo", ["blog_id": blogID])
        struct Resp: Decodable { let comments: [BlogComment]? }
        guard let r = try? JSONDecoder().decode(Resp.self, from: data) else { throw APIError.badResponse }
        return r.comments ?? []
    }

    static func addComment(blogID: String, name: String, content: String, parentID: String = "") async throws -> String {
        var body: [String: Any] = ["blog_id": blogID, "name": name, "content": content]
        if !parentID.isEmpty, parentID != "0000000000" { body["parent_id"] = parentID }
        let data = try await post("/Comment/Add", body)
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        return json["id"] as? String ?? ""
    }

    static func likeComment(id: String) async throws -> Int {
        let data = try await post("/Comment/Like", ["id": id])
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        return json["likes"] as? Int ?? 0
    }

    static func deleteComment(name: String, id: String) async throws {
        _ = try await post("/Comment/Del", ["name": name, "id": id])
    }

    // MARK: - 资料

    static func updateProfile(
        name: String,
        email: String? = nil,
        phone: String? = nil,
        gender: String? = nil,
        intro: String? = nil
    ) async throws {
        var body: [String: Any] = ["name": name]
        if let email { body["email"] = email }
        if let phone { body["phone"] = phone }
        if let gender { body["gender"] = gender }
        if let intro { body["intro"] = intro }
        _ = try await post("/User/SetInfo", body)
    }

    static func changePassword(name: String, old: String, new: String) async throws {
        _ = try await post("/User/ChangePassword", [
            "name": name,
            "old": hash(old),
            "new": hash(new)
        ])
    }

    /// 上传头像，kind=avatar，返回服务端相对路径
    static func uploadAvatar(userID: String, data: Data, filename: String = "avatar.jpg") async throws -> String {
        let result = try await upload(
            "/User/AddFile",
            fields: ["kind": "avatar", "id": userID],
            field: "file",
            filename: filename,
            data: data
        )
        return result["path"] as? String ?? ""
    }

    // MARK: - 文件直链

    /// 用户头像/简介
    static func userFileURL(_ path: String) -> URL? { fileURL("/User/GetFile", path) }
    /// 文章封面、文章配图
    static func blogFileURL(_ path: String) -> URL? { fileURL("/Blog/GetFile", path) }
    /// 评论附件
    static func commentFileURL(_ path: String) -> URL? { fileURL("/Comment/GetFile", path) }

    private static func fileURL(_ endpoint: String, _ path: String) -> URL? {
        guard !path.isEmpty else { return nil }
        if path.hasPrefix("http") { return URL(string: path) }
        var base = baseURL
        while base.hasSuffix("/") { base.removeLast() }
        var comps = URLComponents(string: base + endpoint)
        comps?.queryItems = [URLQueryItem(name: "path", value: path)]
        return comps?.url
    }

    // MARK: - multipart

    static func upload(
        _ path: String,
        fields: [String: String],
        field: String,
        filename: String,
        data fileData: Data
    ) async throws -> [String: Any] {
        var base = baseURL
        while base.hasSuffix("/") { base.removeLast() }
        guard let url = URL(string: base + path) else { throw APIError.invalidURL }

        let boundary = "Boundary-\(UUID().uuidString)"
        var body = Data()
        for (k, v) in fields {
            body.append("--\(boundary)\r\n".data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"\(k)\"\r\n\r\n".data(using: .utf8)!)
            body.append("\(v)\r\n".data(using: .utf8)!)
        }
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"\(field)\"; filename=\"\(filename)\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: application/octet-stream\r\n\r\n".data(using: .utf8)!)
        body.append(fileData)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 60
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.httpBody = body

        let data: Data
        do {
            (data, _) = try await URLSession.shared.data(for: request)
        } catch {
            throw APIError.network(error.localizedDescription)
        }
        guard let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            throw APIError.badResponse
        }
        guard (json["success"] as? Bool) == true else {
            throw APIError.server(json["error"] as? String ?? "上传失败")
        }
        return json
    }
}
