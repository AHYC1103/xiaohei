import Foundation
import Combine

struct APIUser: Identifiable, Equatable {
    /// 服务端返回的 10 位数字字符串，例如 "0000000001"
    let id: String
    let name: String
}

/// 登录状态，写进 UserDefaults，重启 App 仍是登录态。
@MainActor
final class Session: ObservableObject {
    @Published private(set) var user: APIUser?

    private let nameKey = "session.userName"
    private let idKey = "session.userID"

    init() {
        let defaults = UserDefaults.standard
        if let name = defaults.string(forKey: nameKey), !name.isEmpty {
            user = APIUser(id: defaults.string(forKey: idKey) ?? "", name: name)
        }
    }

    func signIn(user: APIUser) {
        self.user = user
        UserDefaults.standard.set(user.name, forKey: nameKey)
        UserDefaults.standard.set(user.id, forKey: idKey)
    }

    func signOut() {
        user = nil
        UserDefaults.standard.removeObject(forKey: nameKey)
        UserDefaults.standard.removeObject(forKey: idKey)
    }
}
