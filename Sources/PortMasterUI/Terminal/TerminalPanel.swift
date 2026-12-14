import SwiftUI
import AppKit
import SwiftTerm
import PortMasterCore
import PortMasterNet

/// 主题变更通知总线：配置面板 / 设置 / 右键三个入口统一广播，
/// 由每个存活的 TerminalController 接收并立即 applyTheme，不依赖 SwiftUI 参数 diff。
extension Notification.Name {
    static let terminalThemeDidChange = Notification.Name("com.portmaster.terminalThemeDidChange")
}

/// 终端操作控制器：持有 TerminalView 弱引用，把菜单/右键/查找栏的动作转发给 SwiftTerm。
/// 用 class + @MainActor，供 SwiftUI 视图共享持有。
@MainActor
final class TerminalController: ObservableObject {
    weak var view: TerminalView?
    nonisolated(unsafe) private var themeObserver: NSObjectProtocol?

    init() {
        // 主题变更时立即作用到本终端，绕开 SwiftUI 对 NSViewRepresentable 参数的 diff 不确定性
        themeObserver = NotificationCenter.default.addObserver(
            forName: .terminalThemeDidChange, object: nil, queue: .main
        ) { [weak self] note in
            guard let theme = note.object as? TerminalTheme else { return }
            Task { @MainActor in self?.applyTheme(theme) }
        }
    }

    deinit {
        if let themeObserver { NotificationCenter.default.removeObserver(themeObserver) }
    }

    /// 当前查找选项
    @Published var searchText = ""
    @Published var caseSensitive = false
    @Published var wholeWord = false
    @Published var useRegex = false
    @Published var matchIndex = 0
    @Published var matchTotal = 0
    @Published var searchBarVisible = false

    func copy() { view?.copy(self) }
    func paste() { view?.paste(self) }
    func selectAll() { view?.selectAll(self) }
    func clearScreen() {
        guard let view else { return }
        view.clearSearch()
        view.feed(text: "\u{1B}[2J\u{1B}[H")
    }

    var options: SearchOptions {
        SearchOptions(caseSensitive: caseSensitive, regex: useRegex, wholeWord: wholeWord)
    }

    func updateMatchSummary() {
        guard let view, !searchText.isEmpty else {
            matchIndex = 0; matchTotal = 0
            return
        }
        let summary = view.searchMatchSummary(searchText, options: options)
        matchIndex = summary.index
        matchTotal = summary.total
    }

    @discardableResult
    func findNext() -> Bool {
        guard let view, !searchText.isEmpty else { return false }
        let found = view.findNext(searchText, options: options, scrollToResult: true)
        updateMatchSummary()
        return found
    }

    @discardableResult
    func findPrevious() -> Bool {
        guard let view, !searchText.isEmpty else { return false }
        let found = view.findPrevious(searchText, options: options, scrollToResult: true)
        updateMatchSummary()
        return found
    }

    func closeSearch() {
        view?.clearSearchHighlights()
        searchBarVisible = false
        searchText = ""
        matchIndex = 0; matchTotal = 0
    }

    /// 当前字号（供菜单缩放）
    @Published var fontSize: CGFloat = 13

    func setFontSize(_ size: CGFloat) {
        fontSize = size
        view?.font = NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
    }

    func setFontSize(to size: CGFloat) { setFontSize(size) }

    func setFontSize(increase: Bool) {
        let step: CGFloat = increase ? 1 : -1
        let next = min(28, max(8, fontSize + step))
        setFontSize(next)
    }

    // MARK: - 全功能终端操作（Xshell 右键 / 终端菜单）

    /// 向远端进程/串口发送原始文本（快捷命令、发送输入到会话、按键映射）
    func sendText(_ text: String) { view?.send(txt: text) }

    /// 发送 Break 信号：串口走break，进程走 Ctrl+C (ETX)
    func sendBreak() { view?.send(txt: "\u{03}") }

    /// 发送 EOF（Ctrl+D）
    func sendEOF() { view?.send(txt: "\u{04}") }

    /// 发送任意控制字符（按键映射）
    func sendControl(_ text: String) { view?.send(txt: text) }

    /// 重置终端（RIS：清屏 + 复位字符集/属性）
    func resetTerminal() {
        view?.resetToInitialState()
        view?.clearScrollback()
    }

    /// 清屏但保留回滚
    func clearScreenOnly() { view?.feed(text: "\u{1B}[2J\u{1B}[H") }

    /// 清除回滚缓冲
    func clearScrollback() { view?.clearScrollback() }

    /// 当前选区文本
    func selectedText() -> String? { view?.getSelection() }
    func hasSelection() -> Bool { view?.selectionActive ?? false }

    /// 复制选区为 RTT 格式（每行带时间戳前缀）
    func copyAsRTT() {
        guard let text = selectedText() else { return }
        let stamp = Date().formatted(date: .abbreviated, time: .standard)
        let rtt = text.split(separator: "\n").map { "[\(stamp)] \($0)" }.joined(separator: "\r\n")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(rtt, forType: .string)
    }

    /// 选择屏幕（当前可见区域）
    func selectScreen() { view?.selectAll() }

    /// 选择最近一条命令输出
    func selectCommandOutput() { _ = view?.selectSemanticCommandOutput() }

    /// 取消选择
    func selectNone() { view?.selectNone() }

    /// 设置光标样式（block / underline / bar，兼容 blink 字段）
    func applyCursorStyle(_ style: String, blink: Bool) {
        let s: CursorStyle
        switch style {
        case "underline": s = blink ? .blinkUnderline : .steadyUnderline
        case "bar": s = blink ? .blinkBar : .steadyBar
        default: s = blink ? .blinkBlock : .steadyBlock
        }
        view?.setCursorStyle(s)
    }

    /// 实时应用配色方案（主题切换即时生效）
    func applyTheme(_ theme: TerminalTheme) {
        guard let view, theme.ansi.count >= 16 else { return }
        // 默认前景色必须先设置：否则普通文本（提示符/ls 输出）仍用系统默认色，
        // 只有 ANSI 彩色片段会变，看起来就像「配色没生效」。
        view.nativeForegroundColor = TerminalPanel.color(hex: theme.foreground)
        view.installColors(theme.ansi.map { TerminalPanel.termColor(hex: $0) })
        view.caretColor = TerminalPanel.color(hex: theme.cursor)
        view.nativeBackgroundColor = TerminalPanel.color(hex: theme.background)
        // 强制重绘以刷新已渲染的屏幕内容
        view.needsDisplay = true
    }

    /// 字号当前值（供状态栏/宏显示）
    var currentFontSize: CGFloat { fontSize }
}

/// 终端面板：封装 SwiftTerm 的 TerminalView。
/// - 进程模式（SSH / Telnet / 本地命令）：LocalProcessTerminalView 直接驱动子进程
/// - 串口模式：TerminalView + SerialPort 桥接
struct TerminalPanel: NSViewRepresentable {

    enum Kind {
        case process(executable: String, arguments: [String], environment: [String]?)
        case serial(port: SerialPort)
        case empty
    }

    let kind: Kind
    let fontSize: Double
    /// dark / light
    let colorScheme: String
    /// 终端配色方案（可选，来自 TerminalThemeLibrary）
    var theme: TerminalTheme? = nil
    /// 光标样式：block / underline / bar
    var cursorStyle: String = "block"
    var onData: ((Data) -> Void)? = nil
    var onExit: (() -> Void)? = nil
    /// 剪贴板复制回调（Xshell 剪贴板历史）
    var onCopy: ((String) -> Void)? = nil
    /// 终端操作控制器：外部（菜单/右键/查找栏）通过它驱动 TerminalView
    var controller: TerminalController? = nil

    /// 十六进制颜色转 NSColor
    static func color(hex: String) -> NSColor {
        var value: UInt64 = 0
        var cleaned = hex
        if cleaned.hasPrefix("#") { cleaned = String(cleaned.dropFirst()) }
        Scanner(string: cleaned).scanHexInt64(&value)
        return NSColor(red: CGFloat((value >> 16) & 0xFF) / 255,
                       green: CGFloat((value >> 8) & 0xFF) / 255,
                       blue: CGFloat(value & 0xFF) / 255,
                       alpha: 1)
    }

    /// 十六进制转 SwiftTerm.Color
    static func termColor(hex: String) -> SwiftTerm.Color {
        var value: UInt64 = 0
        var cleaned = hex
        if cleaned.hasPrefix("#") { cleaned = String(cleaned.dropFirst()) }
        Scanner(string: cleaned).scanHexInt64(&value)
        return SwiftTerm.Color(red: UInt16((value >> 16) & 0xFF) * 257,
                               green: UInt16((value >> 8) & 0xFF) * 257,
                               blue: UInt16(value & 0xFF) * 257)
    }

    /// 进程事件代理（LocalProcessTerminalViewDelegate）
    @MainActor
    final class ProcessDelegate: NSObject, LocalProcessTerminalViewDelegate {
        var onExit: (() -> Void)?

        func sizeChanged(source: LocalProcessTerminalView, newCols: Int, newRows: Int) {}
        func setTerminalTitle(source: LocalProcessTerminalView, title: String) {}
        func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {}
        func processTerminated(source: TerminalView, exitCode: Int32?) { onExit?() }
        func processFailedToStart(source: TerminalView, error: LocalProcessError) {
            // LocalProcessTerminalView 内部已向终端输出启动失败信息
            onExit?()
        }
        func programStatusChanged(source: TerminalView, records: [TerminalProgramStatus]) {}
        func selectionFinished(source: TerminalView) {}
        func bellRang(source: LocalProcessTerminalView, style: BellStyle) {}
        func progressReported(source: LocalProcessTerminalView, report: Terminal.ProgressReport) {}
        func notificationPosted(source: LocalProcessTerminalView, title: String, body: String) {}
    }

    @MainActor
    final class Coordinator: NSObject, TerminalViewDelegate {
        var view: TerminalView?
        var serialPort: SerialPort?
        var onData: ((Data) -> Void)?
        var onCopy: ((String) -> Void)?
        let processDelegate = ProcessDelegate()

        init(serialPort: SerialPort?) {
            self.serialPort = serialPort
        }

        // MARK: TerminalViewDelegate

        func sizeChanged(source: TerminalView, newCols: Int, newRows: Int) {}
        func setTerminalTitle(source: TerminalView, title: String) {}
        func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {}
        func scrolled(source: TerminalView, position: Double) {}
        func rangeChanged(source: TerminalView, startY: Int, endY: Int) {}
        func bell(source: TerminalView) {}
        func bell(source: TerminalView, style: BellStyle) {}
        func clipboardCopy(source: TerminalView, content: Data) {
            if let text = String(data: content, encoding: .utf8) {
                onCopy?(text)
            }
        }
        func clipboardRead(source: TerminalView) -> Data? { nil }
        func iTermContent(source: TerminalView, content: ArraySlice<UInt8>) {}
        func selectionFinished(source: TerminalView) {}
        func programStatusChanged(source: TerminalView, records: [TerminalProgramStatus]) {}
        func progressReport(source: TerminalView, report: Terminal.ProgressReport) {}
        func notification(source: TerminalView, title: String, body: String) {}

        func send(source: TerminalView, data: ArraySlice<UInt8>) {
            // 串口模式：输入写入串口；进程模式由 LocalProcessTerminalView 内部处理
            if let port = serialPort {
                port.write(Data(data))
            }
        }

        func requestOpenLink(source: TerminalView, request: TerminalLinkRequest) {
            // 链接点击交由系统默认处理
        }

        func kittyClipboardCapabilities(source: TerminalView) -> KittyClipboardCapabilities {
            return []
        }

        func kittyClipboardAvailableMimeTypes(source: TerminalView,
                                              location: KittyClipboardLocation) -> [String]? {
            nil
        }

        func kittyClipboardRead(source: TerminalView, location: KittyClipboardLocation,
                                mimeType: String) -> KittyClipboardReadResult? {
            nil
        }

        func kittyClipboardWrite(source: TerminalView, location: KittyClipboardLocation,
                                 content: KittyClipboardWriteContent) -> KittyClipboardWriteResult {
            .unsupported
        }

        func kittyClipboardRequestPermission(source: TerminalView,
                                             request: KittyClipboardPermissionRequest) -> KittyClipboardPermissionResult {
            .deny
        }
    }

    func makeCoordinator() -> Coordinator {
        switch kind {
        case .serial(let port):
            Coordinator(serialPort: port)
        default:
            Coordinator(serialPort: nil)
        }
    }

    func makeNSView(context: Context) -> TerminalView {
        let view: TerminalView
        switch kind {
        case .process:
            view = LocalProcessTerminalView(frame: .zero)
        case .serial, .empty:
            view = TerminalView(frame: .zero)
        }
        view.font = NSFont.monospacedSystemFont(ofSize: CGFloat(fontSize), weight: .regular)
        // 应用终端配色方案：installColors 接受 16 色 ANSI 调色板
        if let theme, theme.ansi.count >= 16 {
            let palette: [SwiftTerm.Color] = theme.ansi.map { Self.termColor(hex: $0) }
            view.nativeForegroundColor = Self.color(hex: theme.foreground)
            view.installColors(palette)
            view.caretColor = Self.color(hex: theme.cursor)
            view.nativeBackgroundColor = Self.color(hex: theme.background)
        }
        view.terminalDelegate = context.coordinator
        context.coordinator.onCopy = { [self] text in onCopy?(text) }
        context.coordinator.view = view
        controller?.view = view
        context.coordinator.processDelegate.onExit = { [self] in
            self.onExit?()
        }

        switch kind {
        case .process(let executable, let arguments, let env):
            if let lv = view as? LocalProcessTerminalView {
                lv.processDelegate = context.coordinator.processDelegate
                lv.startProcess(executable: executable, args: arguments, environment: env)
                // Xshell 风格本地 Shell 欢迎横幅（仅 zsh 本地会话）
                if executable == "/bin/zsh" {
                    // ANSI 彩色标题 + 8 色示例：这些文字用 ANSI 索引渲染，
                    // 切换主题时会随调色板变化，是配色生效的直观体现。
                    let e = "\u{1B}"
                    var banner = "\r\n\(e)[1;32mPortMaster Terminal\(e)[0m\r\n"
                    banner += "Copyright (c) 2026 PortMaster. All rights reserved.\r\n\r\n"
                    // ANSI 8 色示例条（红绿黄蓝洋红青白）
                    for code in 31...37 {
                        banner += "\(e)[\(code)m██\(e)[0m"
                    }
                    banner += "\r\nType 'help' to learn how to use PortMaster.\r\n\r\n"
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        lv.feedSender.feed(text: banner)
                    }
                }
            }
        case .serial(let port):
            port.onData = { [weak view, self] data in
                DispatchQueue.main.async {
                    view?.feedSender.feed(byteArray: ArraySlice(data))
                    self.onData?(data)
                }
            }
            port.onDisconnected = { [weak view] in
                DispatchQueue.main.async {
                    view?.feedSender.feed(text: "\r\n串口连接已断开。\r\n")
                }
            }
        case .empty:
            view.feedSender.feed(text: "尚未连接。\r\n")
        }
        return view
    }

    func updateNSView(_ view: TerminalView, context: Context) {
        // 主题 / 光标设置变化时实时生效（主题切换、设置窗口改配色）
        if let theme, theme.ansi.count >= 16 {
            view.nativeForegroundColor = Self.color(hex: theme.foreground)
            view.installColors(theme.ansi.map { Self.termColor(hex: $0) })
            view.caretColor = Self.color(hex: theme.cursor)
            view.nativeBackgroundColor = Self.color(hex: theme.background)
        }
        let style: CursorStyle
        switch cursorStyle {
        case "underline": style = .steadyUnderline
        case "bar": style = .steadyBar
        default: style = .steadyBlock
        }
        view.setCursorStyle(style)
    }

    static func dismantleNSView(_ view: TerminalView, coordinator: Coordinator) {
        if let lv = view as? LocalProcessTerminalView {
            lv.terminate()
        }
        coordinator.serialPort?.close()
    }
}
