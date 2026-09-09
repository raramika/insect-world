import SwiftUI

enum AppTheme {
    /// 暖纸、墨绿、琥珀铜三层色相：让资料页与 3D 展台属于同一座自然博物馆。
    static let bronze = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.90, green: 0.70, blue: 0.36, alpha: 1)
            : UIColor(red: 0.52, green: 0.31, blue: 0.10, alpha: 1)
    })
    static let paper = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.047, green: 0.071, blue: 0.055, alpha: 1)
            : UIColor(red: 0.965, green: 0.945, blue: 0.900, alpha: 1)
    })
    static let ink = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.95, green: 0.93, blue: 0.86, alpha: 1)
            : UIColor(red: 0.12, green: 0.14, blue: 0.11, alpha: 1)
    })
    static let fern = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.53, green: 0.69, blue: 0.54, alpha: 1)
            : UIColor(red: 0.18, green: 0.35, blue: 0.24, alpha: 1)
    })
    static let hairline = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.95, green: 0.93, blue: 0.86, alpha: 0.16)
            : UIColor(red: 0.16, green: 0.18, blue: 0.13, alpha: 0.13)
    })
    static let museum = Color(red: 0.047, green: 0.071, blue: 0.055)

    /// 圆润展示字体用于物种名；仍跟随 Dynamic Type，而不使用固定字号。
    static func display(_ style: Font.TextStyle, weight: Font.Weight = .semibold) -> Font {
        .system(style, design: .rounded).weight(weight)
    }

    /// 拉丁学名采用衬线，与中文导览正文建立清楚、安静的资料层级。
    static func scientific(_ style: Font.TextStyle = .caption) -> Font {
        .system(style, design: .serif).italic()
    }
}

struct PressableButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.82 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .contentShape(Rectangle())
    }
}
