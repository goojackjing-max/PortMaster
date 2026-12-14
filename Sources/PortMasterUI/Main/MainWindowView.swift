import SwiftUI
import UniformTypeIdentifiers
import PortMasterCore
import PortMasterNet

/// 主窗口状态持有（规避 CLT 环境缺少 SwiftUIMacros 插件导致 @State 宏不可用的问题，
/// 统一使用 ObservableObject + @StateObject）。
@MainActor
final class MainWindowState: ObservableObject {
    /// Xshell 风格：启动即打开一个本地 Shell 标签
    @Published var tabs: [WorkspaceTab]
    @Published var selectedTabID: UUID?

    init() {
        let localID = UUID()
        let local = Session(id: localID, name: "本地 Shell", protocolKind: .local)
        self.tabs = [WorkspaceTab(id: localID, session: local, kind: .terminal)]
        self.selectedTabID = localID
    }
    @Published var editSheetSession: Session?
    @Published var batchSheet = false
    @Published var settingsSheet = false
    @Published var createSheet = false
    @Published var renameSession: Session?
    @Published var newGroupDialog = false
    @Published var newGroupName = ""
    @Published var createProtocol: SessionProtocolKind = .ssh
    @Published var createName = ""
    @Published var createHost = ""
    @Published var createPort = "22"
    @Published var createGroup = ""
    @Published var createUsername = ""
    @Published var createAuth: AuthMethod = .password
    @Published var createPassword = ""
    @Published var createKeyPath = ""
    @Published var toolboxSheet = false
    @Published var quickCommandSheet = false
    @Published var shortcutsSheet = false
    @Published var aboutSheet = false
    @Published var sidebarVisible = true
    // 全功能面板
    @Published var sshKeySheet = false
    @Published var highlightSheet = false
    @Published var keyMapSheet = false
    @Published var themePaletteSheet = false
    @Published var macroSheet = false
    @Published var monitorSheet = false
    @Published var recordingSheet = false
    @Published var connectionSettingsSheet = false
    /// 已锁定的会话（暂停屏幕更新）
    @Published var lockedTabIDs: Set<UUID> = []
    /// 当前活动终端的操作控制器（供菜单/命令驱动）
    @Published var activeController: TerminalController?
}

/// 主窗口：工具栏 + 会话侧栏 + 标签工作区 + 状态栏，全程液态玻璃材质。
/// 融合 Xshell 的会话管理/隧道/日志与 MobaXterm 的多标签/SFTP/批量执行能力。
struct MainWindowView: View {
    @StateObject var store: SessionStore
    @StateObject var connections: ConnectionManager
    @StateObject private var ui = MainWindowState()
    @StateObject private var workspace = WorkspaceState()

    var body: some View {
        ZStack {
            // 动态渐变背景：为整窗玻璃面板提供流动的折射底色
            BackdropView()

            VStack(spacing: 0) {
            // 窗口内菜单栏：完整镜像 macOS 系统菜单栏，无需切到屏幕顶部操作
            InAppMenuBarView()

            Divider()

            ToolbarView(connections: connections,
                        currentSession: selectedSession,
                        onConnect: connectCurrent,
                        onDisconnect: disconnectCurrent,
                        onEdit: editCurrent,
                        onBatch: { ui.batchSheet = true },
                        onSettings: { ui.settingsSheet = true },
                        onNew: { ui.createSheet = true },
                        onToolbox: { ui.toolboxSheet = true },
                        onSplit: { withAnimation { workspace.isSplit.toggle() } },
                        onQuickCommand: { ui.quickCommandSheet = true })

            QuickConnectBar(onQuickConnect: quickConnect, onImport: importSessions)

            Divider()

            HStack(spacing: 0) {
                if ui.sidebarVisible {
                    SessionSidebar(store: store, connections: connections,
                                   onOpenSession: openSession,
                                   onConnect: connectSession,
                                   onEdit: { ui.editSheetSession = $0 },
                                   onDelete: { store.remove(id: $0.id) },
                                   onRename: { ui.renameSession = $0 },
                                   onDuplicate: duplicateSession,
                                   onNewSession: { ui.createSheet = true },
                                   onNewGroup: { ui.newGroupDialog = true },
                                   onImport: importSessions,
                                   onExport: exportSessions,
                                   onConnectGroup: connectGroup,
                                   onDisconnectGroup: disconnectGroup)
                    .frame(width: 260)

                    Divider()
                }

                VStack(spacing: 0) {
                    tabBar
                    Divider()
                    TabWorkspaceView(store: store, connections: connections,
                                     workspace: workspace,
                                     activeController: $ui.activeController,
                                     tabs: ui.tabs, selectedID: ui.selectedTabID,
                                     onCloseTab: closeTab,
                                     onNewSession: { ui.createSheet = true },
                                     onLocalTerminal: openLocalTerminal,
                                     onToolbox: { ui.toolboxSheet = true },
                                     onImport: importSessions,
                                     onOpenClipboard: { ui.toolboxSheet = true },
                                     onThemePanel: { ui.themePaletteSheet = true },
                                     onHighlightPanel: { ui.highlightSheet = true },
                                     onKeyMapPanel: { ui.keyMapSheet = true },
                                     onSendToAll: sendToAllSessions)
                }
                .frame(minWidth: 0)
            }

            Divider()

            StatusBarView(connections: connections, store: store, currentSession: selectedSession)
            }
        }
        .frame(minWidth: 980, minHeight: 640)
        // 透明窗口底色，让动态渐变背景透出，玻璃面板才有折射质感
        .background(Color.clear)
        .preferredColorScheme(.dark)
        // 设置变更时实时驱动主题
        .onAppear { AppTheme.apply(settings: store.settings) }
        .onChange(of: store.settings.themeAccent) { _, _ in AppTheme.apply(settings: store.settings) }
        .onChange(of: store.settings.glassStyle) { _, _ in AppTheme.apply(settings: store.settings) }
        // 同步状态给菜单层（动态启用/禁用）
        .onChange(of: selectedSession?.id) { _, _ in syncBridge() }
        .onChange(of: connections.states) { _, _ in syncBridge() }
        .onChange(of: ui.sidebarVisible) { _, _ in syncBridge() }
        .onChange(of: workspace.isSplit) { _, _ in syncBridge() }
        .onAppear { syncBridge() }
        // 接收菜单栏命令
        .onReceive(NotificationCenter.default.publisher(for: PMCommand.notification)) { note in
            guard let action = note.userInfo?[PMCommand.actionKey] as? String else { return }
            handle(command: action)
        }
        // 弹窗
        .sheet(item: $ui.editSheetSession) { session in
            SessionEditorSheet(session: session, store: store) { updated in
                store.update(updated)
                if let idx = ui.tabs.firstIndex(where: { $0.id == updated.id }) {
                    ui.tabs[idx].session = updated
                }
            }
        }
        .sheet(isPresented: $ui.batchSheet) {
            BatchExecView(store: store, connections: connections)
        }
        .sheet(isPresented: $ui.settingsSheet) {
            SettingsView(store: store)
        }
        .sheet(isPresented: $ui.createSheet) {
            createSessionSheet
        }
        .sheet(isPresented: $ui.toolboxSheet) {
            ToolboxView(store: store, onSend: sendToCurrent)
        }
        .sheet(isPresented: $ui.quickCommandSheet) {
            QuickCommandSheet(store: store, onSend: sendToCurrent)
        }
        .sheet(isPresented: $ui.shortcutsSheet) {
            ShortcutsHelpView()
        }
        .sheet(isPresented: $ui.aboutSheet) {
            AboutView()
        }
        .sheet(isPresented: $ui.sshKeySheet) {
            SSHKeyManagerView(store: store)
        }
        .sheet(isPresented: $ui.highlightSheet) {
            HighlightRulesView(store: store)
        }
        .sheet(isPresented: $ui.keyMapSheet) {
            KeyMappingView(store: store)
        }
        .sheet(isPresented: $ui.themePaletteSheet) {
            ThemePaletteView(store: store)
        }
        .sheet(isPresented: $ui.macroSheet) {
            MacroManagerView(store: store, onRun: sendToCurrent)
        }
        .sheet(isPresented: $ui.monitorSheet) {
            SystemMonitorView()
        }
        .sheet(isPresented: $ui.recordingSheet) {
            RecordingManagerView(store: store)
        }
        .sheet(isPresented: $ui.connectionSettingsSheet) {
            ConnectionSettingsView(store: store)
        }
        .alert("新建分组", isPresented: $ui.newGroupDialog) {
            TextField("分组路径（可多级，用 / 分隔）", text: $ui.newGroupName)
            Button("创建") {
                let name = ui.newGroupName.trimmingCharacters(in: .whitespaces)
                guard !name.isEmpty else { return }
                if store.allGroupPaths().contains(name) { return }
                ui.newGroupName = ""
            }
            Button("取消", role: .cancel) { }
        } message: {
            Text("分组用于在侧栏中归类管理会话")
        }
        .alert("重命名会话", isPresented: Binding(
            get: { ui.renameSession != nil },
            set: { if !$0 { ui.renameSession = nil } }
        )) {
            TextField("新名称", text: Binding(
                get: { ui.renameSession?.name ?? "" },
                set: { if let s = ui.renameSession { store.renameSession(id: s.id, newName: $0) } }
            ))
            Button("确定", role: .cancel) { }
        } message: {
            Text("为会话设置新名称")
        }
    }

    // MARK: - 标签栏

    private var tabBar: some View {
        HStack(spacing: 2) {
            ForEach(ui.tabs) { tab in
                tabChip(tab)
            }
            Spacer(minLength: 4)
            // Xshell 常驻「+」新建标签
            Button { ui.createSheet = true } label: {
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .semibold))
                    .frame(width: 22, height: 20)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .help("新建会话标签")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(minHeight: 34)
        .background(.ultraThinMaterial)
    }

    /// 单个页签：激活态蓝色高亮 + 白字，非激活灰底
    private func tabChip(_ tab: WorkspaceTab) -> some View {
        let active = tab.id == ui.selectedTabID
        return HStack(spacing: 6) {
            Image(systemName: tab.kind == .sftp ? "folder" : "terminal")
                .font(.system(size: 11))
            Text(tab.title)
                .font(.system(size: 11, weight: active ? .semibold : .regular))
                .lineLimit(1)
            Button {
                closeTab(tab.id)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .semibold))
            }
            .buttonStyle(.plain)
            .opacity(active ? 0.9 : 0.5)
            .help("关闭标签")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .foregroundStyle(active ? Color.white : Color.primary.opacity(0.7))
        .background(
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(active ? AppTheme.accentProminent : Color.white.opacity(0.06))
        )
        .contentShape(Rectangle())
        .onTapGesture { ui.selectedTabID = tab.id }
    }

    // MARK: - 菜单命令处理

    private func syncBridge() {
        let s = selectedSession
        AppStateBridge.shared.update(session: s,
                                     connected: s.map { connections.isConnected($0.id) } ?? false,
                                     hasTabs: !ui.tabs.isEmpty,
                                     split: workspace.isSplit,
                                     sidebar: ui.sidebarVisible)
    }

    private func handle(command: String) {
        switch command {
        case PMCommand.newSession: ui.createSheet = true
        case PMCommand.localTerminal: openLocalTerminal()
        case PMCommand.newGroup: ui.newGroupDialog = true
        case PMCommand.importSessions: importSessions()
        case PMCommand.exportSessions: exportSessions()
        case PMCommand.closeWindow:
            if let id = ui.selectedTabID { closeTab(id) }

        case PMCommand.connect: connectCurrent()
        case PMCommand.disconnect: disconnectCurrent()
        case PMCommand.reconnect:
            disconnectCurrent()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self.connectCurrent() }
        case PMCommand.sessionProperties: editCurrent()
        case PMCommand.openSFTP:
            if let s = selectedSession { openSFTPTab(s) }
        case PMCommand.duplicateSession:
            if let s = selectedSession { duplicateSession(s) }
        case PMCommand.renameSession:
            if let s = selectedSession { ui.renameSession = s }
        case PMCommand.deleteSession:
            if let s = selectedSession { store.remove(id: s.id) }
        case PMCommand.connectAll:
            for s in store.sessions where s.protocolKind == .ssh || s.protocolKind == .telnet {
                connectSession(s)
            }
        case PMCommand.disconnectAll:
            for s in store.sessions { connections.disconnect(id: s.id) }

        case PMCommand.toggleSidebar:
            withAnimation { ui.sidebarVisible.toggle() }
        case PMCommand.splitHorizontal:
            workspace.splitHorizontal = true
            if !workspace.isSplit { withAnimation { workspace.isSplit = true } }
        case PMCommand.splitVertical:
            workspace.splitHorizontal = false
            if !workspace.isSplit { withAnimation { workspace.isSplit = true } }
        case PMCommand.toggleSplit:
            withAnimation { workspace.isSplit.toggle() }
        case PMCommand.zoomIn: ui.activeController?.setFontSize(increase: true)
        case PMCommand.zoomOut: ui.activeController?.setFontSize(increase: false)
        case PMCommand.resetZoom: ui.activeController?.setFontSize(to: 13)

        case PMCommand.toggleFullscreen:
            NSApp.keyWindow?.toggleFullScreen(nil)

        case PMCommand.find: ui.activeController?.searchBarVisible = true
        case PMCommand.clearScreen: ui.activeController?.clearScreen()
        case PMCommand.copyTerminal: ui.activeController?.copy()
        case PMCommand.pasteTerminal: ui.activeController?.paste()
        case PMCommand.selectAllTerminal: ui.activeController?.selectAll()

        case PMCommand.batch: ui.batchSheet = true
        case PMCommand.toolbox: ui.toolboxSheet = true
        case PMCommand.quickCommand: ui.quickCommandSheet = true

        case PMCommand.shortcuts: ui.shortcutsSheet = true
        case PMCommand.about: ui.aboutSheet = true
        case PMCommand.settings: ui.settingsSheet = true

        // 全功能面板
        case PMCommand.sshKeyManager: ui.sshKeySheet = true
        case PMCommand.highlightRules: ui.highlightSheet = true
        case PMCommand.keyMapping: ui.keyMapSheet = true
        case PMCommand.colorScheme: ui.themePaletteSheet = true
        case PMCommand.macros: ui.macroSheet = true
        case PMCommand.systemMonitor: ui.monitorSheet = true
        case PMCommand.recordingManager: ui.recordingSheet = true
        case PMCommand.encodingMenu: ui.connectionSettingsSheet = true
        case PMCommand.sendBreak: ui.activeController?.sendBreak()
        case PMCommand.resetTerminal: ui.activeController?.resetTerminal()
        case PMCommand.reconnectAll:
            for s in store.sessions where s.protocolKind == .ssh || s.protocolKind == .telnet {
                connections.disconnect(id: s.id)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                for s in store.sessions where s.protocolKind == .ssh || s.protocolKind == .telnet {
                    self.connections.connect(s)
                }
            }
        case PMCommand.clearAll:
            for tab in ui.tabs { _ = tab }
            ui.activeController?.resetTerminal()
        case PMCommand.lockSession:
            lockCurrentSession()
        default: break
        }
    }

    // MARK: - 会话操作

    private var selectedSession: Session? {
        guard let id = ui.selectedTabID else { return nil }
        return ui.tabs.first { $0.id == id }?.session
    }

    private func openSession(_ session: Session) {
        if let existing = ui.tabs.first(where: { $0.id == session.id }) {
            ui.selectedTabID = existing.id
            return
        }
        let kind: WorkspaceTab.Kind = session.protocolKind == .sftp ? .sftp : .terminal
        ui.tabs.append(WorkspaceTab(id: session.id, session: session, kind: kind))
        ui.selectedTabID = session.id
    }

    private func openSFTPTab(_ session: Session) {
        if let existing = ui.tabs.first(where: { $0.id == session.id && $0.kind == .sftp }) {
            ui.selectedTabID = existing.id
            return
        }
        ui.tabs.append(WorkspaceTab(id: session.id, session: session, kind: .sftp))
        ui.selectedTabID = session.id
    }

    private func closeTab(_ id: UUID) {
        if ui.tabs.count <= 1 { return }
        connections.setState(.closed, for: id)
        let idx = ui.tabs.firstIndex(where: { $0.id == id })
        ui.tabs.remove(at: idx!)
        if ui.selectedTabID == id {
            ui.selectedTabID = ui.tabs.isEmpty ? nil : ui.tabs[max(0, idx! - 1)].id
        }
    }

    private func connectSession(_ session: Session) {
        openSession(session)
        if session.protocolKind == .ssh || session.protocolKind == .telnet {
            connections.connect(session)
        }
    }

    /// 连接指定分组（含子分组）下的所有网络会话
    private func connectGroup(_ path: String) {
        let members = store.sessions.filter {
            ($0.groupPath == path || $0.groupPath.hasPrefix(path + "/")) &&
            ($0.protocolKind == .ssh || $0.protocolKind == .telnet)
        }
        for s in members { connectSession(s) }
    }

    private func disconnectGroup(_ path: String) {
        let members = store.sessions.filter {
            $0.groupPath == path || $0.groupPath.hasPrefix(path + "/")
        }
        for s in members { connections.disconnect(id: s.id) }
    }

    private func connectCurrent() {
        guard let session = selectedSession else { return }
        if connections.isConnected(session.id) {
            connections.disconnect(id: session.id)
        } else {
            connectSession(session)
        }
    }

    private func disconnectCurrent() {
        guard let session = selectedSession else { return }
        connections.disconnect(id: session.id)
    }

    private func editCurrent() {
        guard let session = selectedSession else { return }
        ui.editSheetSession = session
    }

    private func duplicateSession(_ session: Session) {
        let copy = Session(
            id: UUID(),
            name: store.suggestedName(protocolKind: session.protocolKind, host: session.host),
            protocolKind: session.protocolKind,
            host: session.host,
            port: session.port,
            username: session.username,
            password: session.password,
            authMethod: session.authMethod,
            privateKeyPath: session.privateKeyPath,
            passphrase: session.passphrase,
            useAgent: session.useAgent,
            hostKeyPolicy: session.hostKeyPolicy,
            connectTimeout: session.connectTimeout,
            groupPath: session.groupPath,
            fontSize: session.fontSize,
            colorScheme: session.colorScheme,
            workingDirectory: session.workingDirectory,
            envVars: session.envVars,
            x11Forward: session.x11Forward,
            forwards: session.forwards,
            recordLog: session.recordLog,
            comment: session.comment,
            sortIndex: session.sortIndex + 1
        )
        store.add(copy)
    }

    /// 快速连接栏：按输入的协议/地址/端口临时建会话并连接
    private func quickConnect(host: String, port: Int, protocolKind: SessionProtocolKind) {
        let session = Session(
            name: host,
            protocolKind: protocolKind,
            host: host,
            port: port,
            username: "",
            fontSize: store.settings.defaultFontSize,
            colorScheme: store.settings.defaultColorScheme
        )
        connectSession(session)
    }

    /// 打开本地终端标签（欢迎页快捷入口）
    private func openLocalTerminal() {
        let local = Session(name: "本地终端", protocolKind: .local,
                            fontSize: store.settings.defaultFontSize,
                            colorScheme: store.settings.defaultColorScheme)
        openSession(local)
    }

    /// 向当前终端会话发送文本（快捷命令 / 工具箱）
    private func sendToCurrent(_ text: String) {
        ui.quickCommandSheet = false
        ui.toolboxSheet = false
        ui.macroSheet = false
        guard let session = selectedSession else { return }
        connections.sendInput(Data(text.utf8), to: session.id)
        ui.activeController?.sendText(text)
    }

    /// 发送输入到所有已连接的会话（Xshell「发送输入到所有会话」）
    private func sendToAllSessions() {
        guard let text = ui.activeController?.selectedText(), !text.isEmpty else {
            // 没有选区时通过剪贴板内容
            let clip = NSPasteboard.general.string(forType: .string) ?? ""
            guard !clip.isEmpty else { return }
            sendToAll(text: clip)
            return
        }
        sendToAll(text: text)
    }

    private func sendToAll(text: String) {
        for tab in ui.tabs where connections.isConnected(tab.id) {
            connections.sendInput(Data(text.utf8), to: tab.id)
        }
    }

    /// 锁定当前会话（Xshell「锁定会话」，暂停屏幕更新）
    private func lockCurrentSession() {
        guard let id = ui.selectedTabID else { return }
        if ui.lockedTabIDs.contains(id) { ui.lockedTabIDs.remove(id) }
        else { ui.lockedTabIDs.insert(id) }
    }

    // MARK: - 新建会话

    private var createSessionSheet: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                IconBadge(systemImage: "plus.rectangle.on.rectangle", size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text("新建会话").font(.title3.weight(.semibold))
                    Text("创建一个连接配置").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.bottom, 14)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    // 常规
                    VStack(alignment: .leading, spacing: 8) {
                        SectionCaption(icon: "gearshape", title: "常规")
                        HStack {
                            Text("协议").frame(width: 76, alignment: .leading)
                            Picker("", selection: $ui.createProtocol) {
                                ForEach(SessionProtocolKind.allCases, id: \.self) {
                                    Text($0.displayName).tag($0)
                                }
                            }
                            .labelsHidden()
                        }
                        FieldRow(title: "会话名称", text: $ui.createName, placeholder: "留空自动生成")
                        FieldRow(title: "分组路径", text: $ui.createGroup, placeholder: "如 生产环境/核心设备")
                    }
                    .padding(12)
                    .glassPanel(cornerRadius: AppTheme.controlRadius)

                    // 连接
                    if ui.createProtocol.needsHost {
                        VStack(alignment: .leading, spacing: 8) {
                            SectionCaption(icon: "network", title: "连接")
                            FieldRow(title: "主机地址", text: $ui.createHost, placeholder: "IP 或域名")
                            HStack {
                                Text("端口").frame(width: 76, alignment: .leading)
                                TextField("端口", text: $ui.createPort)
                                    .textFieldStyle(.roundedBorder)
                            }
                            FieldRow(title: "用户名", text: $ui.createUsername, placeholder: "登录用户名")
                        }
                        .padding(12)
                        .glassPanel(cornerRadius: AppTheme.controlRadius)

                        // 认证
                        VStack(alignment: .leading, spacing: 8) {
                            SectionCaption(icon: "key", title: "认证")
                            HStack {
                                Text("方式").frame(width: 76, alignment: .leading)
                                Picker("", selection: $ui.createAuth) {
                                    ForEach(AuthMethod.allCases, id: \.self) {
                                        Text($0.displayName).tag($0)
                                    }
                                }
                                .labelsHidden()
                            }
                            if ui.createAuth == .password {
                                FieldRow(title: "密码", text: $ui.createPassword, placeholder: "留空则连接时提示", secure: true)
                            } else if ui.createAuth == .publicKey {
                                FieldRow(title: "私钥路径", text: $ui.createKeyPath, placeholder: "~/.ssh/id_rsa")
                            }
                        }
                        .padding(12)
                        .glassPanel(cornerRadius: AppTheme.controlRadius)
                    }
                }
            }
            .frame(minHeight: 300)

            HStack {
                Button("取消") { ui.createSheet = false }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("创建") { createSession() }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(ProminentGlassButton())
                    .disabled(ui.createName.trimmingCharacters(in: .whitespaces).isEmpty &&
                              ui.createHost.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(.top, 14)
        }
        .padding(20)
        .frame(width: 480, height: 540)
    }

    private func createSession() {
        let port = Int(ui.createPort) ?? 22
        let session = Session(
            name: ui.createName.trimmingCharacters(in: .whitespaces).isEmpty
                ? store.suggestedName(protocolKind: ui.createProtocol, host: ui.createHost)
                : ui.createName.trimmingCharacters(in: .whitespaces),
            protocolKind: ui.createProtocol,
            host: ui.createHost.trimmingCharacters(in: .whitespaces),
            port: port,
            username: ui.createUsername.trimmingCharacters(in: .whitespaces),
            password: ui.createPassword,
            authMethod: ui.createAuth,
            privateKeyPath: ui.createKeyPath.isEmpty ? nil : ui.createKeyPath,
            groupPath: ui.createGroup.trimmingCharacters(in: .whitespaces),
            fontSize: store.settings.defaultFontSize,
            colorScheme: store.settings.defaultColorScheme
        )
        store.add(session)
        ui.createName = ""; ui.createHost = ""; ui.createPort = "22"; ui.createGroup = ""
        ui.createUsername = ""; ui.createPassword = ""; ui.createKeyPath = ""
        ui.createSheet = false
        openSession(session)
    }

    // MARK: - 导入导出

    private func importSessions() {
        let panel = NSOpenPanel()
        panel.title = "导入会话"
        panel.allowsMultipleSelection = false
        let xshType = UTType("com.netsh.xshell.session") ?? UTType.item
        let msessionType = UTType("org.mobatek.msession") ?? UTType.item
        panel.allowedContentTypes = [xshType, msessionType, .json, .item]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let imported: [Session]
            let ext = url.pathExtension.lowercased()
            switch ext {
            case "xsh": imported = try SessionImportExport.importXshell(from: url)
            case "msession": imported = try SessionImportExport.importMobaXterm(from: url)
            case "json": imported = try SessionImportExport.importJSON(from: url)
            default:
                // 内容嗅探
                if let data = try? Data(contentsOf: url),
                   data.prefix(2).map({ String(format: "%02x", $0) }).joined() == "3c3f" {
                    imported = try SessionImportExport.importXshell(from: url)
                } else {
                    imported = try SessionImportExport.importJSON(from: url)
                }
            }
            for session in imported {
                store.add(session)
            }
        } catch {
            // 导入失败提示走状态栏（简化处理）
            print("[PortMaster] 导入失败: \(error)")
        }
    }

    private func exportSessions() {
        guard !store.sessions.isEmpty else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "sessions.json"
        panel.allowedContentTypes = [.json, .text, .item]
        panel.allowedFileTypes = ["json", "xsh", "msession"]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let ext = url.pathExtension.lowercased()
            switch ext {
            case "xsh": try SessionImportExport.exportXshell(sessions: store.sessions, to: url)
            case "msession": try SessionImportExport.exportMobaXterm(sessions: store.sessions, to: url)
            default: try SessionImportExport.exportJSON(sessions: store.sessions, to: url)
            }
        } catch {
            print("[PortMaster] 导出失败: \(error)")
        }
    }
}

/// 表单分区标题
private struct SectionCaption: View {
    let icon: String
    let title: String
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon).foregroundStyle(AppTheme.accent).font(.caption)
            Text(title).font(.subheadline.weight(.semibold))
            Spacer()
        }
        .padding(.bottom, 2)
    }
}

/// 表单标签 + 输入框
private struct FieldRow: View {
    let title: String
    @Binding var text: String
    var placeholder: String = ""
    var secure: Bool = false

    var body: some View {
        HStack {
            Text(title).frame(width: 76, alignment: .leading).font(.callout)
            if secure {
                SecureField(placeholder, text: $text).textFieldStyle(.roundedBorder)
            } else {
                TextField(placeholder, text: $text).textFieldStyle(.roundedBorder)
            }
        }
    }
}
