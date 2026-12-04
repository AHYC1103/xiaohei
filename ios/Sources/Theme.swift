import SwiftUI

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
    static let blue = hex("#2D5BE6")
    static let blueDark = hex("#1742C5")
    static let red = hex("#F84E4E")
    static let green = hex("#1B9A6C")
    static let orange = hex("#FF9314")
    static let gray = hex("#818181")

    static let text = dynamic("#222222", dark: "#FFFFFF")
    static let secondaryText = hex("#818181")
    static let background = dynamic("#F2F2F7", dark: "#1C1C1E")
    static let surface = dynamic("#FFFFFF", dark: "#222222")
    static let fill = dynamic("#F4F4F4", dark: "#333333")
    static let separator = dynamic("#E6E6F0", dark: "#3A3A3C")

    static let danger = red
    static let success = green

    /// 输入框 / 卡片统一样式里的填充色
    static var inputBackground: Color { surface }
    static var cardBackground: Color { surface }
}
