// CatEggView.swift
// 头像点 12 下的彩蛋：从 /meow 拉一句，弹一张卡片
// @version 2026-40

import SwiftUI

struct MeowEgg: Decodable {
    let line: String
    let art: String
    let time: String
    let hint: String

    enum CodingKeys: String, CodingKey {
        case line = "喵"
        case art = "ascii"
        case time = "时间"
        case hint = "提示"
    }
}

struct CatEggView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var egg: MeowEgg?

    var body: some View {
        VStack(spacing: 18) {
            Text("喵")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.secondaryText)
                .padding(.top, 22)

            Text(egg?.art ?? "    /\\_/\\\n   ( o.o )\n    > ^ <")
                .font(.system(size: 15, design: .monospaced))
                .foregroundStyle(Theme.blueDark)
                .multilineTextAlignment(.center)

            Text(egg?.line ?? "正在叫服务器…")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.text)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 24)

            if let time = egg?.time {
                Text(time)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Theme.secondaryText.opacity(0.8))
            }

            Button {
                dismiss()
            } label: {
                Text("收下")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.blueDark)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(Theme.fill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 20)
        }
        .frame(maxWidth: .infinity)
        .background(Theme.background)
        .task {
            egg = try? await APIClient.meow()
        }
    }
}
