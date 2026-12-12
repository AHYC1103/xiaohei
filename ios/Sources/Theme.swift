import SwiftUI
import UIKit

/// 配色取自 Gem Wallet iOS 客户端（gemwalletcom/gem-ios, Packages/Style/Sources/Colors.swift）
enum Theme {
    static func hex(_ value: String) -> Color {
        var s = value.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        if s.count == 3 { s = s.map { "\($0)\($0)" }.joined() }
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        return Color(
            .sRGB,
            red: Double((v >> 16) & 0xFF) / 255,
            green: Double((v >> 8) & 0xFF) / 255,
            blue: Double(v & 0xFF) / 255,
            opacity: 1
        )
    }

    static func dynamic(_ light: String, dark: String) -> Color {
        Color(uiColor: UIColor { trait in
            let hexString = trait.userInterfaceStyle == .dark ? dark : light
            var s = hexString.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
            if s.count == 3 { s = s.map { "\($0)\($0)" }.joined() }
            var v: UInt64 = 0
            Scanner(string: s).scanHexInt64(&v)
            return UIColor(
                red: CGFloat((v >> 16) & 0xFF) / 255,
                green: CGFloat((v >> 8) & 0xFF) / 255,
                blue: CGFloat(v & 0xFF) / 255,
                alpha: 1
            )
        })
    }

    // Gem Wallet 原值
    static let pink = hex("#F4BAA9")
    /// 用在暖肉杏底上的文字色（白字对比度不够）
    static let onAccent = hex("#4A322B")
    static let blue = hex("#F4BAA9")   // 主强调色改为暖肉杏
    static let blueDark = hex("#E8A794")
    static let red = hex("#F84E4E")
    static let green = hex("#1B9A6C")
    static let orange = hex("#FF9314")
    static let gray = hex("#818181")

    static let text = dynamic("#333333", dark: "#FFFFFF")
    static let secondaryText = dynamic("#999999", dark: "#8E8E93")
    static let background = dynamic("#F9E2EB", dark: "#1C1C20")
    static let surface = dynamic("#FFF0F5", dark: "#242428")
    static let fill = dynamic("#FBE7EF", dark: "#2E2E33")
    static let separator = dynamic("#EFD5E0", dark: "#3A3A3C")

    static let danger = red
    static let success = green

    /// 输入框 / 卡片统一样式里的填充色
    static var inputBackground: Color { surface }
    static var cardBackground: Color { surface }
}

// MARK: - 外观模式

/// 跟随系统 / 浅色 / 深色
enum AppearanceMode: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }

    var icon: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }

    /// nil 表示不强制，交给系统
    var scheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

// MARK: - 工具栏位置兼容层
// topBarTrailing 是 iOS 17 才有的 ToolbarItemPlacement，iOS 16 用 navigationBarTrailing。
// 直接写 .topBarTrailing 会让装在 iOS 16 上的包在 dyld 阶段因符号缺失 SIGABRT 闪退。
extension ToolbarItemPlacement {
    static var compatTrailing: ToolbarItemPlacement {
        if #available(iOS 17.0, *) { return .topBarTrailing }
        return .navigationBarTrailing
    }
}
