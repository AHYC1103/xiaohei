import Foundation
import CryptoKit

enum APIError: Error {
    case invalidURL
    case network(String)
    case server(String)
    case badResponse

    /// 显示给用户的中文提示
    var message: String {
        switch self {
        case .invalidURL:
            return "接口地址格式不正确"
        case .network(let detail):
            return "连接失败：\(detail)"
        case .server(let text):
            return text
        case .badResponse:
            return "服务端返回异常"
        }
    }
}

struct APIUser: Identifiable, Equatable {
    /// 服务端返回的 10 位数字字符串，例如 "0000000001"
    let id: String
    var name: String
    var avatar: String = ""
    var email: String = ""
    var phone: String = ""
    var gender: String = "unknown"
    var intro: String = ""
    var time: String = ""
}

extension APIUser: Decodable {
    private enum CodingKeys: String, CodingKey {
        case id, name, avatar, email, phone, gender, intro, time
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(String.self, forKey: .id)) ?? ""
        name = (try? c.decode(String.self, forKey: .name)) ?? ""
        avatar = (try? c.decode(String.self, forKey: .avatar)) ?? ""
        email = (try? c.decode(String.self, forKey: .email)) ?? ""
        phone = (try? c.decode(String.self, forKey: .phone)) ?? ""
        gender = (try? c.decode(String.self, forKey: .gender)) ?? "unknown"
        intro = (try? c.decode(String.self, forKey: .intro)) ?? ""
        time = (try? c.decode(String.self, forKey: .time)) ?? ""
    }
}

enum APIClient {
    static let defaultBaseURL = "https://xiaohei1103.pythonanywhere.com"

    /// 设置页自动保存的地址；留空就用默认值
    static var baseURL: String {
        let stored = UserDefaults.standard.string(forKey: "apiBaseURL") ?? ""
        let trimmed = stored.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? defaultBaseURL : trimmed
    }

    /// 密码哈希：SHA-256 十六进制小写。
    /// 服务端不做任何加工，直接存这个值、直接比对，所以客户端和客户端之间必须一致。
    static func hash(_ password: String) -> String {
        SHA256.hash(data: Data(password.utf8))
            .map { String(format: "%02x", $0) }
            .joined()
    }

    // MARK: - 账号

    static func login(name: String, password: String) async throws -> APIUser {
        let data = try await post("/User/Login", [
            "name": name,
            "passwd": hash(password)
        ])
        return try decodeUser(data)
    }

    static func register(
        name: String,
        password: String,
        email: String = "",
        phone: String = "",
        gender: String = "unknown"
    ) async throws -> APIUser {
        var body: [String: Any] = [
            "name": name,
            "passwd": hash(password),
            "gender": gender
        ]
        if !email.isEmpty { body["email"] = email }
        if !phone.isEmpty { body["phone"] = phone }

        let data = try await post("/User/Register", body)
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        let uid = json["id"] as? String ?? ""
        return APIUser(id: uid, name: name)
    }

    /// 拉最新资料（注册后用、账号页刷新用）
    static func profile(name: String) async throws -> APIUser {
        let data = try await post("/User/GetInfo", ["name": name])
        return try decodeUser(data)
    }

    // MARK: - 彩蛋

    /// 从服务器偷一句猫话（没写进任何文档）
    static func meow() async throws -> MeowEgg {
        var base = baseURL
        while base.hasSuffix("/") { base.removeLast() }
        guard let url = URL(string: base + "/meow") else { throw APIError.invalidURL }

        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        let data: Data
        do {
            (data, _) = try await URLSession.shared.data(for: request)
        } catch {
            throw APIError.network(error.localizedDescription)
        }
        return try JSONDecoder().decode(MeowEgg.self, from: data)
    }

    // MARK: - 底座

    static func post(_ path: String, _ body: [String: Any]) async throws -> Data {
        var base = baseURL
        while base.hasSuffix("/") { base.removeLast() }
        guard let url = URL(string: base + path) else { throw APIError.invalidURL }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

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
            throw APIError.server(humanize(json["error"] as? String ?? ""))
        }
        return data
    }

    static func decodeUser(_ data: Data) throws -> APIUser {
        struct Resp: Decodable { let user: APIUser }
        guard let resp = try? JSONDecoder().decode(Resp.self, from: data) else {
            throw APIError.badResponse
        }
        return resp.user
    }

    /// 服务端为了防探测，安全类错误只说「错误」；这里换成能看懂的话
    static func humanize(_ raw: String) -> String {
        switch raw {
        case "", "错误":
            return "名称或密码不正确"
        case "用户名已存在":
            return "这个名称已经有人用了"
        case "用户名和密码不能为空":
            return "名称和密码都要填"
        case "最多 340 个字":
            return "太长了，最多 340 字"
        case "新密码不能为空":
            return "新密码不能为空"
        default:
            return raw
        }
    }
}
