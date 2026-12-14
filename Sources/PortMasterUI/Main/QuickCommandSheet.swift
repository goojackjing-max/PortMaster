import SwiftUI
import PortMasterCore

/// 快捷命令面板：点击即发送到当前终端会话（Xshell 快速命令集）
struct QuickCommandSheet: View {
    @ObservedObject var store: SessionStore
    var onSend: (String) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "bolt.fill")
                    .foregroundStyle(AppTheme.accent)
                Text("快捷命令").font(.headline)
                Spacer()
                Button("关闭") { dismiss() }.buttonStyle(GlassButton())
            }

            Text("点击命令发送到当前终端")
                .font(.caption)
                .foregroundStyle(.secondary)

            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(store.settings.quickCommands) { cmd in
                        Button {
                            onSend(cmd.command + "\n")
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Image(systemName: "chevron.right.circle.fill")
                                        .foregroundStyle(AppTheme.accent)
                                    Text(cmd.name)
                                        .font(.subheadline)
                                        .foregroundStyle(.primary)
                                }
                                Text(cmd.command)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(12)
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(AppTheme.accent.opacity(0.2), lineWidth: 0.8))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(minHeight: 260)
        }
        .padding(18)
        .frame(width: 560, height: 440)
    }
}
