import SwiftUI
import AppKit
import PortMasterCore
import PortMasterNet

/// 工具箱状态持有（规避 @State 宏）
@MainActor
final class ToolBoxState: ObservableObject {
    @Published var tab = 0
    @Published var target = ""
    @Published var port = ""
    @Published var selectedTool: NetworkToolKind = .ping
    @Published var addCommand = false
    @Published var commandName = ""
    @Published var commandText = ""
}

/// 综合工具箱：网络诊断 / 外部协议 / 剪贴板历史 / 快捷命令（MobaXterm + Xshell 工具能力）
struct ToolboxView: View {
    @ObservedObject var store: SessionStore
    @StateObject private var ui = ToolBoxState()
    @StateObject private var runner = NetworkToolRunner()
    var onSend: (String) -> Void

    private let tabs = ["网络工具", "外部协议", "剪贴板", "快捷命令"]

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 4) {
                ForEach(0..<tabs.count, id: \.self) { i in
                    Button { ui.tab = i } label: {
                        Text(tabs[i])
                            .font(.subheadline)
                            .foregroundStyle(ui.tab == i ? AppTheme.accent : .secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(ui.tab == i ? AppTheme.accent.opacity(0.16) : Color.clear,
                                        in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(5)
            .glassBar()

            ZStack {
                currentPane
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(16)
        .frame(width: 720, height: 560)
    }

    @ViewBuilder
    private var currentPane: some View {
        switch ui.tab {
        case 0: AnyView(NetworkToolsPane(ui: ui, runner: runner))
        case 1: AnyView(ExternalProtocolsPane(ui: ui))
        case 2: AnyView(ClipboardPane(store: store))
        default: AnyView(QuickCommandsPane(store: store, ui: ui, onSend: onSend))
        }
    }
}

// MARK: - 网络工具

private struct NetworkToolsPane: View {
    @ObservedObject var ui: ToolBoxState
    @ObservedObject var runner: NetworkToolRunner

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Picker("", selection: $ui.selectedTool) {
                    ForEach(NetworkToolKind.allCases) { tool in
                        Label(tool.displayName, systemImage: tool.symbol).tag(tool)
                    }
                }
                .frame(width: 190)

                if ui.selectedTool.needsTarget {
                    TextField(ui.selectedTool.hint, text: $ui.target)
                        .textFieldStyle(.roundedBorder)
                }
                if ui.selectedTool.needsPort {
                    TextField("端口 22,80,443", text: $ui.port)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 150)
                }

                Button { runner.run(tool: ui.selectedTool, target: ui.target, port: ui.port) } label: {
                    Label("运行", systemImage: "play.fill")
                }
                .buttonStyle(ProminentGlassButton())
                .disabled(runner.running || (ui.selectedTool.needsTarget && ui.target.isEmpty))

                if runner.running {
                    Button { runner.stop() } label: { Label("停止", systemImage: "stop.fill") }
                        .buttonStyle(GlassButton())
                }
            }

            ScrollView {
                Text(runner.output.isEmpty ? "选择工具并点击「运行」开始诊断" : runner.output)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(runner.output.isEmpty ? .tertiary : .primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                    .padding(10)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .glassSurface(cornerRadius: AppTheme.controlRadius)

            HStack {
                Button { runner.clear() } label: { Label("清空输出", systemImage: "trash") }
                    .buttonStyle(GlassButton())
                Spacer()
                Text("基于系统命令：ping / traceroute / nslookup / dig / nc / netstat / curl")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
    }
}

// MARK: - 外部协议

private struct ExternalProtocolsPane: View {
    @ObservedObject var ui: ToolBoxState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "globe").foregroundStyle(AppTheme.accent)
                TextField("主机地址或 IP（如 192.168.1.10）", text: $ui.target)
                    .textFieldStyle(.roundedBorder)
            }
            Text("以下协议交由 macOS 系统应用打开；RDP/VNC 需本机安装对应客户端。")
                .font(.caption)
                .foregroundStyle(.secondary)

            List(ExternalProtocol.allCases) { proto in
                HStack(spacing: 10) {
                    Image(systemName: proto.symbol)
                        .foregroundStyle(AppTheme.accent)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(proto.displayName).font(.subheadline)
                        Text("默认端口 \(proto.defaultPort)").font(.caption2).foregroundStyle(.tertiary)
                    }
                    Spacer()
                    Button("打开") { open(proto) }
                        .buttonStyle(GlassButton())
                        .disabled(!proto.canOpenWithSystem || ui.target.isEmpty)
                }
                .padding(.vertical, 4)
            }
            .listStyle(.plain)
            .glassSurface(cornerRadius: AppTheme.controlRadius)
        }
    }

    private func open(_ proto: ExternalProtocol) {
        let scheme: String
        switch proto {
        case .vnc: scheme = "vnc"
        case .ftp: scheme = "ftp"
        case .http: scheme = "http"
        case .https: scheme = "https"
        default: return
        }
        guard let url = URL(string: "\(scheme)://\(ui.target)") else { return }
        NSWorkspace.shared.open(url)
    }
}

// MARK: - 剪贴板历史

private struct ClipboardPane: View {
    @ObservedObject var store: SessionStore

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "clipboard").foregroundStyle(AppTheme.accent)
                Text("剪贴板历史").font(.headline)
                Spacer()
                Button("清空") { store.clearClipboardHistory() }
                    .buttonStyle(GlassButton())
            }
            if store.settings.clipboardHistory.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "clipboard").font(.system(size: 36)).foregroundStyle(.tertiary)
                    Text("暂无历史记录").foregroundStyle(.secondary)
                    Text("在终端中复制的文本会自动记录于此").font(.caption).foregroundStyle(.tertiary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(store.settings.clipboardHistory, id: \.self) { text in
                    HStack {
                        Text(text).font(.system(size: 12, design: .monospaced)).lineLimit(2)
                        Spacer()
                        Button { store.copyToPasteboard(text) } label: {
                            Image(systemName: "doc.on.clipboard")
                        }
                        .buttonStyle(GlassButton())
                    }
                    .padding(.vertical, 3)
                }
                .listStyle(.plain)
            }
        }
        .padding(4)
    }
}

// MARK: - 快捷命令

private struct QuickCommandsPane: View {
    @ObservedObject var store: SessionStore
    @ObservedObject var ui: ToolBoxState
    var onSend: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "command").foregroundStyle(AppTheme.accent)
                Text("快捷命令").font(.headline)
                Spacer()
                Button { ui.addCommand.toggle() } label: { Label("新增", systemImage: "plus") }
                    .buttonStyle(GlassButton())
            }

            if ui.addCommand {
                HStack(spacing: 8) {
                    TextField("名称", text: $ui.commandName).textFieldStyle(.roundedBorder).frame(width: 130)
                    TextField("命令", text: $ui.commandText).textFieldStyle(.roundedBorder)
                    Button("保存") {
                        guard !ui.commandName.isEmpty, !ui.commandText.isEmpty else { return }
                        store.addQuickCommand(QuickCommand(name: ui.commandName, command: ui.commandText))
                        ui.commandName = ""
                        ui.commandText = ""
                        ui.addCommand = false
                    }
                    .buttonStyle(ProminentGlassButton())
                    Button("取消") { ui.addCommand = false }.buttonStyle(GlassButton())
                }
                .glassPanel(cornerRadius: AppTheme.smallRadius)
                .padding(8)
            }

            List {
                ForEach(store.settings.quickCommands) { cmd in
                    HStack(spacing: 10) {
                        Image(systemName: "chevron.right.circle.fill")
                            .foregroundStyle(AppTheme.accent)
                            .onTapGesture { onSend(cmd.command + "\n") }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(cmd.name).font(.subheadline)
                            Text(cmd.command).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button { store.removeQuickCommand(id: cmd.id) } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(GlassButton())
                    }
                    .padding(.vertical, 3)
                    .contentShape(Rectangle())
                    .onTapGesture { onSend(cmd.command + "\n") }
                }
            }
            .listStyle(.plain)
            .glassSurface(cornerRadius: AppTheme.controlRadius)
            Text("点击命令即可发送到当前终端会话")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
    }
}
