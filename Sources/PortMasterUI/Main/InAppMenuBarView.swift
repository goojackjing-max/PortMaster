import SwiftUI
import AppKit
import PortMasterCore

/// Xshell 风格窗口内菜单栏：平铺文字、无边框、无箭头、hover 高亮。
/// 动作全部复用 PMCommand 命令总线，与系统菜单共享动态启用状态。
struct InAppMenuBarView: View {
    @ObservedObject private var bridge = AppStateBridge.shared

    var body: some View {
        HStack(spacing: 0) {
            xshellMenu("文件(F)") {
                menuItem("新建会话…", shortcut: "⌘N", symbol: "plus.rectangle") { PMCommand.post(PMCommand.newSession) }
                menuItem("新建本地终端", shortcut: "⌘T", symbol: "terminal") { PMCommand.post(PMCommand.localTerminal) }
                menuItem("新建分组…", symbol: "folder.badge.plus") { PMCommand.post(PMCommand.newGroup) }
                Divider()
                menuItem("打开会话（导入）…", shortcut: "⇧⌘I", symbol: "folder.open") { PMCommand.post(PMCommand.importSessions) }
                menuItem("保存会话（导出）…", shortcut: "⇧⌘E", symbol: "square.and.arrow.down") { PMCommand.post(PMCommand.exportSessions) }
                Divider()
                menuItem("关闭标签页", shortcut: "⌘W", symbol: "xmark.rectangle") { PMCommand.post(PMCommand.closeWindow) }
                    .disabled(!bridge.hasTabs)
                menuItem("关闭窗口", symbol: "macwindow") { NSApp.keyWindow?.close() }
                Divider()
                menuItem("退出 PortMaster", shortcut: "⌘Q", symbol: "power") { NSApp.terminate(nil) }
            }

            xshellMenu("编辑(E)") {
                menuItem("撤销", shortcut: "⌘Z", symbol: "arrow.uturn.backward") {
                    NSApp.sendAction(Selector(("undo:")), to: nil, from: nil)
                }
                menuItem("重做", shortcut: "⇧⌘Z", symbol: "arrow.uturn.forward") {
                    NSApp.sendAction(Selector(("redo:")), to: nil, from: nil)
                }
                Divider()
                menuItem("剪切", shortcut: "⌘X", symbol: "scissors") {
                    NSApp.sendAction(Selector(("cut:")), to: nil, from: nil)
                }
                menuItem("复制", shortcut: "⌘C", symbol: "doc.on.doc") { PMCommand.post(PMCommand.copyTerminal) }
                menuItem("粘贴", shortcut: "⌘V", symbol: "clipboard") { PMCommand.post(PMCommand.pasteTerminal) }
                menuItem("全选", shortcut: "⌘A", symbol: "selection.pin.in.out") { PMCommand.post(PMCommand.selectAllTerminal) }
                Divider()
                menuItem("查找…", shortcut: "⌘F", symbol: "magnifyingglass") { PMCommand.post(PMCommand.find) }
                menuItem("清屏", shortcut: "⌘L", symbol: "eraser") { PMCommand.post(PMCommand.clearScreen) }
            }

            xshellMenu("查看(V)") {
                menuItem(bridge.sidebarVisible ? "隐藏会话侧栏" : "显示会话侧栏",
                         shortcut: "⌥⌘B", symbol: "sidebar.left") { PMCommand.post(PMCommand.toggleSidebar) }
                Divider()
                menuItem("左右分屏", shortcut: "⌥⌘D", symbol: "rectangle.split.2x1") { PMCommand.post(PMCommand.splitHorizontal) }
                menuItem("上下分屏", symbol: "rectangle.split.3x1") { PMCommand.post(PMCommand.splitVertical) }
                menuItem(bridge.splitEnabled ? "退出分屏" : "切换分屏", symbol: "rectangle.on.rectangle") { PMCommand.post(PMCommand.toggleSplit) }
                Divider()
                menuItem("放大字体", shortcut: "⌘+", symbol: "textformat.size.larger") { PMCommand.post(PMCommand.zoomIn) }
                menuItem("缩小字体", shortcut: "⌘-", symbol: "textformat.size.smaller") { PMCommand.post(PMCommand.zoomOut) }
                menuItem("重置字体", shortcut: "⌘0", symbol: "textformat.size") { PMCommand.post(PMCommand.resetZoom) }
                Divider()
                Divider()
                menuItem("配色方案…", symbol: "paintpalette") { PMCommand.post(PMCommand.colorScheme) }
                menuItem("文本高亮集…", symbol: "paintbrush") { PMCommand.post(PMCommand.highlightRules) }
                Divider()
                menuItem("锁定/解锁会话", symbol: "lock") { PMCommand.post(PMCommand.lockSession) }
                menuItem("进入全屏", shortcut: "⌃⌘F", symbol: "arrowrectangle.path.dashed") { PMCommand.post(PMCommand.toggleFullscreen) }
            }

            xshellMenu("工具(T)") {
                menuItem(bridge.isConnected ? "断开连接" : "连接",
                         shortcut: "⇧⌘R",
                         symbol: bridge.isConnected ? "power" : "cable.connector") {
                    PMCommand.post(bridge.isConnected ? PMCommand.disconnect : PMCommand.connect)
                }
                .disabled(!bridge.hasCurrentSession)
                menuItem("重新连接", symbol: "arrow.clockwise") { PMCommand.post(PMCommand.reconnect) }
                    .disabled(!bridge.hasCurrentSession)
                menuItem("会话属性…", shortcut: "⌥⌘I", symbol: "gearshape") { PMCommand.post(PMCommand.sessionProperties) }
                    .disabled(!bridge.hasCurrentSession)
                menuItem("在新标签打开 SFTP", symbol: "folder") { PMCommand.post(PMCommand.openSFTP) }
                    .disabled(!bridge.selectedIsSSH)
                Divider()
                menuItem("复制会话", symbol: "doc.on.doc") { PMCommand.post(PMCommand.duplicateSession) }
                    .disabled(!bridge.hasCurrentSession)
                menuItem("重命名会话…", symbol: "pencil") { PMCommand.post(PMCommand.renameSession) }
                    .disabled(!bridge.hasCurrentSession)
                menuItem("删除会话", symbol: "trash") { PMCommand.post(PMCommand.deleteSession) }
                    .disabled(!bridge.hasCurrentSession)
                Divider()
                menuItem("批量执行…", shortcut: "⇧⌘M", symbol: "square.stack.3d.down.forward") { PMCommand.post(PMCommand.batch) }
                menuItem("运维工具箱…", shortcut: "⇧⌘K", symbol: "wrench.and.screwdriver") { PMCommand.post(PMCommand.toolbox) }
                menuItem("快捷命令…", shortcut: "⇧⌘Q", symbol: "bolt.fill") { PMCommand.post(PMCommand.quickCommand) }
                menuItem("宏…", symbol: "repeat") { PMCommand.post(PMCommand.macros) }
                menuItem("系统监控…", symbol: "chart.xyaxis.line") { PMCommand.post(PMCommand.systemMonitor) }
                menuItem("会话录制管理…", symbol: "doc.text.magnifyingglass") { PMCommand.post(PMCommand.recordingManager) }
                Divider()
                menuItem("用户密钥管理…", symbol: "key.fill") { PMCommand.post(PMCommand.sshKeyManager) }
                menuItem("按键映射…", symbol: "command") { PMCommand.post(PMCommand.keyMapping) }
                menuItem("编码与代理…", symbol: "network") { PMCommand.post(PMCommand.encodingMenu) }
                Divider()
                menuItem("发送 Break", symbol: "bolt") { PMCommand.post(PMCommand.sendBreak) }
                menuItem("重置终端", symbol: "arrow.counterclockwise") { PMCommand.post(PMCommand.resetTerminal) }
                Divider()
                menuItem("连接所有会话", symbol: "bolt.fill") { PMCommand.post(PMCommand.connectAll) }
                menuItem("断开所有会话", symbol: "bolt.slash") { PMCommand.post(PMCommand.disconnectAll) }
                menuItem("重连所有会话", symbol: "arrow.triangle.2.circlepath") { PMCommand.post(PMCommand.reconnectAll) }
            }

            xshellMenu("选项(O)") {
                menuItem("设置…", shortcut: "⌘,", symbol: "gearshape") { PMCommand.post(PMCommand.settings) }
                Divider()
                menuItem("放大字体", shortcut: "⌘+", symbol: "textformat.size.larger") { PMCommand.post(PMCommand.zoomIn) }
                menuItem("缩小字体", shortcut: "⌘-", symbol: "textformat.size.smaller") { PMCommand.post(PMCommand.zoomOut) }
                menuItem("重置字体", shortcut: "⌘0", symbol: "textformat.size") { PMCommand.post(PMCommand.resetZoom) }
                Divider()
                menuItem("显示/隐藏会话侧栏", shortcut: "⌥⌘B", symbol: "sidebar.left") { PMCommand.post(PMCommand.toggleSidebar) }
                menuItem("进入全屏", shortcut: "⌃⌘F", symbol: "arrowrectangle.path.dashed") { PMCommand.post(PMCommand.toggleFullscreen) }
            }

            xshellMenu("窗口(W)") {
                menuItem("最小化", shortcut: "⌘M", symbol: "minus.rectangle") { NSApp.keyWindow?.miniaturize(nil) }
                menuItem("缩放", symbol: "rectangle.arrowtriangle.2.inward") { NSApp.keyWindow?.zoom(nil) }
                menuItem("进入全屏", shortcut: "⌃⌘F", symbol: "arrowrectangle.path.dashed") { PMCommand.post(PMCommand.toggleFullscreen) }
                Divider()
                menuItem("前置全部窗口", symbol: "rectangle.3.group") { NSApp.arrangeInFront(nil) }
                Divider()
                menuItem("设置…", shortcut: "⌘,", symbol: "gearshape") { PMCommand.post(PMCommand.settings) }
            }

            xshellMenu("帮助(H)") {
                menuItem("快捷键速查", symbol: "command") { PMCommand.post(PMCommand.shortcuts) }
                menuItem("关于 PortMaster", symbol: "info.circle") { PMCommand.post(PMCommand.about) }
            }

            Spacer(minLength: 8)

            if !bridge.currentSessionName.isEmpty {
                HStack(spacing: 5) {
                    StatusDot(color: bridge.isConnected ? AppTheme.connected : AppTheme.idle, size: 6)
                    Text(bridge.currentSessionName)
                        .font(.system(size: 10))
                        .lineLimit(1)
                }
                .foregroundStyle(.secondary)
                .padding(.trailing, 6)
            }
        }
        .frame(height: 26)
        .padding(.horizontal, 6)
        .background(.ultraThinMaterial)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(AppTheme.accent.opacity(0.12))
                .frame(height: 0.5)
        }
    }

    // MARK: - 组件

    /// Xshell 风格菜单：纯文字 label + .plain 样式，去掉系统 popup button 的边框与箭头。
    private func xshellMenu<Content: View>(_ title: String,
                                           @ViewBuilder content: () -> Content) -> some View {
        Menu {
            content()
        } label: {
            Text(title)
                .font(.system(size: 12))
                .foregroundStyle(.primary.opacity(0.85))
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func menuItem(_ title: String,
                          shortcut: String = "",
                          symbol: String? = nil,
                          disabled: Bool = false,
                          action: @escaping () -> Void) -> some View {
        XshellMenuItem(title, shortcut: shortcut, symbol: symbol, disabled: disabled, action: action)
    }
}

/// 菜单项：图标 + 标题 + 快捷键提示。
private struct XshellMenuItem: View {
    let title: String
    var shortcut: String = ""
    var symbol: String? = nil
    var disabled: Bool = false
    let action: () -> Void

    init(_ title: String,
         shortcut: String = "",
         symbol: String? = nil,
         disabled: Bool = false,
         action: @escaping () -> Void) {
        self.title = title
        self.shortcut = shortcut
        self.symbol = symbol
        self.disabled = disabled
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let symbol = symbol {
                    Image(systemName: symbol)
                        .frame(width: 15, alignment: .center)
                        .foregroundStyle(.secondary)
                }
                Text(title)
                Spacer(minLength: 18)
                if !shortcut.isEmpty {
                    Text(shortcut)
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .disabled(disabled)
    }
}
