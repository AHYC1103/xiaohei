import SwiftUI

/// 输入框统一样式（旧页面在用，保留）
extension View {
    func inputFieldStyle() -> some View {
        self
            .padding(.horizontal, 14)
            .frame(height: 50)
            .background(Theme.inputBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Theme.separator, lineWidth: 1)
            )
    }
}

struct FieldLabel: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(Theme.secondaryText)
    }
}

/// 一行输入：左图标 + 内容 + 可选右侧按钮，聚焦时边框转暖肉杏
struct FieldShell<Content: View, Trailing: View>: View {
    let icon: String
    let focused: Bool
    let content: Content
    let trailing: Trailing

    init(
        icon: String,
        focused: Bool,
        @ViewBuilder content: () -> Content,
        @ViewBuilder trailing: () -> Trailing = { EmptyView() }
    ) {
        self.icon = icon
        self.focused = focused
        self.content = content()
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(focused ? Theme.blueDark : Theme.secondaryText.opacity(0.85))
                .frame(width: 18)

            content

            trailing
        }
        .padding(.horizontal, 14)
        .frame(height: 50)
        .background(Theme.inputBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(focused ? Theme.blue : Theme.separator, lineWidth: focused ? 1.5 : 1)
        )
        .animation(.easeOut(duration: 0.15), value: focused)
    }
}

/// 错误提示条
struct ErrorBanner: View {
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.system(size: 13))
            Text(text)
                .font(.system(size: 13))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .foregroundStyle(Theme.danger)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Theme.danger.opacity(0.09), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .transition(.opacity.combined(with: .move(edge: .top)))
    }
}

/// 主按钮：登录 / 注册
struct PrimaryButton: View {
    let title: String
    let isLoading: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Theme.blue)
                    .shadow(color: Theme.blue.opacity(0.38), radius: 14, y: 7)

                if isLoading {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(Theme.onAccent)
                        .scaleEffect(1.1)
                } else {
                    Text(title)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Theme.onAccent)
                }
            }
            .frame(height: 52)
        }
        .buttonStyle(PressedScaleStyle())
        .allowsHitTesting(!isLoading)
        .opacity(isLoading ? 0.88 : 1)
        .accessibilityLabel(isLoading ? "\(title)中" : title)
    }
}

/// 次要按钮：文字链
struct TextLinkButton: View {
    let prefix: String
    let title: String
    let action: () -> Void

    var body: some View {
        HStack(spacing: 3) {
            Text(prefix)
                .font(.system(size: 13))
                .foregroundStyle(Theme.secondaryText)
            Button(action: action) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.blueDark)
            }
        }
    }
}

/// 按下时轻微缩小
struct PressedScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
