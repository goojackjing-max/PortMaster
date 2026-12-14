import SwiftUI
import PortMasterCore

/// 快捷键速查窗口
struct ShortcutsHelpView: View {
    private struct Entry: Identifiable {
        let id = UUID()
        let keys: String
        let desc: String
    }
    private struct Group: Identifiable {
        let id = UUID()
        let title: String
        let icon: String
        let entries: [Entry]
    }

    private let groups: [Group] = [
        Group(title: "文件与会话", icon: "folder", entries: [
            Entry(keys: "⌘ N", desc: "新建会话"),
            Entry(keys: "⌘ T", desc: "新建本地终端"),
            Entry(keys: "⌘ W", desc: "关闭当前窗口"),
            Entry(keys: "⇧ ⌘ I", desc: "导入会话"),
            Entry(keys: "⇧ ⌘ E", desc: "导出会话"),
            Entry(keys: "⇧ ⌘ R", desc: "连接 / 断开当前会话"),
            Entry(keys: "⌥ ⌘ I", desc: "会话属性"),
        ]),
        Group(title: "视图", icon: "rectangle.on.rectangle", entries: [
            Entry(keys: "⌥ ⌘ B", desc: "显示 / 隐藏会话侧栏"),
            Entry(keys: "⌥ ⌘ D", desc: "左右分屏"),
            Entry(keys: "⌘ +", desc: "放大字体"),
            Entry(keys: "⌘ -", desc: "缩小字体"),
            Entry(keys: "⌘ 0", desc: "重置字体"),
            Entry(keys: "⌃ ⌘ F", desc: "进入全屏"),
        ]),
        Group(title: "终端", icon: "terminal", entries: [
            Entry(keys: "⌘ F", desc: "查找"),
            Entry(keys: "⌘ C", desc: "复制选中内容"),
            Entry(keys: "⌘ V", desc: "粘贴"),
            Entry(keys: "⌘ A", desc: "全选"),
            Entry(keys: "⌘ L", desc: "清屏"),
        ]),
        Group(title: "工具", icon: "wrench.and.screwdriver", entries: [
            Entry(keys: "⇧ ⌘ M", desc: "批量执行"),
            Entry(keys: "⇧ ⌘ K", desc: "运维工具箱"),
            Entry(keys: "⇧ ⌘ Q", desc: "快捷命令"),
            Entry(keys: "⌘ ,", desc: "设置"),
        ]),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                IconBadge(systemImage: "command", size: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text("快捷键速查").font(.title2.weight(.semibold))
                    Text("PortMaster 全平台快捷键一览").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
            }

            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                    ForEach(groups) { group in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 6) {
                                Image(systemName: group.icon).foregroundStyle(AppTheme.accent)
                                Text(group.title).font(.headline)
                            }
                            ForEach(group.entries) { entry in
                                HStack {
                                    Text(entry.desc).font(.callout).foregroundStyle(.primary)
                                    Spacer(minLength: 8)
                                    Text(entry.keys)
                                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                                        .foregroundStyle(AppTheme.accent)
                                        .padding(.horizontal, 8).padding(.vertical, 3)
                                        .background(AppTheme.accent.opacity(0.14), in: Capsule())
                                }
                            }
                        }
                        .padding(12)
                        .glassPanel(cornerRadius: AppTheme.controlRadius)
                    }
                }
            }

            HStack {
                Spacer()
                Button("关闭") { NSApplication.shared.keyWindow?.orderOut(nil) }
                    .keyboardShortcut(.cancelAction)
                    .buttonStyle(ProminentGlassButton())
            }
        }
        .padding(20)
        .frame(width: 760, height: 560)
    }
}

/// 关于窗口
struct AboutView: View {
    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(LinearGradient(colors: [AppTheme.accent, AppTheme.accentProminent],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 88, height: 88)
                Text("›_")
                    .font(.system(size: 38, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
            }
            .shadow(color: AppTheme.glow, radius: 16, y: 6)

            Text("PortMaster").font(.system(size: 26, weight:.bold))
            Text("专业连接控制中心 · 版本 1.0").font(.subheadline).foregroundStyle(.secondary)
            Text("融合 Xshell 与 MobaXterm 核心能力，为运维而生")
                .font(.callout).foregroundStyle(.secondary)

            Divider().padding(.horizontal, 40)

            VStack(alignment: .leading, spacing: 6) {
                FeatureLine(icon: "terminal", text: "SSH / Telnet / 串口 / Rlogin / 本地多协议终端")
                FeatureLine(icon: "folder", text: "SFTP 文件管理与批量执行")
                FeatureLine(icon: "tunnel", text: "本地 / 远程 / 动态 SSH 端口转发")
                FeatureLine(icon: "paintbrush", text: "6 套终端配色与液态玻璃界面")
                FeatureLine(icon: "wrench.and.screwdriver", text: "网络诊断工具箱与快捷命令")
            }

            Text("Built with Swift 6 + SwiftUI · SwiftTerm")
                .font(.caption2).foregroundStyle(.tertiary)
        }
        .padding(28)
        .frame(width: 440, height: 460)
    }
}

private struct FeatureLine: View {
    let icon: String
    let text: String
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon).foregroundStyle(AppTheme.accent).frame(width: 20)
            Text(text).font(.callout)
        }
    }
}
