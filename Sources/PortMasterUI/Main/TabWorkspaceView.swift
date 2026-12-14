import SwiftUI
import PortMasterCore
import PortMasterNet

/// 工作区分屏状态
@MainActor
final class WorkspaceState: ObservableObject {
    @Published var isSplit = false
    /// 分屏方向：true 为左右，false 为上下
    @Published var splitHorizontal = true
    /// 分屏第二窗格的稳定标识
    let splitSessionID = UUID()
}

/// 标签工作区（融合 Xshell 多标签终端与 MobaXterm 标签页 + SFTP + 分屏）。
/// 每个标签对应一个会话，支持终端与 SFTP 两种视图，含会话录制。
struct TabWorkspaceView: View {
    @ObservedObject var store: SessionStore
    @ObservedObject var connections: ConnectionManager
    @ObservedObject var workspace: WorkspaceState
    @Binding var activeController: TerminalController?

    let tabs: [WorkspaceTab]
    let selectedID: UUID?
    var onCloseTab: (UUID) -> Void
    var onNewSession: () -> Void
    var onLocalTerminal: () -> Void
    var onToolbox: () -> Void
    var onImport: () -> Void
    var onOpenClipboard: (() -> Void)? = nil
    var onThemePanel: (() -> Void)? = nil
    var onHighlightPanel: (() -> Void)? = nil
    var onKeyMapPanel: (() -> Void)? = nil
    var onSendToAll: (() -> Void)? = nil

    private var selected: WorkspaceTab? {
        tabs.first { $0.id == selectedID }
    }

    private var terminalTheme: TerminalTheme {
        TerminalThemeLibrary.theme(id: store.settings.terminalTheme)
    }

    var body: some View {
        if tabs.isEmpty {
            WelcomeView(onNewSession: onNewSession, onLocalTerminal: onLocalTerminal,
                        onToolbox: onToolbox, onImport: onImport)
        } else if let tab = selected {
            content(tab)
        } else {
            WelcomeView(onNewSession: onNewSession, onLocalTerminal: onLocalTerminal,
                        onToolbox: onToolbox, onImport: onImport)
        }
    }

    @ViewBuilder
    private func content(_ tab: WorkspaceTab) -> some View {
        if tab.kind == .sftp {
            SFTPPanel(session: tab.session)
                .id(tab.id)
        } else if workspace.isSplit {
            splitContent(tab)
        } else {
            terminalPane(tab)
        }
    }

    @ViewBuilder
    private func splitContent(_ tab: WorkspaceTab) -> some View {
        let primary = terminalPane(tab)
        let secondary = localPane()
        Group {
            if workspace.splitHorizontal {
                HSplitView { primary; secondary }
            } else {
                VSplitView { primary; secondary }
            }
        }
    }

    private func terminalPane(_ tab: WorkspaceTab) -> some View {
        TerminalArea(tab: tab, store: store, connections: connections,
                     theme: terminalTheme, cursorStyle: store.settings.cursorStyle,
                     onCopy: { store.copyToPasteboard($0) },
                     controllerBinding: $activeController,
                     onOpenClipboard: onOpenClipboard,
                     onThemePanel: onThemePanel,
                     onHighlightPanel: onHighlightPanel,
                     onKeyMapPanel: onKeyMapPanel,
                     onSendToAll: onSendToAll)
            .id(tab.id)
    }

    /// 分屏第二窗格：独立本地终端（稳定 id，避免重建）
    private func localPane() -> some View {
        let local = Session(id: workspace.splitSessionID,
                            name: "分屏终端", protocolKind: .local,
                            fontSize: store.settings.defaultFontSize,
                            colorScheme: store.settings.defaultColorScheme)
        return TerminalArea(tab: WorkspaceTab(id: local.id, session: local, kind: .terminal),
                            store: store, connections: connections,
                            theme: terminalTheme, cursorStyle: store.settings.cursorStyle,
                            onCopy: { store.copyToPasteboard($0) },
                            onOpenClipboard: onOpenClipboard)
            .id(local.id)
    }
}

/// 工作区标签定义
struct WorkspaceTab: Identifiable {
    let id: UUID          // 使用会话 ID
    var session: Session
    let kind: Kind

    enum Kind {
        case terminal
        case sftp
    }

    var title: String {
        session.name
    }
}

/// 终端区域状态持有（规避 @State 宏在 CLT 环境的可用性问题）
@MainActor
final class TerminalAreaState: ObservableObject {
    @Published var recorder: SessionRecorder?
    @Published var terminalKind: TerminalPanel.Kind?
    @Published var serialError: String?
    @Published var fontSize: Double = 13
}

/// 终端区域：包装 TerminalPanel，处理连接状态、录制与进程生命周期。
private struct TerminalArea: View {
    let tab: WorkspaceTab
    @ObservedObject var store: SessionStore
    @ObservedObject var connections: ConnectionManager
    var theme: TerminalTheme? = nil
    var cursorStyle: String = "block"
    var onCopy: ((String) -> Void)? = nil
    @StateObject private var ui = TerminalAreaState()
    @StateObject private var controller = TerminalController()
    /// 供外部（菜单/命令）驱动的控制器引用
    var controllerBinding: Binding<TerminalController?>? = nil
    var onOpenClipboard: (() -> Void)? = nil
    var onThemePanel: (() -> Void)? = nil
    var onHighlightPanel: (() -> Void)? = nil
    var onKeyMapPanel: (() -> Void)? = nil
    var onSendToAll: (() -> Void)? = nil

    private var menuContext: TerminalMenuContext {
        let connected = connections.isConnected(tab.id)
        let localIP = Self.localIPAddress()
        return TerminalMenuContext(
            isConnected: connected,
            hasSession: true,
            remoteHost: tab.session.protocolKind == .local ? "" : tab.session.host,
            localAddress: localIP,
            onDisconnect: { connections.disconnect(id: tab.id) },
            onReconnect: { connections.disconnect(id: tab.id)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self.reconnect() } },
            onFind: { controller.searchBarVisible = true },
            onZoomIn: zoomIn, onZoomOut: zoomOut,
            onThemePanel: onThemePanel ?? {},
            onSFTP: { NotificationCenter.default.post(name: Notification.Name("com.portmaster.command"),
                                                       object: nil, userInfo: ["action": "openSFTP"]) },
            onZModemUpload: { controller.sendText("rz -be\r") },
            onZModemDownload: { controller.sendText("sz -be \r") },
            onOpenClipboard: onOpenClipboard ?? {},
            onHighlightPanel: onHighlightPanel ?? {},
            onKeyMapPanel: onKeyMapPanel ?? {},
            onSendToAll: onSendToAll ?? {},
            onSearchWeb: { _ in }
        )
    }

    var body: some View {
        ZStack {
            if let kind = ui.terminalKind {
                VStack(spacing: 0) {
                    if controller.searchBarVisible {
                        TerminalFindBar(controller: controller)
                    }
                    TerminalPanel(kind: kind, fontSize: ui.fontSize,
                                  colorScheme: tab.session.colorScheme,
                                  theme: theme, cursorStyle: cursorStyle,
                                  onData: { data in
                                      connections.recordTraffic(data, for: tab.id)
                                      ui.recorder?.append(data)
                                  }, onExit: {
                                      connections.setState(.closed, for: tab.id)
                                  }, onCopy: onCopy,
                                  controller: controller)
                        .contextMenu {
                            TerminalContextMenu(controller: controller,
                                                store: store,
                                                context: menuContext)
                        }
                    Spacer(minLength: 0).frame(height: 0)
                }
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle")
                    Text(ui.serialError ?? "正在启动会话…")
                }
                .foregroundStyle(ui.serialError == nil ? Color.secondary : Color.orange)
            }
        }
        .onAppear {
            ui.fontSize = tab.session.fontSize
            controllerBinding?.wrappedValue = controller
        }
        .onAppear {
            connections.setState(.connecting, for: tab.id)
            connections.resetTraffic(for: tab.id)
            ui.terminalKind = buildKind()
            if tab.session.recordLog {
                let dir = SessionStore.appSupportDir().appendingPathComponent("Logs", isDirectory: true)
                try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                let url = dir.appendingPathComponent("\(tab.session.name.replacingOccurrences(of: "/", with: "_"))-\(Date().formatted(date: .abbreviated, time: .omitted)).log")
                ui.recorder = SessionRecorder(url: url)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                if connections.state(id: tab.id) == .connecting {
                    connections.setState(.connected, for: tab.id)
                }
            }
        }
        .onDisappear {
            ui.recorder?.close()
            ui.recorder = nil
        }
    }

    private func zoomIn() {
        ui.fontSize = min(28, ui.fontSize + 1)
        controller.setFontSize(CGFloat(ui.fontSize))
    }

    private func zoomOut() {
        ui.fontSize = max(8, ui.fontSize - 1)
        controller.setFontSize(CGFloat(ui.fontSize))
    }

    /// 供外部查找栏显示
    func showFindBar() { controller.searchBarVisible = true }

    /// 重新连接：断开后按会话类型重建
    private func reconnect() {
        let s = tab.session
        guard s.protocolKind == .ssh || s.protocolKind == .telnet else { return }
        connections.connect(s)
    }

    /// 获取本机首个非回环 IPv4 地址（供右键「粘贴本地地址」）
    private static func localIPAddress() -> String {
        // 通过系统命令读取，避免沿用易错的手写 C 指针遍历
        let task = Process()
        task.launchPath = "/bin/sh"
        task.arguments = ["-c", "ipconfig getifaddr en0 2>/dev/null || ipconfig getifaddr en1 2>/dev/null"]
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = Pipe()
        try? task.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        let ip = String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return ip.isEmpty ? "127.0.0.1" : ip
    }

    private func buildKind() -> TerminalPanel.Kind? {
        let session = tab.session
        // 环境变量转 KEY=VALUE 列表
        let env = session.envVars.isEmpty ? nil : session.envVars.map { "\($0.key)=\($0.value)" }
        switch session.protocolKind {
        case .ssh:
            return .process(executable: "/usr/bin/ssh",
                            arguments: SessionProcess.sshArguments(session: session),
                            environment: env)
        case .telnet:
            return .process(executable: "/usr/bin/telnet",
                            arguments: [session.host, String(session.port)],
                            environment: env)
        case .rlogin:
            let user = session.username.isEmpty ? (NSUserName()) : session.username
            let port = session.port > 0 ? session.port : 513
            return .process(executable: "/usr/bin/rlogin",
                            arguments: ["-p", String(port), session.host, "-l", user],
                            environment: env)
        case .serial:
            let port = SerialPort()
            let config = SerialPort.Config(path: session.host.isEmpty ? "/dev/cu.usbserial-1410" : session.host,
                                           baudRate: session.port > 0 ? session.port : 9600)
            do {
                try port.open(config: config)
                return .serial(port: port)
            } catch {
                ui.serialError = error.localizedDescription
                return nil
            }
        case .local:
            // 让本地 Shell 输出 ANSI 彩色（Xshell 连 Linux 时的效果）：
            // CLICOLOR_FORCE 让 ls 强制彩色，TERM 声明 256 色
            var localEnv = session.envVars
            localEnv["CLICOLOR"] = "1"
            localEnv["CLICOLOR_FORCE"] = "1"
            localEnv["TERM"] = "xterm-256color"
            let envList = localEnv.map { "\($0.key)=\($0.value)" }
            return .process(executable: "/bin/zsh", arguments: [], environment: envList)
        case .sftp, .tcp:
            return .process(executable: "/usr/bin/ssh",
                            arguments: SessionProcess.sshArguments(session: session),
                            environment: env)
        case .rdp, .vnc, .ftp:
            // 外部协议由工具栏/菜单调用系统应用打开，终端区给出提示
            return .process(executable: "/bin/echo",
                            arguments: ["\(session.protocolKind.displayName) 会话请通过工具栏「外部打开」启动系统应用。"],
                            environment: env)
        }
    }
}
