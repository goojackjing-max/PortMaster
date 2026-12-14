import SwiftUI
import PortMasterCore
import PortMasterNet

/// Xshell 风格密集图标工具栏：分组图标按钮 + 分隔线，图标优先、文字退居 tooltip。
struct ToolbarView: View {
    @ObservedObject var connections: ConnectionManager

    let currentSession: Session?
    let onConnect: () -> Void
    let onDisconnect: () -> Void
    let onEdit: () -> Void
    let onBatch: () -> Void
    let onSettings: () -> Void
    let onNew: () -> Void
    let onToolbox: () -> Void
    let onSplit: () -> Void
    let onQuickCommand: () -> Void

    private var isConnected: Bool {
        guard let s = currentSession else { return false }
        return connections.isConnected(s.id)
    }

    var body: some View {
        HStack(spacing: 2) {
            // 文件组
            toolIcon("plus.rectangle.on.rectangle", title: "新建会话 (⌘N)", tint: AppTheme.accent, action: onNew)
            toolIcon("folder.open", title: "打开会话（导入）(⇧⌘I)") { PMCommand.post(PMCommand.importSessions) }
            toolIcon("square.and.arrow.down", title: "保存会话（导出）(⇧⌘E)") { PMCommand.post(PMCommand.exportSessions) }
            toolDivider()

            // 连接组
            toolIcon(isConnected ? "power" : "cable.connector",
                     title: isConnected ? "断开连接" : "连接",
                     tint: isConnected ? AppTheme.failed : AppTheme.connected,
                     action: isConnected ? onDisconnect : onConnect)
                .disabled(currentSession == nil)
            toolIcon("arrow.clockwise", title: "重新连接") { PMCommand.post(PMCommand.reconnect) }
                .disabled(currentSession == nil)
            toolIcon("gearshape", title: "会话属性 (⌥⌘I)", action: onEdit)
                .disabled(currentSession == nil)
            toolDivider()

            // 视图组
            toolIcon("sidebar.left", title: "显示/隐藏会话侧栏 (⌥⌘B)") { PMCommand.post(PMCommand.toggleSidebar) }
            toolIcon("magnifyingglass", title: "查找 (⌘F)") { PMCommand.post(PMCommand.find) }
            toolIcon("textformat.size.larger", title: "放大字体 (⌘+)") { PMCommand.post(PMCommand.zoomIn) }
            toolIcon("textformat.size.smaller", title: "缩小字体 (⌘-)") { PMCommand.post(PMCommand.zoomOut) }
            toolIcon("rectangle.split.2x1", title: "左右分屏 (⌥⌘D)", action: onSplit)
            toolIcon("rectangle.split.3x1", title: "上下分屏") { PMCommand.post(PMCommand.splitVertical) }
            toolIcon("rectangle.on.rectangle", title: "退出/切换分屏") { PMCommand.post(PMCommand.toggleSplit) }
            toolDivider()

            // 编辑组
            toolIcon("doc.on.doc", title: "复制 (⌘C)") { PMCommand.post(PMCommand.copyTerminal) }
            toolIcon("clipboard", title: "粘贴 (⌘V)") { PMCommand.post(PMCommand.pasteTerminal) }
            toolIcon("selection.pin.in.out", title: "全选 (⌘A)") { PMCommand.post(PMCommand.selectAllTerminal) }
            toolIcon("eraser", title: "清屏 (⌘L)") { PMCommand.post(PMCommand.clearScreen) }
            toolDivider()

            // 会话 / 工具组
            toolIcon("folder", title: "在新标签打开 SFTP") { PMCommand.post(PMCommand.openSFTP) }
                .disabled(!(currentSession?.protocolKind == .ssh))
            toolIcon("doc.on.doc.fill", title: "复制会话") { PMCommand.post(PMCommand.duplicateSession) }
                .disabled(currentSession == nil)
            toolIcon("square.stack.3d.down.forward", title: "批量执行 (⇧⌘M)", action: onBatch)
            toolIcon("wrench.and.screwdriver", title: "运维工具箱 (⇧⌘K)", tint: AppTheme.accent, action: onToolbox)
            toolIcon("bolt.fill", title: "快捷命令 (⇧⌘Q)", action: onQuickCommand)
            toolIcon("paintpalette", title: "配色方案") { PMCommand.post(PMCommand.colorScheme) }
            toolIcon("key.fill", title: "用户密钥管理") { PMCommand.post(PMCommand.sshKeyManager) }
            toolIcon("chart.xyaxis.line", title: "系统监控") { PMCommand.post(PMCommand.systemMonitor) }
            toolIcon("doc.text.magnifyingglass", title: "会话录制管理") { PMCommand.post(PMCommand.recordingManager) }
            toolDivider()
            toolIcon("bolt", title: "连接所有会话") { PMCommand.post(PMCommand.connectAll) }
            toolIcon("bolt.slash", title: "断开所有会话") { PMCommand.post(PMCommand.disconnectAll) }

            Spacer(minLength: 6)

            if let session = currentSession {
                HStack(spacing: 6) {
                    Image(systemName: session.protocolKind.symbol)
                        .foregroundStyle(AppTheme.accent)
                    Text(session.name)
                        .lineLimit(1)
                        .font(.system(size: 11, weight: .medium))
                    StatusDot(color: statusColor(session), size: 7)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .glassBar(cornerRadius: 6)
                .help(session.displayTarget)
            }

            toolIcon("slider.horizontal.3", title: "设置 (⌘,)", action: onSettings)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(.ultraThinMaterial)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(AppTheme.accent.opacity(0.18))
                .frame(height: 1)
        }
    }

    private func statusColor(_ session: Session) -> Color {
        switch connections.state(id: session.id) {
        case .connected: return AppTheme.connected
        case .connecting: return AppTheme.connecting
        case .failed: return AppTheme.failed
        default: return AppTheme.idle
        }
    }

    private func toolIcon(_ symbol: String,
                          title: String,
                          tint: Color? = nil,
                          action: @escaping () -> Void) -> some View {
        ToolIconButton(symbol: symbol, title: title, tint: tint, action: action)
    }

    private func toolDivider() -> some View {
        Divider()
            .frame(height: 18)
            .padding(.horizontal, 4)
    }
}

/// 紧凑图标按钮（Xshell 工具栏风格：14pt 图标 + hover 底 + tooltip）
private struct ToolIconButton: View {
    let symbol: String
    let title: String
    var tint: Color? = nil
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .regular))
                .frame(width: 24, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(tint ?? .primary.opacity(0.8))
        .help(title)
    }
}

// MARK: - 快速连接栏

/// 快速连接状态（规避 @State 宏缺失）
@MainActor
final class QuickConnectState: ObservableObject {
    @Published var host = ""
    @Published var port = "22"
    @Published var protocolKind: SessionProtocolKind = .ssh
    @Published var searchText = ""
}

/// Xshell 风格快速连接栏：协议 + 地址 + 端口 + 连接 + 会话树搜索。
struct QuickConnectBar: View {
    @StateObject private var state = QuickConnectState()

    let onQuickConnect: (String, Int, SessionProtocolKind) -> Void
    let onImport: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            Picker("", selection: $state.protocolKind) {
                ForEach([SessionProtocolKind.ssh, .telnet, .ftp, .rlogin], id: \.self) { kind in
                    Text(kind.displayName).tag(kind)
                }
            }
            .labelsHidden()
            .frame(width: 74)

            TextField("主机 IP 或域名", text: $state.host)
                .textFieldStyle(.roundedBorder)
                .frame(width: 180)
                .onSubmit { connect() }

            TextField("端口", text: $state.port)
                .textFieldStyle(.roundedBorder)
                .frame(width: 54)

            Button("连接") { connect() }
                .buttonStyle(GlassButton())
                .disabled(state.host.trimmingCharacters(in: .whitespaces).isEmpty)

            Divider()
                .frame(height: 18)
                .padding(.horizontal, 4)

            Image(systemName: "magnifyingglass")
                .foregroundStyle(.tertiary)
            TextField("搜索会话树或主机名", text: $state.searchText)
                .textFieldStyle(.plain)
                .frame(maxWidth: .infinity)

            Button { onImport() } label: {
                Image(systemName: "square.and.arrow.down")
            }
            .buttonStyle(.plain)
            .help("导入会话")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(.ultraThinMaterial)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(AppTheme.accent.opacity(0.12))
                .frame(height: 0.5)
        }
    }

    private func connect() {
        let host = state.host.trimmingCharacters(in: .whitespaces)
        guard !host.isEmpty else { return }
        onQuickConnect(host, Int(state.port) ?? 22, state.protocolKind)
        state.host = ""
    }
}

/// 底部状态栏（Xshell 状态栏 + MobaXterm 流量统计）
struct StatusBarView: View {
    @ObservedObject var connections: ConnectionManager
    @ObservedObject var store: SessionStore
    let currentSession: Session?

    private var connectedCount: Int {
        connections.states.values.filter { $0 == .connected }.count
    }

    private var totalRx: Int { connections.traffic.values.reduce(0) { $0 + $1.rx } }
    private var totalTx: Int { connections.traffic.values.reduce(0) { $0 + $1.tx } }

    var body: some View {
        HStack(spacing: 14) {
            HStack(spacing: 6) {
                StatusDot(color: connectedCount > 0 ? AppTheme.connected : AppTheme.idle, size: 7)
                Text(connectedCount > 0 ? "已连接 \(connectedCount) 个" : "未连接")
            }

            Divider().frame(height: 12)

            Text("1, 1").monospacedDigit().foregroundStyle(.secondary)
            Text(TerminalEncoding(rawValue: store.settings.encoding)?.displayName ?? "UTF-8")
                .foregroundStyle(.secondary)

            Divider().frame(height: 12)

            Text("\(connectedCount) 会话").foregroundStyle(.secondary)

            if let session = currentSession {
                let t = connections.traffic[session.id]
                HStack(spacing: 4) {
                    Image(systemName: "arrow.up").foregroundStyle(AppTheme.accent)
                    Text(formatBytes(t?.tx ?? 0)).monospacedDigit()
                    Image(systemName: "arrow.down").foregroundStyle(AppTheme.connected)
                    Text(formatBytes(t?.rx ?? 0)).monospacedDigit()
                }
                .foregroundStyle(.secondary)
            }

            Spacer()

            Text("CAPS").foregroundStyle(.tertiary)
            Text("NUM").foregroundStyle(.tertiary)

            Divider().frame(height: 12)

            HStack(spacing: 5) {
                Circle().fill(AppTheme.accent).frame(width: 6, height: 6)
                Text("PortMaster · 专业连接控制中心")
            }
            .foregroundStyle(.tertiary)
        }
        .font(.caption)
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(AppTheme.accent.opacity(0.25))
                .frame(height: 1)
        }
    }

    private func formatBytes(_ bytes: Int) -> String {
        if bytes < 1024 { return "\(bytes)B" }
        if bytes < 1024 * 1024 { return String(format: "%.1fK", Double(bytes) / 1024) }
        return String(format: "%.1fM", Double(bytes) / 1024 / 1024)
    }
}
