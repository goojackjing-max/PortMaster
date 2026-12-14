import Foundation

// MARK: - 会话协议（对照 Xshell：SSH / Telnet / Rlogin / Serial / FTP / SFTP / SMTP / TCP，
//          MobaXterm：SSH / Telnet / Serial / FTP / SFTP / Local。重合以 Xshell 为准，
//          实现：SSH、SFTP、Telnet、Serial、TCP、Local）

public enum SessionProtocolKind: String, Codable, CaseIterable, Sendable {
    case ssh
    case sftp
    case telnet
    case serial
    case tcp
    case local
    case rlogin
    case ftp
    case rdp
    case vnc

    public var displayName: String {
        switch self {
        case .ssh: return "SSH"
        case .sftp: return "SFTP"
        case .telnet: return "Telnet"
        case .serial: return "Serial"
        case .tcp: return "TCP"
        case .local: return "本地终端"
        case .rlogin: return "Rlogin"
        case .ftp: return "FTP"
        case .rdp: return "RDP"
        case .vnc: return "VNC"
        }
    }

    /// 是否具备网络主机地址属性
    public var needsHost: Bool {
        switch self {
        case .local: return false
        default: return true
        }
    }

    /// 是否为交由系统应用打开的外部协议
    public var isExternal: Bool {
        switch self {
        case .rdp, .vnc, .ftp: return true
        default: return false
        }
    }

    public var symbol: String {
        switch self {
        case .ssh: return "terminal"
        case .sftp: return "folder"
        case .telnet: return "network"
        case .serial: return "cable.connector"
        case .tcp: return "link"
        case .local: return "apple.terminal"
        case .rlogin: return "terminal.badge.arrow.triangle.right"
        case .ftp: return "folder.badge.gearshape"
        case .rdp: return "desktopcomputer"
        case .vnc: return "display"
        }
    }
}

public enum AuthMethod: String, Codable, CaseIterable, Sendable {
    case password
    case publicKey
    case keyboardInteractive
    case none

    public var displayName: String {
        switch self {
        case .password: return "密码"
        case .publicKey: return "公钥认证"
        case .keyboardInteractive: return "键盘交互"
        case .none: return "无"
        }
    }
}

public enum ConnectionState: String, Codable, Sendable {
    case idle = "空闲"
    case connecting = "连接中"
    case connected = "已连接"
    case disconnecting = "断开中"
    case failed = "连接失败"
    case closed = "已关闭"
}

// MARK: - 端口转发规则（对应 Xshell「隧道」：本地 / 远程 / 动态(SOCKS)）

public enum ForwardType: String, Codable, CaseIterable, Sendable {
    case local
    case remote
    case dynamic

    public var displayName: String {
        switch self {
        case .local: return "本地转发"
        case .remote: return "远程转发"
        case .dynamic: return "动态转发(SOCKS)"
        }
    }
}

public struct PortForwardRule: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public var type: ForwardType
    /// 本地监听端口（local/dynamic）或远程监听端口（remote）
    public var listenPort: Int
    /// 目标主机（local 转发时为远端目标，remote/dynamic 时为目标主机）
    public var destinationHost: String
    /// 目标端口
    public var destinationPort: Int
    public var enabled: Bool

    public init(id: UUID = UUID(), type: ForwardType, listenPort: Int,
                destinationHost: String, destinationPort: Int, enabled: Bool = true) {
        self.id = id
        self.type = type
        self.listenPort = listenPort
        self.destinationHost = destinationHost
        self.destinationPort = destinationPort
        self.enabled = enabled
    }

    /// 转换为 OpenSSH 参数片段
    public func toSSHArgument() -> String? {
        switch type {
        case .local:
            return "-L \(listenPort):\(destinationHost):\(destinationPort)"
        case .remote:
            return "-R \(listenPort):\(destinationHost):\(destinationPort)"
        case .dynamic:
            return "-D \(listenPort)"
        }
    }
}

// MARK: - 会话

public struct Session: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var protocolKind: SessionProtocolKind
    public var host: String
    public var port: Int
    public var username: String
    public var password: String
    public var authMethod: AuthMethod
    public var privateKeyPath: String?
    public var passphrase: String?
    public var useAgent: Bool
    /// 主机密钥策略：ask（询问）/ accept-new（首次自动接受）/ accept（全部接受）/ reject（全部拒绝）
    public var hostKeyPolicy: String
    public var connectTimeout: Int
    /// 分组路径，如 "生产环境/核心设备"，空字符串为根级
    public var groupPath: String
    public var fontSize: Double
    public var colorScheme: String
    public var workingDirectory: String?
    public var envVars: [String: String]
    public var x11Forward: Bool
    public var forwards: [PortForwardRule]
    public var recordLog: Bool
    public var comment: String
    public var sortIndex: Int

    public init(id: UUID = UUID(), name: String, protocolKind: SessionProtocolKind,
                host: String = "", port: Int = 22, username: String = "",
                password: String = "", authMethod: AuthMethod = .password,
                privateKeyPath: String? = nil, passphrase: String? = nil,
                useAgent: Bool = false, hostKeyPolicy: String = "accept-new",
                connectTimeout: Int = 15, groupPath: String = "",
                fontSize: Double = 13, colorScheme: String = "dark",
                workingDirectory: String? = nil, envVars: [String: String] = [:],
                x11Forward: Bool = false, forwards: [PortForwardRule] = [],
                recordLog: Bool = false, comment: String = "", sortIndex: Int = 0) {
        self.id = id
        self.name = name
        self.protocolKind = protocolKind
        self.host = host
        self.port = port
        self.username = username
        self.password = password
        self.authMethod = authMethod
        self.privateKeyPath = privateKeyPath
        self.passphrase = passphrase
        self.useAgent = useAgent
        self.hostKeyPolicy = hostKeyPolicy
        self.connectTimeout = connectTimeout
        self.groupPath = groupPath
        self.fontSize = fontSize
        self.colorScheme = colorScheme
        self.workingDirectory = workingDirectory
        self.envVars = envVars
        self.x11Forward = x11Forward
        self.forwards = forwards
        self.recordLog = recordLog
        self.comment = comment
        self.sortIndex = sortIndex
    }

    public var displayTarget: String {
        if protocolKind == .local { return name }
        if host.isEmpty { return name }
        return "\(username.isEmpty ? "-" : username)@\(host)"
    }
}

// MARK: - 应用设置

public struct AppSettings: Codable, Sendable {
    public var defaultFontSize: Double
    public var defaultColorScheme: String
    public var defaultPort: Int
    public var themeAccent: String
    /// 主题：liquid（液态玻璃）/ classic
    public var glassStyle: String
    /// 终端配色方案 ID（对应 TerminalTheme）
    public var terminalTheme: String
    /// 回滚缓冲区行数
    public var scrollbackLines: Int
    /// 光标样式：block / underline / bar
    public var cursorStyle: String
    /// 是否显示快捷命令栏
    public var showQuickCommands: Bool
    /// 自定义快捷命令
    public var quickCommands: [QuickCommand]
    /// 剪贴板历史（最近 N 条）
    public var clipboardHistory: [String]
    public var maxClipboardHistory: Int

    // MARK: - 全功能扩展字段（Xshell / MobaXterm 对齐）
    /// 终端字符编码 ID（TerminalEncoding.rawValue）
    public var encoding: String
    /// 代理配置
    public var proxy: ProxyConfig
    /// 文本高亮规则集
    public var highlightRules: [HighlightRule]
    /// 文本高亮是否启用
    public var highlightEnabled: Bool
    /// SSH 密钥库
    public var sshKeys: [SSHKeyItem]
    /// 按键映射
    public var keyMappings: [KeyMapping]
    /// 宏命令集
    public var macros: [MacroItem]
    /// 会话录制索引
    public var recordings: [SessionRecording]
    /// 鼠标右键行为：menu（菜单）/ paste（粘贴）
    public var mouseRightClickAction: String
    /// 鼠标选中即复制
    public var mouseCopyOnSelect: Bool
    /// 输出时自动滚动
    public var scrollOnOutput: Bool
    /// 响铃开关
    public var bellEnabled: Bool
    /// 响铃声音名
    public var bellSound: String
    /// 光标闪烁
    public var cursorBlink: Bool
    /// 显示工具栏
    public var showToolbar: Bool
    /// 显示状态栏
    public var showStatusBar: Bool
    /// 显示快速连接栏
    public var showQuickConnect: Bool

    public init(defaultFontSize: Double = 13, defaultColorScheme: String = "dark",
                defaultPort: Int = 22, themeAccent: String = "blue",
                glassStyle: String = "liquid", terminalTheme: String = "xshell",
                scrollbackLines: Int = 10000, cursorStyle: String = "block",
                showQuickCommands: Bool = true, quickCommands: [QuickCommand]? = nil,
                clipboardHistory: [String] = [], maxClipboardHistory: Int = 50,
                encoding: String = "utf8", proxy: ProxyConfig = ProxyConfig(),
                highlightRules: [HighlightRule]? = nil, highlightEnabled: Bool = true,
                sshKeys: [SSHKeyItem] = [], keyMappings: [KeyMapping]? = nil,
                macros: [MacroItem] = [], recordings: [SessionRecording] = [],
                mouseRightClickAction: String = "menu", mouseCopyOnSelect: Bool = true,
                scrollOnOutput: Bool = true, bellEnabled: Bool = true,
                bellSound: String = "default", cursorBlink: Bool = true,
                showToolbar: Bool = true, showStatusBar: Bool = true,
                showQuickConnect: Bool = true) {
        self.defaultFontSize = defaultFontSize
        self.defaultColorScheme = defaultColorScheme
        self.defaultPort = defaultPort
        self.themeAccent = themeAccent
        self.glassStyle = glassStyle
        self.terminalTheme = terminalTheme
        self.scrollbackLines = scrollbackLines
        self.cursorStyle = cursorStyle
        self.showQuickCommands = showQuickCommands
        self.quickCommands = quickCommands ?? QuickCommandLibrary.defaults
        self.clipboardHistory = clipboardHistory
        self.maxClipboardHistory = maxClipboardHistory
        self.encoding = encoding
        self.proxy = proxy
        self.highlightRules = highlightRules ?? AdvancedDefaults.highlightRules
        self.highlightEnabled = highlightEnabled
        self.sshKeys = sshKeys
        self.keyMappings = keyMappings ?? AdvancedDefaults.keyMappings
        self.macros = macros
        self.recordings = recordings
        self.mouseRightClickAction = mouseRightClickAction
        self.mouseCopyOnSelect = mouseCopyOnSelect
        self.scrollOnOutput = scrollOnOutput
        self.bellEnabled = bellEnabled
        self.bellSound = bellSound
        self.cursorBlink = cursorBlink
        self.showToolbar = showToolbar
        self.showStatusBar = showStatusBar
        self.showQuickConnect = showQuickConnect
    }

    // 兼容旧版本 plist：缺失的新字段用默认值补齐，避免升级后设置全部丢失
    private enum CodingKeys: String, CodingKey {
        case defaultFontSize, defaultColorScheme, defaultPort, themeAccent
        case glassStyle, terminalTheme, scrollbackLines, cursorStyle
        case showQuickCommands, quickCommands, clipboardHistory, maxClipboardHistory
        case encoding, proxy, highlightRules, highlightEnabled, sshKeys
        case keyMappings, macros, recordings, mouseRightClickAction
        case mouseCopyOnSelect, scrollOnOutput, bellEnabled, bellSound
        case cursorBlink, showToolbar, showStatusBar, showQuickConnect
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = AppSettings()
        defaultFontSize = try c.decodeIfPresent(Double.self, forKey: .defaultFontSize) ?? defaults.defaultFontSize
        defaultColorScheme = try c.decodeIfPresent(String.self, forKey: .defaultColorScheme) ?? defaults.defaultColorScheme
        defaultPort = try c.decodeIfPresent(Int.self, forKey: .defaultPort) ?? defaults.defaultPort
        themeAccent = try c.decodeIfPresent(String.self, forKey: .themeAccent) ?? defaults.themeAccent
        glassStyle = try c.decodeIfPresent(String.self, forKey: .glassStyle) ?? defaults.glassStyle
        terminalTheme = try c.decodeIfPresent(String.self, forKey: .terminalTheme) ?? defaults.terminalTheme
        scrollbackLines = try c.decodeIfPresent(Int.self, forKey: .scrollbackLines) ?? defaults.scrollbackLines
        cursorStyle = try c.decodeIfPresent(String.self, forKey: .cursorStyle) ?? defaults.cursorStyle
        showQuickCommands = try c.decodeIfPresent(Bool.self, forKey: .showQuickCommands) ?? defaults.showQuickCommands
        quickCommands = try c.decodeIfPresent([QuickCommand].self, forKey: .quickCommands) ?? defaults.quickCommands
        clipboardHistory = try c.decodeIfPresent([String].self, forKey: .clipboardHistory) ?? []
        maxClipboardHistory = try c.decodeIfPresent(Int.self, forKey: .maxClipboardHistory) ?? defaults.maxClipboardHistory
        encoding = try c.decodeIfPresent(String.self, forKey: .encoding) ?? defaults.encoding
        proxy = try c.decodeIfPresent(ProxyConfig.self, forKey: .proxy) ?? defaults.proxy
        highlightRules = try c.decodeIfPresent([HighlightRule].self, forKey: .highlightRules) ?? defaults.highlightRules
        highlightEnabled = try c.decodeIfPresent(Bool.self, forKey: .highlightEnabled) ?? defaults.highlightEnabled
        sshKeys = try c.decodeIfPresent([SSHKeyItem].self, forKey: .sshKeys) ?? []
        keyMappings = try c.decodeIfPresent([KeyMapping].self, forKey: .keyMappings) ?? defaults.keyMappings
        macros = try c.decodeIfPresent([MacroItem].self, forKey: .macros) ?? []
        recordings = try c.decodeIfPresent([SessionRecording].self, forKey: .recordings) ?? []
        mouseRightClickAction = try c.decodeIfPresent(String.self, forKey: .mouseRightClickAction) ?? defaults.mouseRightClickAction
        mouseCopyOnSelect = try c.decodeIfPresent(Bool.self, forKey: .mouseCopyOnSelect) ?? defaults.mouseCopyOnSelect
        scrollOnOutput = try c.decodeIfPresent(Bool.self, forKey: .scrollOnOutput) ?? defaults.scrollOnOutput
        bellEnabled = try c.decodeIfPresent(Bool.self, forKey: .bellEnabled) ?? defaults.bellEnabled
        bellSound = try c.decodeIfPresent(String.self, forKey: .bellSound) ?? defaults.bellSound
        cursorBlink = try c.decodeIfPresent(Bool.self, forKey: .cursorBlink) ?? defaults.cursorBlink
        showToolbar = try c.decodeIfPresent(Bool.self, forKey: .showToolbar) ?? defaults.showToolbar
        showStatusBar = try c.decodeIfPresent(Bool.self, forKey: .showStatusBar) ?? defaults.showStatusBar
        showQuickConnect = try c.decodeIfPresent(Bool.self, forKey: .showQuickConnect) ?? defaults.showQuickConnect
    }
}
