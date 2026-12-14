import SwiftUI
import PortMasterCore

/// 液态玻璃主题：封装 Liquid Glass 材质与统一视觉规范。
/// 运行于 macOS 26+ 时使用系统原生 Liquid Glass，低版本回退到材料模糊。
/// 强调色与玻璃风格跟随应用设置实时生效。
enum AppTheme {

    // MARK: - 强调色调色板

    struct Palette {
        let accent: Color
        let prominent: Color
        let glow: Color
        let gradientA: Color
        let gradientB: Color
    }

    private static let palettes: [String: Palette] = [
        "blue": Palette(
            accent: Color(red: 0.36, green: 0.62, blue: 1.0),
            prominent: Color(red: 0.24, green: 0.52, blue: 0.96),
            glow: Color(red: 0.45, green: 0.72, blue: 1.0).opacity(0.55),
            gradientA: Color(red: 0.22, green: 0.44, blue: 0.88),
            gradientB: Color(red: 0.42, green: 0.62, blue: 1.0)
        ),
        "purple": Palette(
            accent: Color(red: 0.58, green: 0.42, blue: 0.96),
            prominent: Color(red: 0.48, green: 0.32, blue: 0.9),
            glow: Color(red: 0.66, green: 0.5, blue: 1.0).opacity(0.55),
            gradientA: Color(red: 0.42, green: 0.28, blue: 0.82),
            gradientB: Color(red: 0.62, green: 0.44, blue: 0.98)
        ),
        "green": Palette(
            accent: Color(red: 0.29, green: 0.82, blue: 0.52),
            prominent: Color(red: 0.18, green: 0.72, blue: 0.44),
            glow: Color(red: 0.35, green: 0.88, blue: 0.58).opacity(0.55),
            gradientA: Color(red: 0.16, green: 0.6, blue: 0.42),
            gradientB: Color(red: 0.3, green: 0.78, blue: 0.55)
        ),
        "orange": Palette(
            accent: Color(red: 1.0, green: 0.56, blue: 0.24),
            prominent: Color(red: 0.94, green: 0.46, blue: 0.16),
            glow: Color(red: 1.0, green: 0.66, blue: 0.36).opacity(0.55),
            gradientA: Color(red: 0.86, green: 0.4, blue: 0.16),
            gradientB: Color(red: 1.0, green: 0.58, blue: 0.3)
        ),
    ]

    /// 当前强调色名称
    @MainActor static var accentName: String = "blue"
    /// 玻璃风格：liquid / classic
    @MainActor static var glassStyle: String = "liquid"

    /// 应用设置中的主题
    @MainActor static func apply(settings: AppSettings) {
        accentName = settings.themeAccent
        glassStyle = settings.glassStyle
    }

    @MainActor private static var palette: Palette {
        palettes[accentName] ?? palettes["blue"]!
    }

    /// 强调色
    @MainActor static var accent: Color { palette.accent }
    @MainActor static var accentProminent: Color { palette.prominent }
    /// 背景光晕色
    @MainActor static var glow: Color { palette.glow }

    // MARK: - 状态色

    static let connected = Color(red: 0.29, green: 0.82, blue: 0.46)
    static let connecting = Color(red: 1.0, green: 0.72, blue: 0.2)
    static let failed = Color(red: 0.95, green: 0.38, blue: 0.38)
    static let idle = Color.gray.opacity(0.55)

    // MARK: - 圆角规范

    static let panelRadius: CGFloat = 16
    static let controlRadius: CGFloat = 12
    static let smallRadius: CGFloat = 8
    static let chipRadius: CGFloat = 20
}

// MARK: - 玻璃材质

extension View {
    /// 玻璃面板：系统原生 Liquid Glass，低版本或经典风格回退材料模糊
    @ViewBuilder
    func glassPanel(cornerRadius: CGFloat = AppTheme.panelRadius) -> some View {
        if #available(macOS 26.0, *), AppTheme.glassStyle == "liquid" {
            glassEffect(.regular, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        } else {
            background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(.white.opacity(0.14), lineWidth: 0.6))
        }
    }

    /// 玻璃容器（条状：工具栏、侧栏、状态栏）
    @ViewBuilder
    func glassBar(cornerRadius: CGFloat = AppTheme.controlRadius) -> some View {
        if #available(macOS 26.0, *), AppTheme.glassStyle == "liquid" {
            glassEffect(.regular, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        } else {
            background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(.white.opacity(0.12), lineWidth: 0.5))
        }
    }

    /// 玻璃容器（全幅：工作区、列表背景），带内描边与投影
    func glassSurface(cornerRadius: CGFloat = AppTheme.panelRadius) -> some View {
        ZStack {
            if #available(macOS 26.0, *), AppTheme.glassStyle == "liquid" {
                glassEffect(.regular, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            } else {
                background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            }
        }
        .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(.white.opacity(0.16), lineWidth: 0.6))
        .shadow(color: .black.opacity(0.25), radius: 10, y: 6)
    }
}

// MARK: - 按钮样式

/// 低版本回退按钮样式
struct GlassUIFallbackStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 12).padding(.vertical, 7)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(.white.opacity(0.2), lineWidth: 0.5))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}

/// 统一玻璃按钮样式：macOS 26+ 使用系统 Liquid Glass，低版本回退材料模糊
struct GlassButton: ButtonStyle {
    var prominent = false

    func makeBody(configuration: Configuration) -> some View {
        if #available(macOS 26.0, *), AppTheme.glassStyle == "liquid" {
            configuration.label
                .buttonStyle(.glass)
        } else if prominent {
            configuration.label
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(
                    LinearGradient(colors: [AppTheme.accent, AppTheme.accentProminent],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: Capsule()
                )
                .overlay(Capsule().strokeBorder(.white.opacity(0.3), lineWidth: 0.5))
                .scaleEffect(configuration.isPressed ? 0.97 : 1)
        } else {
            configuration.label
                .buttonStyle(GlassUIFallbackStyle())
        }
    }
}

/// 主操作按钮（强调色渐变填充）
struct ProminentGlassButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        if #available(macOS 26.0, *), AppTheme.glassStyle == "liquid" {
            configuration.label
                .buttonStyle(.glassProminent)
        } else {
            configuration.label
                .padding(.horizontal, 16).padding(.vertical, 9)
                .background(
                    LinearGradient(colors: [AppTheme.accent, AppTheme.accentProminent],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: Capsule()
                )
                .overlay(Capsule().strokeBorder(.white.opacity(0.35), lineWidth: 0.5))
                .shadow(color: AppTheme.glow, radius: 12, y: 6)
                .scaleEffect(configuration.isPressed ? 0.97 : 1)
        }
    }
}

/// 图标按钮样式：圆形玻璃，悬浮高亮
struct IconGlassButton: ButtonStyle {
    var isActive: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(width: 34, height: 34)
            .glassBar(cornerRadius: 17)
            .overlay(
                RoundedRectangle(cornerRadius: 17, style: .continuous)
                    .strokeBorder(isActive ? AppTheme.accent.opacity(0.8) : .white.opacity(0.15), lineWidth: isActive ? 1.2 : 0.6)
            )
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

// MARK: - 背景

/// 沉稳专业背景：深色石墨基底 + 克制的顶部光晕 + 细腻网格纹理。
/// 玻璃需要背后有层次才能呈现质感，但光晕过亮会糊成一片——这里刻意压低强度。
struct BackdropView: View {
    var body: some View {
        TimelineView(.animation) { context in
            let phase = context.date.timeIntervalSinceReferenceDate
            let drift = sin(phase * 0.12) * 0.5 + 0.5

            ZStack {
                // 石墨深色基底（克制、沉稳，不与终端争视觉）
                LinearGradient(
                    colors: [
                        Color(red: 0.075, green: 0.085, blue: 0.105),
                        Color(red: 0.055, green: 0.063, blue: 0.082),
                        Color(red: 0.038, green: 0.044, blue: 0.060)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                // 顶部聚光：一束柔和的强调色，强度很低
                radialGlow(x: 0.30 + drift * 0.08, y: 0.02, size: 760, opacity: 0.20)
                radialGlow(x: 0.92, y: 0.10, size: 640, opacity: 0.13,
                           color: Color(red: 0.45, green: 0.42, blue: 0.85))

                // 细网格纹理：提供专业工具的结构感
                GridTexture()
                    .opacity(0.5)
            }
        }
        .ignoresSafeArea()
    }

    private func radialGlow(x: Double, y: Double, size: CGFloat, opacity: Double,
                            color: Color? = nil) -> some View {
        Circle()
            .fill((color ?? AppTheme.accent).opacity(opacity))
            .frame(width: size, height: size)
            .blur(radius: 120)
            .offset(x: (x - 0.5) * 1100, y: (y - 0.5) * 500)
    }
}

/// 细网格纹理（用 Canvas 绘制，性能友好）
private struct GridTexture: View {
    var body: some View {
        Canvas { context, size in
            let spacing: CGFloat = 28
            let color = Color.white.opacity(0.035)
            let style = StrokeStyle(lineWidth: 0.5)
            for x in stride(from: 0, through: size.width, by: spacing) {
                var path = Path()
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: size.height))
                context.stroke(path, with: .color(color), style: style)
            }
            for y in stride(from: 0, through: size.height, by: spacing) {
                var path = Path()
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: size.width, y: y))
                context.stroke(path, with: .color(color), style: style)
            }
        }
    }
}

// MARK: - 通用组件

/// 圆形图标徽标（玻璃底 + 强调色图标）
struct IconBadge: View {
    let systemImage: String
    var color: Color? = nil
    var size: CGFloat = 30

    var body: some View {
        ZStack {
            Circle()
                .fill(.ultraThinMaterial)
                .frame(width: size, height: size)
                .overlay(Circle().strokeBorder(.white.opacity(0.2), lineWidth: 0.6))
            Image(systemName: systemImage)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(color ?? AppTheme.accent)
        }
    }
}

/// 状态指示点（带光晕）
struct StatusDot: View {
    let color: Color
    var size: CGFloat = 8

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
            .shadow(color: color.opacity(0.9), radius: 6)
    }
}

/// 强调色胶囊（小标签）
struct AccentChip: View {
    let text: String
    var systemImage: String? = nil

    var body: some View {
        HStack(spacing: 4) {
            if let systemImage {
                Image(systemName: systemImage).font(.caption2)
            }
            Text(text).font(.caption)
        }
        .padding(.horizontal, 9).padding(.vertical, 3)
        .background(AppTheme.accent.opacity(0.18), in: Capsule())
        .overlay(Capsule().strokeBorder(AppTheme.accent.opacity(0.4), lineWidth: 0.6))
        .foregroundStyle(AppTheme.accent)
    }
}
