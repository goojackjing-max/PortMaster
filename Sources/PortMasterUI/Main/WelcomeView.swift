import SwiftUI
import PortMasterCore

/// 欢迎页：工作区空状态时的品牌落地页，提供快捷入口与功能引导。
struct WelcomeView: View {
    var onNewSession: () -> Void
    var onLocalTerminal: () -> Void
    var onToolbox: () -> Void
    var onImport: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                Spacer(minLength: 20)

                // 品牌标识
                VStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(LinearGradient(colors: [AppTheme.accent, AppTheme.accentProminent],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 84, height: 84)
                        Text("›_")
                            .font(.system(size: 38, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white)
                    }
                    .shadow(color: AppTheme.glow, radius: 24, y: 10)

                    Text("PortMaster")
                        .font(.system(size: 30, weight: .semibold, design: .rounded))

                    Text("一个工作台，掌控所有连接")
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                }

                // 快捷入口卡片
                VStack(spacing: 12) {
                    Text("快速开始")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        WelcomeCard(symbol: "plus.circle.fill", title: "新建会话",
                                    subtitle: "SSH / Telnet / 串口", tint: AppTheme.accent, action: onNewSession)
                        WelcomeCard(symbol: "apple.terminal", title: "本地终端",
                                    subtitle: "立即打开 zsh", tint: .teal, action: onLocalTerminal)
                        WelcomeCard(symbol: "wrench.and.screwdriver", title: "运维工具箱",
                                    subtitle: "网络诊断 / 快捷命令", tint: .orange, action: onToolbox)
                        WelcomeCard(symbol: "square.and.arrow.down", title: "导入会话",
                                    subtitle: "Xshell / MobaXterm", tint: .purple, action: onImport)
                    }
                }
                .frame(maxWidth: 560)

                // 功能提示
                HStack(spacing: 18) {
                    FeatureHint(symbol: "tabs.badge", text: "多标签终端")
                    FeatureHint(symbol: "folder", text: "SFTP 传输")
                    FeatureHint(symbol: "tunnel", text: "端口转发")
                    FeatureHint(symbol: "rectangle.on.rectangle.angled", text: "会话分屏")
                    FeatureHint(symbol: "waveform.path.ecg", text: "批量执行")
                }
                .font(.caption)
                .foregroundStyle(.tertiary)

                Spacer(minLength: 20)
            }
            .frame(maxWidth: .infinity, minHeight: 560)
            .padding(32)
        }
    }
}

private struct WelcomeCard: View {
    let symbol: String
    let title: String
    let subtitle: String
    let tint: Color
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 22))
                    .foregroundStyle(tint)
                    .frame(width: 36)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            .padding(14)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(tint.opacity(0.25), lineWidth: 0.8))
        }
        .buttonStyle(.plain)
    }
}

private struct FeatureHint: View {
    let symbol: String
    let text: String

    var body: some View {
        VStack(spacing: 5) {
            Image(systemName: symbol)
                .font(.system(size: 16))
            Text(text)
                .font(.system(size: 10))
        }
    }
}
