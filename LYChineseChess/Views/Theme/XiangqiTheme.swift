import SwiftUI
import UIKit

/// 全浅色暖宣纸竹木视觉主题（严格浅色，禁止任何深色/黑色主题）
public enum XiangqiTheme {
    // MARK: - 宣纸与卡片底色（严格暖宣纸 #FAF5EA）
    public static let paperBackground = Color(red: 0.980, green: 0.961, blue: 0.918)        // #FAF5EA
    public static let paperBackgroundWarm = Color(red: 0.965, green: 0.937, blue: 0.882)    // #F6EFE1
    public static let cardBackground = Color(red: 0.996, green: 0.988, blue: 0.969)         // #FEFBF7
    public static let cardSelectedFill = Color(red: 0.984, green: 0.945, blue: 0.867)       // #FBF1DD
    public static let cardBlushFill = Color(red: 0.992, green: 0.953, blue: 0.937)          // #FDF3EF
    public static let parchmentTint = Color(red: 0.969, green: 0.937, blue: 0.867)          // #F7EFDD

    // MARK: - 边框与木纹色调
    public static let cardBorder = Color(red: 0.886, green: 0.831, blue: 0.745)             // #E2D4BE
    public static let cardSelectedBorder = Color(red: 0.784, green: 0.608, blue: 0.384)     // #C89B62
    public static let bambooFrameLight = Color(red: 0.902, green: 0.784, blue: 0.588)       // #E6C896
    public static let bambooFrameDark = Color(red: 0.808, green: 0.651, blue: 0.431)        // #CEA66E
    public static let bambooBoardTop = Color(red: 0.922, green: 0.824, blue: 0.643)         // #EBD2A4
    public static let bambooBoardBottom = Color(red: 0.875, green: 0.753, blue: 0.549)      // #DFC08C
    public static let boardLineColor = Color(red: 0.435, green: 0.298, blue: 0.169)         // #6F4C2B
    public static let boardOuterGroove = Color(red: 0.545, green: 0.376, blue: 0.212)       // #8B6036

    // MARK: - 棋子与强调色
    public static let vermilion = Color(red: 0.710, green: 0.204, blue: 0.145)              // #B53425
    public static let vermilionDark = Color(red: 0.608, green: 0.153, blue: 0.106)          // #9B271B
    public static let redPieceText = Color(red: 0.698, green: 0.149, blue: 0.114)           // #B2261D
    public static let blackPieceText = Color(red: 0.125, green: 0.114, blue: 0.102)         // #201D1A
    public static let pieceWoodLight = Color(red: 0.976, green: 0.929, blue: 0.827)         // #F9EDD3
    public static let pieceWoodDark = Color(red: 0.894, green: 0.784, blue: 0.600)          // #E4C899
    public static let pieceRim = Color(red: 0.659, green: 0.502, blue: 0.314)               // #A88050

    // MARK: - 文本与语义色
    public static let inkPrimary = Color(red: 0.157, green: 0.133, blue: 0.110)             // #28221C
    public static let inkSecondary = Color(red: 0.443, green: 0.388, blue: 0.329)           // #716354
    public static let inkTertiary = Color(red: 0.569, green: 0.514, blue: 0.447)            // #918372
    public static let goldAccent = Color(red: 0.831, green: 0.604, blue: 0.243)             // #D49A3E
    public static let goldHighlight = Color(red: 0.918, green: 0.686, blue: 0.255)          // #EAAF41
    public static let jadeGreen = Color(red: 0.196, green: 0.541, blue: 0.369)              // #328A5E
    public static let jadeBadgeFill = Color(red: 0.875, green: 0.949, blue: 0.902)          // #DFF2E6
    public static let lossBadgeFill = Color(red: 0.969, green: 0.890, blue: 0.878)          // #F7E3E0
    public static let drawBadgeFill = Color(red: 0.933, green: 0.910, blue: 0.867)          // #EEE8DD

    // MARK: - 字体工具（优先简体楷体/宋体，优雅回退系统衬线体）
    public static func pieceFont(size: CGFloat) -> Font {
        if UIFont(name: "STKaiti", size: size) != nil {
            return .custom("STKaiti", size: size).weight(.bold)
        }
        if UIFont(name: "Kaiti SC", size: size) != nil {
            return .custom("Kaiti SC", size: size).weight(.bold)
        }
        return .system(size: size, weight: .bold, design: .serif)
    }

    public static func riverFont(size: CGFloat) -> Font {
        if UIFont(name: "STSong", size: size) != nil {
            return .custom("STSong", size: size).weight(.semibold)
        }
        return .system(size: size, weight: .semibold, design: .serif)
    }

    public static func displayTitleFont(size: CGFloat) -> Font {
        .system(size: size, weight: .bold, design: .serif)
    }

    public static let footerSignature = "Thanks for playing · By 冬天梁"
}

/// 暖宣纸背景视图（含轻量水墨竹影点缀，严格浅色）
public struct RicePaperBackground: View {
    public var showBambooAccents: Bool = false

    public init(showBambooAccents: Bool = false) {
        self.showBambooAccents = showBambooAccents
    }

    public var body: some View {
        ZStack {
            LinearGradient(
                colors: [XiangqiTheme.paperBackground, XiangqiTheme.paperBackgroundWarm],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // 极淡宣纸纹理质感
            Canvas { context, size in
                let step: CGFloat = 28
                var y: CGFloat = 0
                while y < size.height {
                    let rect = CGRect(x: 0, y: y, width: size.width, height: 1)
                    context.fill(Path(rect), with: .color(Color(red: 0.78, green: 0.70, blue: 0.56).opacity(0.035)))
                    y += step
                }
            }

            if showBambooAccents {
                GeometryReader { proxy in
                    // 右上角水墨竹影
                    InkBambooSilhouette()
                        .frame(width: 210, height: 260)
                        .opacity(0.14)
                        .position(x: proxy.size.width - 68, y: 112)

                    // 左下角水墨竹影
                    InkBambooSilhouette()
                        .scaleEffect(x: -0.82, y: 0.82)
                        .frame(width: 180, height: 220)
                        .opacity(0.12)
                        .position(x: 56, y: proxy.size.height - 96)
                }
                .allowsHitTesting(false)
            }
        }
        .ignoresSafeArea()
    }
}

/// 轻量水墨竹枝竹叶装饰（纯 SwiftUI 矢量绘制）
public struct InkBambooSilhouette: View {
    public var body: some View {
        Canvas { context, size in
            let inkColor = Color(red: 0.25, green: 0.24, blue: 0.21)

            func drawStalk(startX: CGFloat, endX: CGFloat, width: CGFloat, alpha: Double) {
                var path = Path()
                path.move(to: CGPoint(x: startX, y: size.height))
                path.addQuadCurve(
                    to: CGPoint(x: endX, y: 12),
                    control: CGPoint(x: (startX + endX) * 0.5 + 8, y: size.height * 0.5)
                )
                context.stroke(path, with: .color(inkColor.opacity(alpha)), lineWidth: width)

                // 竹节
                for frac in [0.28, 0.56, 0.80] {
                    let nx = startX + (endX - startX) * frac + 3
                    let ny = size.height * (1.0 - frac)
                    var node = Path()
                    node.move(to: CGPoint(x: nx - width * 1.1, y: ny))
                    node.addLine(to: CGPoint(x: nx + width * 1.1, y: ny - 1.5))
                    context.stroke(node, with: .color(inkColor.opacity(alpha * 1.3)), lineWidth: 2.0)
                }
            }

            func drawLeaf(origin: CGPoint, length: CGFloat, angleDeg: Double, thickness: CGFloat, alpha: Double) {
                let rad = angleDeg * .pi / 180.0
                let tip = CGPoint(x: origin.x + cos(rad) * length, y: origin.y + sin(rad) * length)
                let perpX = -sin(rad) * thickness
                let perpY = cos(rad) * thickness
                let mid = CGPoint(x: (origin.x + tip.x) * 0.5, y: (origin.y + tip.y) * 0.5)

                var leaf = Path()
                leaf.move(to: origin)
                leaf.addQuadCurve(to: tip, control: CGPoint(x: mid.x + perpX, y: mid.y + perpY))
                leaf.addQuadCurve(to: origin, control: CGPoint(x: mid.x - perpX * 0.65, y: mid.y - perpY * 0.65))
                leaf.closeSubpath()
                context.fill(leaf, with: .color(inkColor.opacity(alpha)))
            }

            drawStalk(startX: size.width * 0.78, endX: size.width * 0.64, width: 6.0, alpha: 0.55)
            drawStalk(startX: size.width * 0.52, endX: size.width * 0.42, width: 3.5, alpha: 0.35)

            // 主枝竹叶簇
            let c1 = CGPoint(x: size.width * 0.68, y: size.height * 0.34)
            drawLeaf(origin: c1, length: 68, angleDeg: 150, thickness: 9, alpha: 0.72)
            drawLeaf(origin: c1, length: 58, angleDeg: 122, thickness: 8, alpha: 0.58)
            drawLeaf(origin: c1, length: 62, angleDeg: 174, thickness: 8.5, alpha: 0.52)
            drawLeaf(origin: c1, length: 48, angleDeg: 95, thickness: 6.5, alpha: 0.45)

            let c2 = CGPoint(x: size.width * 0.46, y: size.height * 0.56)
            drawLeaf(origin: c2, length: 64, angleDeg: 142, thickness: 8.5, alpha: 0.60)
            drawLeaf(origin: c2, length: 54, angleDeg: 168, thickness: 7.5, alpha: 0.46)
            drawLeaf(origin: c2, length: 46, angleDeg: 112, thickness: 6.5, alpha: 0.40)

            let c3 = CGPoint(x: size.width * 0.72, y: size.height * 0.14)
            drawLeaf(origin: c3, length: 56, angleDeg: 162, thickness: 7.5, alpha: 0.48)
            drawLeaf(origin: c3, length: 44, angleDeg: 132, thickness: 6.0, alpha: 0.38)
        }
    }
}

/// 传统朱红竖版印章（标题旁点缀）
public struct XiangqiRedSeal: View {
    public var body: some View {
        VStack(spacing: -2) {
            Text("象")
            Text("棋")
        }
        .font(.system(size: 11, weight: .bold, design: .serif))
        .foregroundStyle(XiangqiTheme.vermilion)
        .padding(.horizontal, 4)
        .padding(.vertical, 3)
        .background(
            RoundedRectangle(cornerRadius: 4)
                .fill(XiangqiTheme.vermilion.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 4)
                .stroke(XiangqiTheme.vermilion.opacity(0.85), lineWidth: 1.2)
        )
    }
}

/// 迷你装饰棋子徽章（首页难度卡片与先手选择使用）
public struct MiniPieceToken: View {
    public let character: String
    public let isRed: Bool
    public var size: CGFloat = 24
    public var dimmed: Bool = false

    public var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [XiangqiTheme.pieceWoodLight, XiangqiTheme.pieceWoodDark],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    Circle()
                        .stroke(XiangqiTheme.pieceRim.opacity(0.8), lineWidth: 1)
                )
                .overlay(
                    Circle()
                        .inset(by: 2.5)
                        .stroke((isRed ? XiangqiTheme.redPieceText : XiangqiTheme.blackPieceText).opacity(0.32), lineWidth: 0.7)
                )

            Text(character)
                .font(XiangqiTheme.pieceFont(size: size * 0.52))
                .foregroundStyle(isRed ? XiangqiTheme.redPieceText : XiangqiTheme.blackPieceText)
        }
        .frame(width: size, height: size)
        .opacity(dimmed ? 0.38 : 1.0)
        .shadow(color: Color.black.opacity(0.08), radius: 1.5, x: 0, y: 1)
    }
}

/// 所有主页面底部的极简署名
public struct SignatureFooterView: View {
    public var body: some View {
        Text(XiangqiTheme.footerSignature)
            .font(.system(size: 12, weight: .regular))
            .foregroundStyle(XiangqiTheme.inkTertiary)
            .tracking(0.3)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
    }
}

/// 暖宣纸圆形返回按钮（与参考设计稿一致）
public struct CircleBackButton: View {
    let action: () -> Void

    public init(action: @escaping () -> Void) {
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(XiangqiTheme.cardBackground)
                    .overlay(
                        Circle().stroke(XiangqiTheme.cardBorder, lineWidth: 1)
                    )
                    .shadow(color: Color(red: 0.42, green: 0.30, blue: 0.14).opacity(0.08), radius: 4, x: 0, y: 2)
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(XiangqiTheme.inkSecondary)
            }
            .frame(width: 36, height: 36)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("返回")
    }
}

/// 联机状态胶囊徽章（绿点「已连接」/「在线」，支持点击重连）
public struct ConnectionStatusBadge: View {
    let state: OnlineConnectionState
    var connectedLabel: String = "已连接"
    var onTap: (() -> Void)? = nil

    private var dotColor: Color {
        switch state {
        case .connected:    return XiangqiTheme.jadeGreen
        case .connecting:   return XiangqiTheme.goldAccent
        case .disconnected: return XiangqiTheme.vermilion
        }
    }

    private var fillColor: Color {
        switch state {
        case .connected:    return XiangqiTheme.jadeBadgeFill
        case .connecting:   return XiangqiTheme.parchmentTint
        case .disconnected: return XiangqiTheme.lossBadgeFill
        }
    }

    private var textLabel: String {
        switch state {
        case .connected:    return connectedLabel
        case .connecting:   return "连接中"
        case .disconnected: return "未连接"
        }
    }

    public var body: some View {
        Button {
            onTap?()
        } label: {
            HStack(spacing: 5) {
                Circle()
                    .fill(dotColor)
                    .frame(width: 7, height: 7)
                Text(textLabel)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(dotColor)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                Capsule()
                    .fill(fillColor)
                    .overlay(Capsule().stroke(dotColor.opacity(0.3), lineWidth: 1))
            )
        }
        .buttonStyle(.plain)
        .disabled(onTap == nil)
    }
}

/// 中式回纹边角双框卡片装饰背景
public struct ChineseFramedCardBackground: View {
    public var fillColor: Color = XiangqiTheme.cardBackground
    public var borderColor: Color = XiangqiTheme.cardSelectedBorder
    public var cornerRadius: CGFloat = 16

    public init(
        fillColor: Color = XiangqiTheme.cardBackground,
        borderColor: Color = XiangqiTheme.cardSelectedBorder,
        cornerRadius: CGFloat = 16
    ) {
        self.fillColor = fillColor
        self.borderColor = borderColor
        self.cornerRadius = cornerRadius
    }

    public var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(fillColor)
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(borderColor, lineWidth: 1.6)
                )
                .shadow(color: Color(red: 0.42, green: 0.30, blue: 0.14).opacity(0.10), radius: 10, x: 0, y: 4)

            RoundedRectangle(cornerRadius: max(8, cornerRadius - 4), style: .continuous)
                .stroke(borderColor.opacity(0.32), lineWidth: 0.9)
                .padding(5)
        }
    }
}

/// 弹窗右上角圆形浅底关闭按钮「×」（用于复盘查看终局棋盘）
public struct ModalCloseButton: View {
    let action: () -> Void

    public init(action: @escaping () -> Void) {
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(XiangqiTheme.parchmentTint)
                    .overlay(
                        Circle().stroke(XiangqiTheme.cardBorder, lineWidth: 1)
                    )
                    .shadow(color: Color(red: 0.38, green: 0.26, blue: 0.12).opacity(0.08), radius: 3, x: 0, y: 1)
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(XiangqiTheme.inkSecondary)
            }
            .frame(width: 30, height: 30)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("关闭弹窗查看棋盘")
    }
}

/// 屏幕中央醒目「绝杀」暖宣纸/朱红印章动效横幅（停留 3 秒后弹出结算框）
public struct CheckmateSealBanner: View {
    public let subtitle: String

    public init(subtitle: String = "") {
        self.subtitle = subtitle
    }

    public var body: some View {
        VStack(spacing: 8) {
            ZStack {
                // 朱红印章主体
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.792, green: 0.235, blue: 0.165),
                                XiangqiTheme.vermilionDark
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(XiangqiTheme.pieceWoodLight, lineWidth: 2.5)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .stroke(XiangqiTheme.pieceWoodLight.opacity(0.72), lineWidth: 1.1)
                            .padding(5)
                    )
                    .shadow(color: XiangqiTheme.vermilionDark.opacity(0.42), radius: 18, x: 0, y: 8)

                VStack(spacing: 4) {
                    Text("绝 杀")
                        .font(XiangqiTheme.pieceFont(size: 46))
                        .foregroundStyle(XiangqiTheme.pieceWoodLight)
                        .tracking(4)

                    if !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(XiangqiTheme.pieceWoodLight.opacity(0.92))
                            .tracking(1)
                    }
                }
                .padding(.horizontal, 36)
                .padding(.vertical, 18)
            }
            .fixedSize()
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(XiangqiTheme.paperBackground.opacity(0.94))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(XiangqiTheme.cardSelectedBorder, lineWidth: 1.5)
                )
                .shadow(color: Color.black.opacity(0.18), radius: 20, x: 0, y: 10)
        )
        .allowsHitTesting(false)
    }
}
