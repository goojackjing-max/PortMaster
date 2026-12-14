import Foundation

// MARK: - 终端配色方案（对照 Xshell 配色方案 / MobaXterm 主题）

/// 终端配色方案：背景、前景、光标与 16 色 ANSI 调色板（十六进制）
public struct TerminalTheme: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let background: String
    public let foreground: String
    public let cursor: String
    public let ansi: [String]

    public init(id: String, name: String, background: String, foreground: String,
                cursor: String, ansi: [String]) {
        self.id = id
        self.name = name
        self.background = background
        self.foreground = foreground
        self.cursor = cursor
        self.ansi = ansi
    }
}

public enum TerminalThemeLibrary {
    public static let all: [TerminalTheme] = [
        TerminalTheme(id: "xshell", name: "Xshell 经典", background: "#0C0C0C", foreground: "#E8E8E8", cursor: "#FFFFFF",
                      ansi: ["#000000","#C05050","#5E9E5E","#C9A54A","#4A7FC1","#A76BC1","#4FA8A8","#C0C0C0",
                             "#5E5E5E","#FF6B6B","#6FCF6F","#E8C55A","#6BA8E8","#C79BE8","#6ED0D0","#FFFFFF"]),
        TerminalTheme(id: "onedark", name: "One Dark", background: "#282C34", foreground: "#61AFEF", cursor: "#528BFF",
                      ansi: ["#282C34","#E06C75","#98C379","#E5C07B","#61AFEF","#C678DD","#56B6C2","#ABB2BF",
                             "#4B5263","#E06C75","#98C379","#E5C07B","#61AFEF","#C678DD","#56B6C2","#FFFFFF"]),
        TerminalTheme(id: "dracula", name: "Dracula", background: "#282A36", foreground: "#FF79C6", cursor: "#FF79C6",
                      ansi: ["#21222C","#FF5555","#50FA7B","#F1FA8C","#BD93F9","#FF79C6","#8BE9FD","#F8F8F2",
                             "#6272A4","#FF6E6E","#69FF94","#FFFFA5","#D6ACFF","#FF92DF","#A4FFFF","#FFFFFF"]),
        TerminalTheme(id: "solarized", name: "Solarized Dark", background: "#002B36", foreground: "#2AA198", cursor: "#93A1A1",
                      ansi: ["#073642","#DC322F","#859900","#B58900","#268BD2","#D33682","#2AA198","#EEE8D5",
                             "#002B36","#CB4B16","#586E75","#657B83","#839496","#6C71C4","#93A1A1","#FDF6E3"]),
        TerminalTheme(id: "monokai", name: "Monokai", background: "#272822", foreground: "#A6E22E", cursor: "#F8F8F2",
                      ansi: ["#272822","#F92672","#A6E22E","#F4BF75","#66D9EF","#AE81FF","#A1EFE4","#F8F8F2",
                             "#75715E","#F92672","#A6E22E","#F4BF75","#66D9EF","#AE81FF","#A1EFE4","#FFFFFF"]),
        TerminalTheme(id: "linux", name: "Linux 控制台", background: "#000000", foreground: "#55FF55", cursor: "#CCCCCC",
                      ansi: ["#000000","#AA0000","#00AA00","#AA5500","#0000AA","#AA00AA","#00AAAA","#AAAAAA",
                             "#555555","#FF5555","#55FF55","#FFFF55","#5555FF","#FF55FF","#55FFFF","#FFFFFF"]),
    ]

    public static func theme(id: String) -> TerminalTheme {
        all.first { $0.id == id } ?? all[0]
    }
}

// MARK: - 快捷命令（对照 Xshell 快速命令集）

public struct QuickCommand: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var command: String
    public var group: String

    public init(id: UUID = UUID(), name: String, command: String, group: String = "常用") {
        self.id = id
        self.name = name
        self.command = command
        self.group = group
    }
}

public enum QuickCommandLibrary {
    public static let defaults: [QuickCommand] = [
        QuickCommand(name: "系统信息", command: "uname -a"),
        QuickCommand(name: "磁盘占用", command: "df -h"),
        QuickCommand(name: "内存占用", command: "free -h"),
        QuickCommand(name: "实时进程", command: "top"),
        QuickCommand(name: "监听端口", command: "ss -tlnp"),
        QuickCommand(name: "网络路由", command: "ip route"),
        QuickCommand(name: "当前路径", command: "pwd && ls -la"),
        QuickCommand(name: "退出", command: "exit"),
    ]
}

// MARK: - 网络工具箱（对照 MobaXterm Network tools）

public enum NetworkToolKind: String, CaseIterable, Identifiable, Sendable {
    case ping
    case traceroute
    case nslookup
    case dig
    case whois
    case portScan
    case netstat
    case httpHeader
    case finger
    case wget
    case dnsLookup

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .ping: return "Ping"
        case .traceroute: return "路由追踪"
        case .nslookup: return "DNS 查询"
        case .dig: return "Dig 解析"
        case .whois: return "Whois"
        case .portScan: return "端口扫描"
        case .netstat: return "网络连接"
        case .httpHeader: return "HTTP 头"
        case .finger: return "Finger 查询"
        case .wget: return "Wget 下载"
        case .dnsLookup: return "DNS 记录"
        }
    }

    public var symbol: String {
        switch self {
        case .ping: return "wave.3.right"
        case .traceroute: return "route"
        case .nslookup: return "globe"
        case .dig: return "doc.text.magnifyingglass"
        case .whois: return "person.crop.circle.badge.questionmark"
        case .portScan: return "door.lefthand.closed"
        case .netstat: return "network"
        case .httpHeader: return "arrow.down.to.line"
        case .finger: return "person.crop.circle.badge.questionmark"
        case .wget: return "arrow.down.circle"
        case .dnsLookup: return "doc.text.magnifyingglass"
        }
    }

    public var hint: String {
        switch self {
        case .ping: return "目标主机或 IP"
        case .traceroute: return "目标主机或 IP"
        case .nslookup: return "域名"
        case .dig: return "域名"
        case .whois: return "域名或 IP"
        case .portScan: return "目标主机"
        case .netstat: return "无需参数"
        case .httpHeader: return "URL（如 https://example.com）"
        case .finger: return "用户名@主机"
        case .wget: return "URL（如 https://example.com/file）"
        case .dnsLookup: return "域名"
        }
    }

    public var needsTarget: Bool { self != .netstat }
    public var needsPort: Bool { self == .portScan }
}

// MARK: - 外部协议入口（RDP / VNC / FTP 等，交由系统应用打开）

public enum ExternalProtocol: String, CaseIterable, Identifiable, Sendable {
    case rdp
    case vnc
    case ftp
    case http
    case https
    case smtp
    case ldap
    case rlogin
    case rsh

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .rdp: return "RDP 远程桌面"
        case .vnc: return "VNC 屏幕共享"
        case .ftp: return "FTP 文件传输"
        case .http: return "HTTP"
        case .https: return "HTTPS"
        case .smtp: return "SMTP"
        case .ldap: return "LDAP"
        case .rlogin: return "Rlogin"
        case .rsh: return "Rsh"
        }
    }

    public var symbol: String {
        switch self {
        case .rdp: return "desktopcomputer"
        case .vnc: return "display"
        case .ftp: return "folder.badge.gearshape"
        case .http, .https: return "globe"
        case .smtp: return "envelope"
        case .ldap: return "building.2"
        case .rlogin, .rsh: return "terminal"
        }
    }

    /// 默认端口，用于生成 URL
    public var defaultPort: Int {
        switch self {
        case .rdp: return 3389
        case .vnc: return 5900
        case .ftp: return 21
        case .http: return 80
        case .https: return 443
        case .smtp: return 25
        case .ldap: return 389
        case .rlogin: return 513
        case .rsh: return 514
        }
    }

    /// 能否用系统默认应用打开
    public var canOpenWithSystem: Bool {
        switch self {
        case .ftp, .http, .https, .vnc: return true
        default: return false
        }
    }
}
