import SwiftUI

/// 全局视觉规范，对齐名片全能王（CamCard）的蓝色主色与浅灰页面底色。
enum BrandTheme {
    /// 品牌主色（同时写入 AccentColor）。
    static let blue = Color(red: 47 / 255, green: 107 / 255, blue: 255 / 255)

    /// 页面底色。
    static let background = Color(red: 245 / 255, green: 246 / 255, blue: 248 / 255)

    /// 卡片 / 分组容器底色。
    static let surface = Color.white

    /// 待补录等提示色。
    static let pending = Color(red: 240 / 255, green: 140 / 255, blue: 40 / 255)

    /// 头像与占位图渐变。
    static let avatarGradient = LinearGradient(
        colors: [
            Color(red: 77 / 255, green: 137 / 255, blue: 255 / 255),
            Color(red: 35 / 255, green: 90 / 255, blue: 235 / 255)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// 名片标准比例（90mm × 54mm）。
    static let cardAspectRatio: CGFloat = 90.0 / 54.0

    /// 圆角。
    static let cornerRadius: CGFloat = 14
}


extension View {
    /// 统一的白底圆角分组卡片。
    func brandCard(padding: CGFloat = 16) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(BrandTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: BrandTheme.cornerRadius, style: .continuous))
    }
}
