import SwiftUI
import PhotosUI
import UIKit

/// 写文章：标题 + 正文，发布后回调刷新列表。
struct ComposeView: View {
    let user: APIUser
    var onPublished: () -> Void = {}

    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var content = ""
    @State private var errorText: String?
    @State private var sending = false
    @State private var picked: [PickedImage] = []
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var showPicker = false
    @FocusState private var focusBody: Bool

    private struct PickedImage: Identifiable {
        let id = UUID()
        let data: Data
        let image: UIImage
    }

    private var canPublish: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !sending
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 0) {
                topBar

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        imageTiles

                        TextField("起个标题，更容易被看到", text: $title, axis: .vertical)
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(Theme.text)
                            .lineLimit(1...3)
                            .padding(.top, 6)

                        ZStack(alignment: .topLeading) {
                            if content.isEmpty {
                                Text("分享我的想法…")
                                    .font(.system(size: 15))
                                    .foregroundStyle(Theme.secondaryText.opacity(0.7))
                                    .padding(.top, 8)
                                    .padding(.leading, 4)
                            }
                            TextEditor(text: $content)
                                .font(.system(size: 15))
                                .lineSpacing(5)
                                .frame(minHeight: 180)
                                .scrollContentBackground(.hidden)
                                .focused($focusBody)
                        }

                        if let errorText {
                            Text(errorText)
                                .font(.system(size: 12))
                                .foregroundStyle(Theme.danger)
                        }

                        HStack {
                            Text("\(content.count) 字")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(Theme.secondaryText)
                            Spacer()
                            Text("标题最多 340 字")
                                .font(.system(size: 11))
                                .foregroundStyle(Theme.secondaryText.opacity(0.7))
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 40)
                }
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .photosPicker(isPresented: $showPicker, selection: $pickerItems, maxSelectionCount: max(1, 9 - picked.count), matching: .images)
        .onChange(of: pickerItems) { items in
            guard !items.isEmpty else { return }
            Task { await loadPicked(items) }
        }
    }

    // MARK: - 顶栏（左 X，右胶囊发布）

    private var topBar: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(Theme.secondaryText)
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("关闭")

            Spacer()

            Button {
                publish()
            } label: {
                if sending {
                    ProgressView().tint(.white)
                        .frame(width: 54, height: 30)
                } else {
                    Text("发布")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(canPublish ? Color.white : Theme.secondaryText)
                        .frame(width: 54, height: 30)
                }
            }
            .background(
                Capsule().fill(canPublish ? Theme.pink : Theme.fill)
            )
            .disabled(!canPublish)
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.top, 6)
    }

    // MARK: - 图片格子

    private var imageTiles: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(picked.enumerated()), id: \.element.id) { index, item in
                    Image(uiImage: item.image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 84, height: 84)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(alignment: .topTrailing) {
                            Button {
                                picked.remove(at: index)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 16))
                                    .foregroundStyle(.white, Color.black.opacity(0.5))
                            }
                            .buttonStyle(.plain)
                            .padding(3)
                        }
                }

                if picked.count < 9 {
                    Button {
                        showPicker = true
                    } label: {
                        ZStack {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Theme.fill)
                            Image(systemName: "plus")
                                .font(.system(size: 22, weight: .light))
                                .foregroundStyle(Theme.secondaryText)
                        }
                        .frame(width: 84, height: 84)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("添加图片")
                }
            }
        }
    }

    private func loadPicked(_ items: [PhotosPickerItem]) async {
        var added: [PickedImage] = []
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self),
               let img = UIImage(data: data) {
                added.append(PickedImage(data: data, image: img))
            }
        }
        await MainActor.run {
            picked.append(contentsOf: added)
            pickerItems = []
        }
    }

    private func publish() {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let body = content.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !t.isEmpty, !body.isEmpty else {
            errorText = "标题和正文都要写"
            return
        }
        guard t.count <= 340 else {
            errorText = "标题最多 340 字"
            return
        }

        sending = true
        errorText = nil

        let images = picked
        Task {
            do {
                let blogID = try await APIClient.addBlog(name: user.name, title: t, content: body)
                for (i, img) in images.enumerated() {
                    _ = try await APIClient.upload(
                        "/Blog/AddFile",
                        fields: ["id": blogID],
                        field: "file",
                        filename: "img-\(i + 1).jpg",
                        data: img.data
                    )
                }
                await MainActor.run {
                    sending = false
                    onPublished()
                    dismiss()
                }
            } catch {
                await MainActor.run {
                    sending = false
                    errorText = (error as? APIError)?.message ?? "发布失败"
                }
            }
        }
    }
}
