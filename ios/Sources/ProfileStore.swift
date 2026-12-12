import SwiftUI
import UIKit

/// 账号资料：头像 / 昵称 / 简介 / 主页背景 / 公开与否
struct UserProfile: Codable, Equatable {
    var id: String
    var name: String
    var nickname: String
    var bio: String
    var avatar: String
    var bg: String
    var isPublic: Int

    enum CodingKeys: String, CodingKey {
        case id, name, nickname, bio, avatar, bg
        case isPublic = "public"
    }

    var avatarURL: URL? { Self.resolve(avatar) }
    var bgURL: URL? { Self.resolve(bg) }

    static func resolve(_ path: String) -> URL? {
        guard !path.isEmpty else { return nil }
        if path.hasPrefix("http") { return URL(string: path) }
        let rel = path.hasPrefix("/") ? String(path.dropFirst()) : path
        guard let base = URL(string: APIClient.baseURL + "/") else { return nil }
        return URL(string: rel, relativeTo: base)
    }
}

@MainActor
final class ProfileStore: ObservableObject {
    @Published var profile: UserProfile?
    @Published var isLoading = false
    @Published var errorText: String?
    @Published var savedHint: String?

    private func endpoint(_ action: String) -> URL? {
        URL(string: APIClient.baseURL + "/UserProfile/" + action)
    }

    private func post(_ action: String, _ body: [String: Any]) async throws -> [String: Any] {
        guard let url = endpoint(action) else { throw APIError.invalidURL }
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
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw APIError.badResponse
        }
        if let ok = obj["ok"] as? Bool, ok == false {
            throw APIError.server((obj["error"] as? String) ?? "服务端返回失败")
        }
        return obj
    }

    func load(id: String) async {
        isLoading = true
        defer { isLoading = false }
        do {
            let obj = try await post("Get", ["id": id])
            if let dict = obj["profile"],
               let data = try? JSONSerialization.data(withJSONObject: dict),
               let p = try? JSONDecoder().decode(UserProfile.self, from: data) {
                profile = p
                errorText = nil
            }
        } catch {
            errorText = (error as? APIError)?.message ?? "资料没拿到"
        }
    }

    func save(_ edited: UserProfile) async {
        isLoading = true
        defer { isLoading = false }
        do {
            let obj = try await post("Save", [
                "id": edited.id,
                "nickname": edited.nickname,
                "bio": edited.bio,
                "bg": edited.bg,
                "public": edited.isPublic
            ])
            if let dict = obj["profile"],
               let data = try? JSONSerialization.data(withJSONObject: dict),
               let p = try? JSONDecoder().decode(UserProfile.self, from: data) {
                profile = p
            }
            flash("已保存")
        } catch {
            errorText = (error as? APIError)?.message ?? "保存失败"
        }
    }

    /// 把选中的图片压到 512 以内再转 base64 上传
    func uploadAvatar(id: String, image: UIImage) async {
        guard let payload = Self.dataURL(image, maxSide: 512) else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let obj = try await post("SetAvatar", ["id": id, "image": payload])
            if let rel = obj["avatar"] as? String {
                profile?.avatar = rel
            }
            flash("头像已更新")
        } catch {
            errorText = (error as? APIError)?.message ?? "头像上传失败"
        }
    }

    func uploadBackground(id: String, image: UIImage) async {
        guard let payload = Self.dataURL(image, maxSide: 1024, quality: 0.7) else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let obj = try await post("SetAvatar", ["id": id, "image": payload])
            _ = obj
        } catch {
            errorText = (error as? APIError)?.message ?? "背景上传失败"
        }
    }

    func changePassword(id: String, old: String, new: String) async throws {
        _ = try await post("ChangePassword", [
            "id": id,
            "old": APIClient.hash(old),
            "new": APIClient.hash(new)
        ])
    }

    func deleteAccount(id: String, password: String) async throws {
        _ = try await post("Delete", ["id": id, "key": APIClient.hash(password)])
    }

    private func flash(_ text: String) {
        savedHint = text
        Task {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            if savedHint == text { savedHint = nil }
        }
    }

    private static func dataURL(_ image: UIImage, maxSide: CGFloat, quality: CGFloat = 0.85) -> String? {
        let size = image.size
        let scale = min(1, maxSide / max(size.width, size.height))
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: target)
        let small = renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: target)) }
        guard let data = small.jpegData(compressionQuality: quality) else { return nil }
        return "data:image/jpeg;base64," + data.base64EncodedString()
    }
}
