import SwiftUI
import PhotosUI

/// 已登录时的账号页：资料 / 头像 / 安全 / 外观 / 接口地址
struct AccountView: View {
    let user: APIUser

    @EnvironmentObject private var session: Session
    @StateObject private var store = ProfileStore()

    @AppStorage("appearance") private var appearanceRaw = AppearanceMode.system.rawValue
    @AppStorage("apiBaseURL") private var apiBaseURL = APIClient.defaultBaseURL

    @State private var nickname = ""
    @State private var bio = ""
    @State private var isPublic = true
    @State private var pickerItem: PhotosPickerItem?
    @State private var editing = false

    @AppStorage("notifyMessage") private var notifyMessage = true
    @AppStorage("notifyReminder") private var notifyReminder = true
    @AppStorage("profileVisibility") private var visibility = "all"

    @State private var showPassword = false
    @State private var showDelete = false
    @State private var deletePassword = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    header
                        .listRowBackground(Color.clear)
                }

                Section {
                    if editing {
                        TextField("昵称", text: $nickname)
                            .textInputAutocapitalization(.never)
                        TextField("个人简介（100 字以内）", text: $bio, axis: .vertical)
                            .lineLimit(2...4)
                        Toggle("主页公开", isOn: $isPublic)
                    } else {
                        LabeledContent("昵称", value: nickname.isEmpty ? user.name : nickname)
                        LabeledContent("简介", value: bio.isEmpty ? "还没写" : bio)
                        LabeledContent("主页", value: isPublic ? "公开" : "仅自己")
                        LabeledContent("ID") {
                            Text(user.id).font(.body.monospaced())
                        }
                    }
                } header: {
                    HStack {
                        Text("资料")
                        Spacer()
                        Button(editing ? "完成" : "编辑") {
                            if editing { saveProfile() }
                            editing.toggle()
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.blue)
                    }
                }

                Section {
                    PhotosPicker(selection: $pickerItem, matching: .images, photoLibrary: .shared()) {
                        Label("更换头像", systemImage: "photo")
                    }
                } footer: {
                    Text("选完自动压缩上传，不选就用默认小猫图标。")
                }

                Section {
                    Button {
                        showPassword = true
                    } label: {
                        Label("修改密码", systemImage: "lock.rotation")
                    }
                    Button(role: .destructive) {
                        showDelete = true
                    } label: {
                        Label("注销账号", systemImage: "trash")
                    }
                } header: {
                    Text("安全")
                } footer: {
                    Text("注销会删掉账号和资料，登录态失效，不可恢复。")
                }

                Section {
                    HStack(spacing: 8) {
                        Circle().fill(Theme.success).frame(width: 8, height: 8)
                        Text("在线")
                        Spacer()
                        Text("最后登录 刚刚").foregroundStyle(Theme.secondaryText)
                    }
                    LabeledContent("等级") {
                        Text("Lv.1 新喵").foregroundStyle(Theme.secondaryText)
                    }
                    LabeledContent("勋章") {
                        Text("还没有，攒一攒就有了").foregroundStyle(Theme.secondaryText)
                    }
                } header: {
                    Text("状态")
                }

                Section {
                    NavigationLink { PlaceholderView(title: "收藏", note: "收藏的文章会出现在这里") } label: {
                        Label("收藏", systemImage: "bookmark")
                    }
                    NavigationLink { PlaceholderView(title: "历史记录", note: "读过什么，这里都留着") } label: {
                        Label("历史记录", systemImage: "clock.arrow.circlepath")
                    }
                    NavigationLink { PlaceholderView(title: "我的发布", note: "你写过的文章") } label: {
                        Label("我的发布", systemImage: "square.and.pencil")
                    }
                } header: {
                    Text("内容")
                }

                Section {
                    NavigationLink { PlaceholderView(title: "关注", note: "关注的人") } label: {
                        Label("关注", systemImage: "person.badge.plus")
                    }
                    NavigationLink { PlaceholderView(title: "粉丝", note: "关注你的人") } label: {
                        Label("粉丝", systemImage: "person.2")
                    }
                    NavigationLink { PlaceholderView(title: "私信", note: "一对一会话") } label: {
                        Label("私信", systemImage: "bubble.left.and.bubble.right")
                    }
                    NavigationLink { PlaceholderView(title: "群聊", note: "多人群组") } label: {
                        Label("群聊", systemImage: "person.3")
                    }
                } header: {
                    Text("社交")
                } footer: {
                    Text("这几块现在是壳子，后端接口还没写。")
                }

                Section {
                    Toggle("消息通知", isOn: $notifyMessage)
                    Toggle("提醒通知", isOn: $notifyReminder)
                } header: {
                    Text("通知")
                }

                Section {
                    Picker("资料可见", selection: $visibility) {
                        Text("所有人").tag("all")
                        Text("仅关注者").tag("follower")
                        Text("仅自己").tag("self")
                    }
                } header: {
                    Text("隐私")
                }

                Section {
                    Picker("外观", selection: $appearanceRaw) {
                        ForEach(AppearanceMode.allCases) { mode in
                            Label(mode.title, systemImage: mode.icon).tag(mode.rawValue)
                        }
                    }
                    .pickerStyle(.navigationLink)
                } header: {
                    Text("外观")
                }

                Section {
                    TextField(APIClient.defaultBaseURL, text: $apiBaseURL)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.callout.monospaced())
                } header: {
                    Text("接口地址")
                }

                Section {
                    Button {
                        session.signOut()
                    } label: {
                        Text("退出登录")
                            .font(.body.bold())
                            .frame(maxWidth: .infinity)
                    }
                    .listRowBackground(Theme.danger)
                    .foregroundStyle(.white)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("账号")
            .navigationBarTitleDisplayMode(.inline)
            .task { await store.load(id: user.id) }
            .onChange(of: store.profile) { p in
                guard let p, !editing else { return }
                nickname = p.nickname
                bio = p.bio
                isPublic = p.isPublic == 1
            }
            .onChange(of: pickerItem) { item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        await store.uploadAvatar(id: user.id, image: image)
                    }
                    pickerItem = nil
                }
            }
            .sheet(isPresented: $showPassword) {
                ChangePasswordView(userID: user.id)
            }
            .alert("注销账号", isPresented: $showDelete) {
                SecureField("输入密码确认", text: $deletePassword)
                Button("取消", role: .cancel) { deletePassword = "" }
                Button("注销", role: .destructive) { deleteAccount() }
            } message: {
                Text("账号和资料会一起删除，不能恢复。")
            }
            .overlay(alignment: .bottom) {
                if let hint = store.savedHint {
                    Text(hint)
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(Theme.surface, in: Capsule())
                        .overlay(Capsule().stroke(Theme.separator, lineWidth: 0.5))
                        .padding(.bottom, 12)
                        .transition(.opacity)
                }
            }
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            Group {
                if let url = store.profile?.avatarURL {
                    AsyncImage(url: url) { phase in
                        if case .success(let img) = phase {
                            img.resizable().scaledToFill()
                        } else {
                            defaultAvatar
                        }
                    }
                } else {
                    defaultAvatar
                }
            }
            .frame(width: 64, height: 64)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(nickname.isEmpty ? user.name : nickname)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Theme.text)
                Text("ID \(user.id)")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(Theme.secondaryText)
                if let err = store.errorText {
                    Text(err).font(.caption2).foregroundStyle(Theme.danger)
                }
            }
            Spacer()
        }
        .padding(.vertical, 6)
    }

    private var defaultAvatar: some View {
        Image(systemName: "cat.fill")
            .font(.system(size: 30))
            .foregroundStyle(Theme.blue)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.fill)
    }

    private func saveProfile() {
        var p = store.profile ?? UserProfile(id: user.id, name: user.name, nickname: nickname,
                                             bio: bio, avatar: "", bg: "", isPublic: isPublic ? 1 : 0)
        p.nickname = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        p.bio = String(bio.prefix(100))
        p.isPublic = isPublic ? 1 : 0
        store.profile = p
        Task { await store.save(p) }
    }

    private func deleteAccount() {
        let pwd = deletePassword
        deletePassword = ""
        Task {
            do {
                try await store.deleteAccount(id: user.id, password: pwd)
                session.signOut()
            } catch {
                store.errorText = (error as? APIError)?.message ?? "注销失败"
            }
        }
    }
}

/// 修改密码
struct ChangePasswordView: View {
    let userID: String

    @Environment(\.dismiss) private var dismiss
    @State private var old = ""
    @State private var new = ""
    @State private var confirm = ""
    @State private var errorText: String?
    @State private var isLoading = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("当前密码", text: $old)
                    SecureField("新密码（至少 8 位）", text: $new)
                    SecureField("再输一次", text: $confirm)
                }
                if let errorText {
                    Section { Text(errorText).foregroundStyle(Theme.danger).font(.footnote) }
                }
                Section {
                    PrimaryButton(title: "保存", isLoading: isLoading, action: submit)
                        .listRowBackground(Color.clear)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("修改密码")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .compatTrailing) {
                    Button("取消") { dismiss() }
                }
            }
        }
    }

    private func submit() {
        guard !isLoading else { return }
        errorText = nil
        guard new.count >= 8 else { errorText = "新密码至少 8 位"; return }
        guard new == confirm else { errorText = "两次输入不一致"; return }
        isLoading = true
        Task {
            defer { isLoading = false }
            do {
                try await ProfileStore().changePassword(id: userID, old: old, new: new)
                dismiss()
            } catch {
                errorText = (error as? APIError)?.message ?? "修改失败"
            }
        }
    }
}


/// 还没做功能的占位页
struct PlaceholderView: View {
    let title: String
    let note: String

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(spacing: 10) {
                Image(systemName: "cat")
                    .font(.system(size: 34))
                    .foregroundStyle(Theme.blue)
                Text(note)
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
                Text("功能开发中")
                    .font(.caption2)
                    .foregroundStyle(Theme.secondaryText.opacity(0.7))
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
