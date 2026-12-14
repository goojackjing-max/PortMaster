import SwiftUI
import AppKit
import PortMasterCore

/// 终端查找栏（Cmd+F）：支持大小写 / 全字 / 正则，上一个 / 下一个 / 匹配计数。
struct TerminalFindBar: View {
    @ObservedObject var controller: TerminalController

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(AppTheme.accent)
            TextField("查找…", text: $controller.searchText)
                .textFieldStyle(.plain)
                .frame(minWidth: 140)
                .onSubmit { _ = controller.findNext() }
                .onChange(of: controller.searchText) { _, _ in
                    controller.updateMatchSummary()
                }

            Toggle("Aa", isOn: $controller.caseSensitive)
                .toggleStyle(.button).font(.caption2)
                .help("区分大小写")
            Toggle("Ab|", isOn: $controller.wholeWord)
                .toggleStyle(.button).font(.caption2)
                .help("全字匹配")
            Toggle(".*", isOn: $controller.useRegex)
                .toggleStyle(.button).font(.caption2)
                .help("正则表达式")

            Text(controller.matchTotal == 0
                 ? (controller.searchText.isEmpty ? "" : "无结果")
                 : "\(controller.matchIndex + 1)/\(controller.matchTotal)")
                .font(.caption).monospacedDigit().foregroundStyle(.secondary)
                .frame(minWidth: 46)

            Button { _ = controller.findPrevious() } label: {
                Image(systemName: "chevron.up")
            }.buttonStyle(GlassButton()).help("上一个 (⇧⌘G)")

            Button { _ = controller.findNext() } label: {
                Image(systemName: "chevron.down")
            }.buttonStyle(GlassButton()).help("下一个 (⌘G)")

            Button { controller.closeSearch() } label: {
                Image(systemName: "xmark")
            }.buttonStyle(GlassButton()).help("关闭 (Esc)")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .glassBar(cornerRadius: AppTheme.controlRadius)
        .padding(.horizontal, 10)
        .padding(.top, 8)
    }
}

// MARK: - Xshell 完整终端右键菜单

/// 右键菜单动作上下文：把需要外部协同的动作（会话连接、打开面板等）以闭包注入。
struct TerminalMenuContext {
    var isConnected: Bool = false
    var hasSession: Bool = false
    var remoteHost: String = ""
    var localAddress: String = ""
    var onDisconnect: () -> Void = {}
    var onReconnect: () -> Void = {}
    var onFind: () -> Void = {}
    var onZoomIn: () -> Void = {}
    var onZoomOut: () -> Void = {}
    var onThemePanel: () -> Void = {}
    var onSFTP: () -> Void = {}
    var onZModemUpload: () -> Void = {}
    var onZModemDownload: () -> Void = {}
    var onOpenClipboard: () -> Void = {}
    var onHighlightPanel: () -> Void = {}
    var onKeyMapPanel: () -> Void = {}
    var onSendToAll: () -> Void = {}
    var onSearchWeb: (String) -> Void = { _ in }
}

/// Xshell 终端右键菜单：传输 / 查看 / 连接 / 编辑 / 选择 / 查找 / 网页 / 发送 / 高级。
/// 逐项对齐 Xshell 8 Build 0122 右键菜单，并加入 MobaXterm 的配色块入口。
struct TerminalContextMenu: View {
    @ObservedObject var controller: TerminalController
    var store: SessionStore
    var context: TerminalMenuContext

    private var selection: String? { controller.selectedText() }

    var body: some View {
        // 传输（Xshell ZMODEM）
        Menu {
            Button("ZMODEM 上传…") { context.onZModemUpload() }
            Button("ZMODEM 下载…") { context.onZModemDownload() }
            Divider()
            Button("SFTP 文件管理…") { context.onSFTP() }
        } label: { Label("传输(T)", systemImage: "arrow.up.arrow.down") }

        // 查看（含配色方案色块子菜单）
        Menu {
            Menu {
                ForEach(TerminalThemeLibrary.all) { theme in
                    Button {
                        store.settings.terminalTheme = theme.id
                        store.save()
                        NotificationCenter.default.post(
                            name: .terminalThemeDidChange, object: theme)
                    } label: {
                        ThemeSwatchRow(theme: theme,
                                       selected: store.settings.terminalTheme == theme.id)
                    }
                }
            } label: { Label("配色方案", systemImage: "paintpalette") }
            Button("配色方案面板…") { context.onThemePanel() }
            Divider()
            Button("放大字体") { context.onZoomIn() }
            Button("缩小字体") { context.onZoomOut() }
            Button("重置字体 (⌘0)") { controller.setFontSize(to: 13) }
            Divider()
            Button("文本高亮集…") { context.onHighlightPanel() }
        } label: { Label("查看(D)", systemImage: "eye") }

        Divider()

        // 连接
        Button("断开连接(C)") { context.onDisconnect() }
            .disabled(!context.isConnected)
        Button("重新连接(R)") { context.onReconnect() }
            .disabled(!context.hasSession)

        Divider()

        // 编辑
        Button("复制(C)  ⌘C") { controller.copy() }
        Button("复制为RTT格式(Y)") { controller.copyAsRTT() }
            .disabled(!controller.hasSelection())
        Button("复制文本到编辑器…") { copyToEditor() }
            .disabled(!controller.hasSelection())
        Button("粘贴(P)  ⌘V") { controller.paste() }
        Button("粘贴选内的内容(I)") { pasteSelection() }
            .disabled(!controller.hasSelection())
        Button("粘贴本地地址(L)") { controller.sendText(context.localAddress) }
        Button("粘贴远程地址(R)") { controller.sendText(context.remoteHost) }
            .disabled(context.remoteHost.isEmpty)

        Divider()

        // 选择
        Button("全选(A)  ⌘A") { controller.selectAll() }
        Menu {
            Button("选择屏幕") { controller.selectScreen() }
            Button("选择最近命令输出") { controller.selectCommandOutput() }
            Button("取消选择") { controller.selectNone() }
        } label: { Label("选择屏幕(S)", systemImage: "selection.pin.in.out") }
        Button("查看剪贴板历史…") { context.onOpenClipboard() }

        Divider()

        // 查找与网页
        Button("查找(F)…  ⌘F") { context.onFind() }
        Button("搜索 Baidu") { searchBaidu() }
            .disabled(!controller.hasSelection())
        Menu {
            Button("在百度中搜索") { searchBaidu() }
            Button("在必应中搜索") { searchEngine("https://www.bing.com/search?q=") }
            Button("在 Google 中搜索") { searchEngine("https://www.google.com/search?q=") }
            Divider()
            Button("作为 URL 打开") { openAsURL() }
        } label: { Label("在网页中查看(W)", systemImage: "globe") }
            .disabled(!controller.hasSelection())

        Divider()

        // 发送与控制
        Button("发送 Break(B)") { controller.sendBreak() }
        Button("重置(N)") { controller.resetTerminal() }
        Menu {
            Button("清屏（保留回滚）") { controller.clearScreenOnly() }
            Button("清屏并清除回滚") { controller.clearScrollback(); controller.clearScreenOnly() }
        } label: { Label("清屏(V)", systemImage: "eraser") }
        Menu {
            Button("发送到所有会话") { context.onSendToAll() }
            Button("发送 Ctrl+C") { controller.sendBreak() }
            Button("发送 Ctrl+D (EOF)") { controller.sendEOF() }
        } label: { Label("发送输入到(N)", systemImage: "paperplane") }

        Divider()

        // 高级
        Button("按键映射…") { context.onKeyMapPanel() }
        Button("编码：\(TerminalEncoding(rawValue: store.settings.encoding)?.displayName ?? "UTF-8")") {
            let all = TerminalEncoding.allCases
            let current = all.firstIndex(where: { $0.rawValue == store.settings.encoding }) ?? 0
            store.settings.encoding = all[(current + 1) % all.count].rawValue
            store.save()
        }
        Button("终端设置…") { NotificationCenter.default.post(name: Notification.Name("com.portmaster.command"),
                                                          object: nil, userInfo: ["action": "settings"]) }
    }

    // MARK: - 动作实现

    private func searchBaidu() { searchEngine("https://www.baidu.com/s?wd=") }

    private func searchEngine(_ prefix: String) {
        guard let text = selection, !text.isEmpty else { return }
        let q = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let encoded = q.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: prefix + encoded) else { return }
        NSWorkspace.shared.open(url)
    }

    private func openAsURL() {
        guard let text = selection,
              let url = URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines)) else { return }
        NSWorkspace.shared.open(url)
    }

    private func copyToEditor() {
        guard let text = selection else { return }
        store.copyToPasteboard(text)
        NSWorkspace.shared.open(URL(fileURLWithPath: NSHomeDirectory() + "/Documents"))
    }

    private func pasteSelection() {
        guard let text = selection else { return }
        controller.sendText(text)
    }
}

/// 配色方案色块行：背景色 + 16 色 ANSI 色条 + 选中勾。
private struct ThemeSwatchRow: View {
    let theme: TerminalTheme
    let selected: Bool

    var body: some View {
        HStack(spacing: 8) {
            // 背景 / 前景 / 光标三色小方块
            HStack(spacing: 1) {
                Color(hex: theme.background).frame(width: 12, height: 12)
                Color(hex: theme.foreground).frame(width: 12, height: 12)
                Color(hex: theme.cursor).frame(width: 12, height: 12)
            }
            .overlay(RoundedRectangle(cornerRadius: 2).stroke(.white.opacity(0.2), lineWidth: 0.5))

            // 16 色 ANSI 色块条
            HStack(spacing: 0) {
                ForEach(Array(theme.ansi.prefix(8).enumerated()), id: \.offset) { _, hex in
                    Color(hex: hex).frame(width: 6, height: 10)
                }
            }
            .overlay(RoundedRectangle(cornerRadius: 2).stroke(.white.opacity(0.15), lineWidth: 0.5))

            Text(theme.name).font(.system(size: 12))
            Spacer(minLength: 8)
            if selected { Image(systemName: "checkmark").foregroundStyle(AppTheme.accent) }
        }
    }
}

// MARK: - Color 十六进制便捷构造
extension Color {
    init(hex: String) {
        var value: UInt64 = 0
        var cleaned = hex
        if cleaned.hasPrefix("#") { cleaned = String(cleaned.dropFirst()) }
        Scanner(string: cleaned).scanHexInt64(&value)
        self.init(red: Double((value >> 16) & 0xFF) / 255,
                  green: Double((value >> 8) & 0xFF) / 255,
                  blue: Double(value & 0xFF) / 255)
    }
}
