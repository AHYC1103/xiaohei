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

enum APIClient {
    static let defaultBaseURL = "http://127.0.0.1:8000"

    /// 设置页自动保存的地址；留空就用默认值
    static var baseURL: String {
        let stored = UserDefaults.standard.string(forKey: "apiBaseURL") ?? ""
        let trimmed = stored.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? defaultBaseURL : trimmed
    }

    private static var endpoint: String {
        var base = baseURL
        while base.hasSuffix("/") { base.removeLast() }
        return base + "/UserLogin"
    }

    /// 密码哈希：SHA-256 十六进制小写。服务端原样存储、原样比对。
    static func hash(_ password: String) -> String {
        SHA256.hash(data: Data(password.utf8))
            .map { String(format: "%02x", $0) }
            .joined()
    }

    static func register(name: String, password: String) async throws -> String {
        try await send("register", name: name, hash: hash(password))
    }

    static func login(name: String, password: String) async throws -> String {
        try await send("login", name: name, hash: hash(password))
    }

    private static func send(_ action: String, name: String, hash: String) async throws -> String {
        guard let url = URL(string: endpoint) else { throw APIError.invalidURL }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: [action, name, hash])

        let data: Data
        do {
            (data, _) = try await URLSession.shared.data(for: request)
        } catch {
            throw APIError.network(error.localizedDescription)
        }

        guard let array = try? JSONDecoder().decode([String].self, from: data),
              let first = array.first else {
            throw APIError.badResponse
        }
        guard first == "success" else {
            throw APIError.server(chinese(array.count > 1 ? array[1] : ""))
        }
        return array.count > 1 ? array[1] : ""
    }

    /// 服务端返回英文原因，这里翻成给用户看的话
    private static func chinese(_ reason: String) -> String {
        switch reason {
        case "Name already taken":
            return "该昵称已被使用"
        case "Wrong name or password":
            return "名称或密码错误"
        case "Invalid name":
            return "名称仅限字母与数字，长度小于 64 位"
        case "No ID left":
            return "服务端 ID 已发完"
        case "Invalid request":
            return "请求格式有误"
        default:
            return reason.isEmpty ? "操作失败" : reason
        }
    }
}
