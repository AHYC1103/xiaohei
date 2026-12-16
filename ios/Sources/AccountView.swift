import SwiftUI
import PhotosUI

/// 我的：头像、资料、我的文章、安全、外观、退出。
struct AccountView: View {
    let user: APIUser

    @EnvironmentObject private var session: Session
    @AppStorage("appearance") private var appearanceRaw = AppearanceMode.system.rawValue
    @AppStorage("apiBaseURL") private var apiBaseURL = APIClient.defaultBaseURL

    @State private var profile: APIUser
    @State private var pickerItem: PhotosPickerItem?
    @State private var uploadingAvatar = false
    @State private var showPicker = false
    @State private var showEgg = false
    @State private var eggTaps = 0
    @State private var eggReset: Task<Void, Never>?
    @State private var showEdit = false
    @State private var showPassword = false
    @State private var showSettings = false
    @State private var myPosts: [BlogPost] = []
    @State private var errorText: String?
    @State private var toast: String?

    init(user: APIUser) {
        self.user = user
        _profile = State(initialValue: user)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        profileCard
                        myPostsSection
                        settingsCard
                        logoutButton
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 30)
                }
                .refreshable { await refresh() }
            }
            .navigationTitle("我的")
            .navigationBarTitleDisplayMode(.inline)
            .task { await refresh() }
            .onChange(of: pickerItem) { item in
                guard let item else { return }
                Task { await uploadAvatar(item) }
            }
            .photosPicker(isPresented: $showPicker, selection: $pickerItem, matching: .images)
            .sheet(isPresented: $showEgg) {
                CatEggView()
                    .presentationDetents([.medium])
            }
            .sheet(isPresented: $showEdit) {
                EditProfileSheet(profile: profile) { email, phone, gender, intro in
                    await saveProfile(email: email, phone: phone, gender: gender, intro: intro)
                }
            }
            .sheet(isPresented: $showPassword) {
                ChangePasswordSheet(name: profile.name)
            }
            .sheet(isPresented: $showSettings) {
                SettingsSheet()
            }
            .overlay(alignment: .bottom) {
                if let toast {
                    Text(toast)
                        .font(.system(size: 12.5))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(Color.black.opacity(0.78), in: Capsule())
                        .padding(.bottom, 24)
                        .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.2), value: toast)
        }
    }

    // MARK: - 资料卡

    private var profileCard: some View {
        VStack(spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                avatarView
                    .overlay(alignment: .bottomTrailing) {
                        if uploadingAvatar {
                            ProgressView()
                                .tint(Theme.blueDark)
                                .padding(6)
                                .background(Theme.surface, in: Circle())
                                .offset(x: 2, y: 2)
                        }
                    }
                    .contentShape(Circle())
                    .onTapGesture { handleAvatarTap() }

                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 6) {
                        Text(profile.name)
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(Theme.text)
                            .lineLimit(1)

                        Button {
                            showEdit = true
                        } label: {
                            Image(systemName: "pencil")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Theme.secondaryText)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("编辑资料")

                        Spacer(minLength: 0)
                    }

                    HStack(spacing: 8) {
                        Text("UID \(profile.id)")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(Theme.pink)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .overlay(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .strokeBorder(Theme.pink.opacity(0.8), lineWidth: 1)
                            )
                    }

                    Text(profile.intro.isEmpty ? "还没有简介" : profile.intro)
                        .font(.system(size: 12.5))
                        .foregroundStyle(profile.intro.isEmpty ? Theme.secondaryText.opacity(0.7) : Theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 4)
            }

            Rectangle()
                .fill(Theme.separator)
                .frame(height: 0.6)

            statsRow
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .padding(.horizontal, 18)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Theme.separator, lineWidth: 0.6)
        )
        .padding(.top, 6)
    }

    private var avatarView: some View {
        Group {
            if let url = APIClient.userFileURL(profile.avatar) {
                AsyncImage(url: url) { phase in
                    if case .success(let img) = phase {
                        img.resizable().scaledToFill()
                    } else {
                        avatarFallback
                    }
                }
            } else {
                avatarFallback
            }
        }
        .frame(width: 78, height: 78)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(Theme.pink.opacity(0.55), lineWidth: 1.5))
    }

    private var avatarFallback: some View {
        ZStack {
            Theme.fill
            Text(String(profile.name.prefix(1)))
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(Theme.blueDark)
        }
    }

    private var statsRow: some View {
        HStack(spacing: 0) {
            stat("\(myPosts.count)", "文章")
            divider
            stat("\(myPosts.reduce(0) { $0 + $1.views })", "阅读")
            divider
            stat("\(myPosts.reduce(0) { $0 + $1.likes })", "获赞")
        }
        .padding(.top, 2)
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundStyle(Theme.text)
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(Theme.secondaryText)
        }
        .frame(maxWidth: .infinity)
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.separator)
            .frame(width: 1, height: 22)
    }

    // MARK: - 我的文章

    private var myPostsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("我的文章")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.text)
                Spacer()
                Text("\(myPosts.count) 篇")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.secondaryText)
            }
            .padding(.horizontal, 4)

            if myPosts.isEmpty {
                Text("还没写过东西")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 6)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(myPosts.enumerated()), id: \.element.id) { index, post in
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(post.title)
                                    .font(.system(size: 13.5, weight: .medium))
                                    .foregroundStyle(Theme.text)
                                    .lineLimit(1)
                                Text("\(post.dateText) · \(post.views) 阅读 · \(post.likes) 赞")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(Theme.secondaryText)
                            }
                            Spacer(minLength: 0)
                            Button {
                                Task { await delete(post) }
                            } label: {
                                Image(systemName: "trash")
                                    .font(.system(size: 12))
                                    .foregroundStyle(Theme.danger.opacity(0.8))
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)

                        if index != myPosts.count - 1 {
                            Rectangle()
                                .fill(Theme.separator)
                                .frame(height: 0.6)
                                .padding(.leading, 14)
                        }
                    }
                }
                .background(Theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Theme.separator, lineWidth: 0.6)
                )
            }
        }
    }

    // MARK: - 设置入口

    private var settingsCard: some View {
        VStack(spacing: 0) {
            row(icon: "person.text.rectangle", title: "编辑资料") { showEdit = true }
            line
            row(icon: "lock.rotation", title: "修改密码") { showPassword = true }
            line
            row(icon: "circle.lefthalf.filled", title: "外观", detail: AppearanceMode(rawValue: appearanceRaw)?.title ?? "跟随系统") {
                showSettings = true
            }
        }
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Theme.separator, lineWidth: 0.6)
        )
    }

    private var line: some View {
        Rectangle().fill(Theme.separator).frame(height: 0.6).padding(.leading, 46)
    }

    private func row(icon: String, title: String, detail: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.blueDark)
                    .frame(width: 22)
                Text(title)
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.text)
                Spacer()
                if let detail {
                    Text(detail)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.secondaryText)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.secondaryText.opacity(0.6))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var logoutButton: some View {
        Button {
            session.signOut()
        } label: {
            Text("退出登录")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.danger)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Theme.separator, lineWidth: 0.6)
                )
        }
        .buttonStyle(.plain)
        .padding(.top, 4)
    }

    // MARK: - 动作

    private func refresh() async {
        if let latest = try? await APIClient.profile(name: profile.name) {
            await MainActor.run {
                profile = latest
                session.signIn(user: latest)
            }
        }
        if let result = try? await APIClient.blogList(name: profile.name) {
            await MainActor.run { myPosts = result.list }
        }
    }

    private func saveProfile(email: String, phone: String, gender: String, intro: String) async {
        do {
            try await APIClient.updateProfile(name: profile.name, email: email, phone: phone, gender: gender, intro: intro)
            await refresh()
            await MainActor.run { flash("已保存") }
        } catch {
            await MainActor.run { flash((error as? APIError)?.message ?? "保存失败") }
        }
    }

    /// 头像点 12 下出彩蛋；点一下等 0.5 秒没后续就照常开相册
    private func handleAvatarTap() {
        eggTaps += 1
        eggReset?.cancel()

        if eggTaps >= 12 {
            eggTaps = 0
            showEgg = true
            return
        }

        eggReset = Task {
            try? await Task.sleep(nanoseconds: 500_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                if eggTaps == 1 { showPicker = true }
                eggTaps = 0
            }
        }
    }

    private func uploadAvatar(_ item: PhotosPickerItem) async {
        guard let data = try? await item.loadTransferable(type: Data.self) else { return }
        await MainActor.run { uploadingAvatar = true }
        do {
            _ = try await APIClient.uploadAvatar(userID: profile.id, data: data)
            await refresh()
            await MainActor.run { uploadingAvatar = false; flash("头像已换") }
        } catch {
            await MainActor.run {
                uploadingAvatar = false
                flash((error as? APIError)?.message ?? "上传失败")
            }
        }
    }

    private func delete(_ post: BlogPost) async {
        do {
            try await APIClient.deleteBlog(name: profile.name, id: post.id)
            myPosts.removeAll { $0.id == post.id }
            flash("已删除")
        } catch {
            flash((error as? APIError)?.message ?? "删除失败")
        }
    }

    private func flash(_ text: String) {
        toast = text
        Task {
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            await MainActor.run { if toast == text { toast = nil } }
        }
    }
}

// MARK: - 编辑资料

private struct EditProfileSheet: View {
    let profile: APIUser
    let onSave: (String, String, String, String) async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var email = ""
    @State private var phone = ""
    @State private var gender = "unknown"
    @State private var intro = ""
    @State private var saving = false

    private let genders = [("unknown", "保密"), ("male", "男"), ("female", "女")]

    var body: some View {
        NavigationStack {
            Form {
                Section("邮箱") {
                    TextField("name@example.com", text: $email)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                Section("手机") {
                    TextField("11 位", text: $phone)
                        .keyboardType(.phonePad)
                }
                Section("性别") {
                    Picker("性别", selection: $gender) {
                        ForEach(genders, id: \.0) { pair in
                            Text(pair.1).tag(pair.0)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                Section("简介") {
                    TextField("一句话介绍自己", text: $intro, axis: .vertical)
                        .lineLimit(2...5)
                }
            }
            .navigationTitle("编辑资料")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .compatTrailing) {
                    Button {
                        saving = true
                        Task {
                            await onSave(email, phone, gender, intro)
                            await MainActor.run { saving = false; dismiss() }
                        }
                    } label: {
                        if saving { ProgressView() } else { Text("保存").fontWeight(.semibold) }
                    }
                    .disabled(saving)
                }
            }
            .onAppear {
                email = profile.email
                phone = profile.phone
                gender = genders.contains(where: { $0.0 == profile.gender }) ? profile.gender : "unknown"
                intro = profile.intro
            }
        }
    }
}

// MARK: - 改密码

private struct ChangePasswordSheet: View {
    let name: String

    @Environment(\.dismiss) private var dismiss
    @State private var old = ""
    @State private var new = ""
    @State private var confirm = ""
    @State private var errorText: String?
    @State private var saving = false

    var body: some View {
        NavigationStack {
            Form {
                Section("原密码") {
                    SecureField("当前密码", text: $old)
                }
                Section("新密码") {
                    SecureField("新密码", text: $new)
                    SecureField("再输一次", text: $confirm)
                }
                if let errorText {
                    Text(errorText)
                        .font(.footnote)
                        .foregroundStyle(Theme.danger)
                }
            }
            .navigationTitle("修改密码")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .compatTrailing) {
                    Button {
                        submit()
                    } label: {
                        if saving { ProgressView() } else { Text("保存").fontWeight(.semibold) }
                    }
                    .disabled(saving || old.isEmpty || new.isEmpty)
                }
            }
        }
    }

    private func submit() {
        errorText = nil
        guard new == confirm else {
            errorText = "两次输入的新密码不一样"
            return
        }
        guard new.count <= 340 else {
            errorText = "新密码最多 340 字"
            return
        }
        saving = true
        Task {
            do {
                try await APIClient.changePassword(name: name, old: old, new: new)
                await MainActor.run { saving = false; dismiss() }
            } catch {
                await MainActor.run {
                    saving = false
                    errorText = (error as? APIError)?.message ?? "改不了，原密码对不对"
                }
            }
        }
    }
}
