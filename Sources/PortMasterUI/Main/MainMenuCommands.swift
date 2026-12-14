import SwiftUI
import AppKit
import PortMasterCore

/// 完整 macOS 菜单栏：文件 / 会话 / 视图 / 终端 / 工具 / 帮助。
/// 对照 Xshell 与 MobaXterm 的菜单结构，动作经 PMCommand 通知投递给主窗口。
struct MainMenuCommands: Commands {
    @ObservedObject private var bridge = AppStateBridge.shared

    var body: some Commands {
        // 文件
        CommandGroup(replacing: .newItem) {
            Button("新建会话…") { PMCommand.post(PMCommand.newSession) }
                .keyboardShortcut("n", modifiers: .command)
            Button("新建本地终端") { PMCommand.post(PMCommand.localTerminal) }
                .keyboardShortcut("t", modifiers: .command)
            Button("新建分组…") { PMCommand.post(PMCommand.newGroup) }
            Divider()
            Button("导入会话…") { PMCommand.post(PMCommand.importSessions) }
                .keyboardShortcut("i", modifiers: [.command, .shift])
            Button("导出会话…") { PMCommand.post(PMCommand.exportSessions) }
                .keyboardShortcut("e", modifiers: [.command, .shift])
            Divider()
            Button("关闭窗口") { PMCommand.post(PMCommand.closeWindow) }
                .keyboardShortcut("w", modifiers: .command)
                .disabled(!bridge.hasTabs)
        }

        // 会话
        CommandMenu("会话") {
            Button(bridge.isConnected ? "断开连接" : "连接") {
                PMCommand.post(bridge.isConnected ? PMCommand.disconnect : PMCommand.connect)
            }
            .keyboardShortcut("r", modifiers: [.command, .shift])
            .disabled(!bridge.hasCurrentSession)

            Button("重新连接") { PMCommand.post(PMCommand.reconnect) }
                .disabled(!bridge.hasCurrentSession)

            Divider()

            Button("会话属性…") { PMCommand.post(PMCommand.sessionProperties) }
                .keyboardShortcut("i", modifiers: [.command, .option])
                .disabled(!bridge.hasCurrentSession)

            Button("在新标签打开 SFTP") { PMCommand.post(PMCommand.openSFTP) }
                .disabled(!bridge.selectedIsSSH)

            Divider()

            Button("复制会话") { PMCommand.post(PMCommand.duplicateSession) }
                .disabled(!bridge.hasCurrentSession)
            Button("重命名会话…") { PMCommand.post(PMCommand.renameSession) }
                .disabled(!bridge.hasCurrentSession)
            Button("删除会话") { PMCommand.post(PMCommand.deleteSession) }
                .disabled(!bridge.hasCurrentSession)

            Divider()

            Button("连接所有会话") { PMCommand.post(PMCommand.connectAll) }
            Button("断开所有会话") { PMCommand.post(PMCommand.disconnectAll) }
        }

        // 视图
        CommandMenu("视图") {
            Button(bridge.sidebarVisible ? "隐藏会话侧栏" : "显示会话侧栏") {
                PMCommand.post(PMCommand.toggleSidebar)
            }
            .keyboardShortcut("b", modifiers: [.command, .option])

            Divider()

            Button("左右分屏") { PMCommand.post(PMCommand.splitHorizontal) }
                .keyboardShortcut("d", modifiers: [.command, .option])
            Button("上下分屏") { PMCommand.post(PMCommand.splitVertical) }
            Button(bridge.splitEnabled ? "退出分屏" : "切换分屏") {
                PMCommand.post(PMCommand.toggleSplit)
            }

            Divider()

            Button("放大字体") { PMCommand.post(PMCommand.zoomIn) }
                .keyboardShortcut("+", modifiers: .command)
            Button("缩小字体") { PMCommand.post(PMCommand.zoomOut) }
                .keyboardShortcut("-", modifiers: .command)
            Button("重置字体") { PMCommand.post(PMCommand.resetZoom) }
                .keyboardShortcut("0", modifiers: .command)

            Divider()

            Button("进入全屏") { PMCommand.post(PMCommand.toggleFullscreen) }
                .keyboardShortcut("f", modifiers: [.command, .control])
        }

        // 终端
        CommandMenu("终端") {
            Button("查找…") { PMCommand.post(PMCommand.find) }
                .keyboardShortcut("f", modifiers: .command)
                .disabled(!bridge.hasTabs)
            Divider()
            Button("复制") { PMCommand.post(PMCommand.copyTerminal) }
                .keyboardShortcut("c", modifiers: .command)
                .disabled(!bridge.hasTabs)
            Button("粘贴") { PMCommand.post(PMCommand.pasteTerminal) }
                .keyboardShortcut("v", modifiers: .command)
                .disabled(!bridge.hasTabs)
            Button("全选") { PMCommand.post(PMCommand.selectAllTerminal) }
                .keyboardShortcut("a", modifiers: .command)
                .disabled(!bridge.hasTabs)
            Divider()
            Button("清屏") { PMCommand.post(PMCommand.clearScreen) }
                .keyboardShortcut("l", modifiers: .command)
                .disabled(!bridge.hasTabs)
        }

        // 工具
        CommandMenu("工具") {
            Button("批量执行…") { PMCommand.post(PMCommand.batch) }
                .keyboardShortcut("m", modifiers: [.command, .shift])
            Button("运维工具箱…") { PMCommand.post(PMCommand.toolbox) }
                .keyboardShortcut("k", modifiers: [.command, .shift])
            Button("快捷命令…") { PMCommand.post(PMCommand.quickCommand) }
                .keyboardShortcut("q", modifiers: [.command, .shift])
            Button("宏…") { PMCommand.post(PMCommand.macros) }
            Button("系统监控…") { PMCommand.post(PMCommand.systemMonitor) }
            Button("会话录制管理…") { PMCommand.post(PMCommand.recordingManager) }

            Divider()

            Button("用户密钥管理…") { PMCommand.post(PMCommand.sshKeyManager) }
            Button("按键映射…") { PMCommand.post(PMCommand.keyMapping) }
            Button("编码与代理…") { PMCommand.post(PMCommand.encodingMenu) }

            Divider()

            Button("发送 Break") { PMCommand.post(PMCommand.sendBreak) }
            Button("重置终端") { PMCommand.post(PMCommand.resetTerminal) }
            Button("锁定/解锁会话") { PMCommand.post(PMCommand.lockSession) }
        }

        // 终端外观（Xshell「配色方案」/「文本高亮集」）
        CommandMenu("外观") {
            Button("配色方案…") { PMCommand.post(PMCommand.colorScheme) }
            Button("文本高亮集…") { PMCommand.post(PMCommand.highlightRules) }
            Divider()
            Button("放大字体") { PMCommand.post(PMCommand.zoomIn) }
                .keyboardShortcut("+", modifiers: .command)
            Button("缩小字体") { PMCommand.post(PMCommand.zoomOut) }
                .keyboardShortcut("-", modifiers: .command)
            Button("重置字体") { PMCommand.post(PMCommand.resetZoom) }
                .keyboardShortcut("0", modifiers: .command)
        }

        // 帮助（替换默认，加入快捷键速查与关于）
        CommandGroup(replacing: .help) {
            Button("快捷键速查") { PMCommand.post(PMCommand.shortcuts) }
            Button("关于 PortMaster") { PMCommand.post(PMCommand.about) }
        }

        // 设置（放到应用菜单）
        CommandGroup(after: .appInfo) {
            Button("设置…") { PMCommand.post(PMCommand.settings) }
                .keyboardShortcut(",", modifiers: .command)
        }
    }
}
