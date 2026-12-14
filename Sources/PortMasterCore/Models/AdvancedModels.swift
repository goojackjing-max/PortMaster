import Foundation

// MARK: - 字符编码（Xshell「编码」/ MobaXterm「Character encoding」）

public enum TerminalEncoding: String, CaseIterable, Identifiable, Sendable {
    case utf8
    case gbk
    case gb2312
    case big5
    case iso88591
    case shiftjis
    case euckr
    case koi8r

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .utf8: return "UTF-8"
        case .gbk: return "GBK (简体中文)"
        case .gb2312: return "GB2312"
        case .big5: return "Big5 (繁体中文)"
        case .iso88591: return "ISO-8859-1 (Latin-1)"
        case .shiftjis: return "Shift-JIS (日文)"
        case .euckr: return "EUC-KR (韩文)"
        case .koi8r: return "KOI8-R (俄文)"
        }
    }

    /// 终端显示用的 IANA 名称
    public var ianaName: String {
        switch self {
        case .utf8: return "UTF-8"
        case .gbk: return "GBK"
        case .gb2312: return "GB2312"
        case .big5: return "Big5"
        case .iso88591: return "ISO-8859-1"
        case .shiftjis: return "Shift_JIS"
        case .euckr: return "EUC-KR"
        case .koi8r: return "KOI8-R"
        }
    }
}

// MARK: - 文本高亮规则（Xshell「文本高亮集」）

public struct HighlightRule: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var pattern: String
    /// 十六进制颜色，如 #FF6B6B
    public var color: String
    public var bold: Bool
    public var useRegex: Bool
    public var caseSensitive: Bool
    public var enabled: Bool

    public init(id: UUID = UUID(), name: String = "", pattern: String = "",
                color: String = "#FF6B6B", bold: Bool = false,
                useRegex: Bool = false, caseSensitive: Bool = false,
                enabled: Bool = true) {
        self.id = id
        self.name = name
        self.pattern = pattern
        self.color = color
        self.bold = bold
        self.useRegex = useRegex
        self.caseSensitive = caseSensitive
        self.enabled = enabled
    }
}

// MARK: - SSH 密钥（Xshell「用户密钥管理者」/ MobaXterm「SSH keys」）

public struct SSHKeyItem: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    /// 私钥文件路径
    public var path: String
    /// 公钥文件路径（可选）
    public var publicKeyPath: String
    /// RSA / ED25519 / ECDSA / DSA
    public var type: String
    public var comment: String
    public var isDefault: Bool

    public init(id: UUID = UUID(), name: String = "", path: String = "",
                publicKeyPath: String = "", type: String = "ED25519",
                comment: String = "", isDefault: Bool = false) {
        self.id = id
        self.name = name
        self.path = path
        self.publicKeyPath = publicKeyPath
        self.type = type
        self.comment = comment
        self.isDefault = isDefault
    }
}

// MARK: - 代理（Xshell「代理」/ MobaXterm 全局代理）

public struct ProxyConfig: Codable, Equatable, Sendable {
    public var enabled: Bool
    /// http / socks5 / socks4
    public var type: String
    public var host: String
    public var port: Int
    public var username: String
    public var password: String

    public init(enabled: Bool = false, type: String = "socks5", host: String = "",
                port: Int = 1080, username: String = "", password: String = "") {
        self.enabled = enabled
        self.type = type
        self.host = host
        self.port = port
        self.username = username
        self.password = password
    }
}

// MARK: - 按键映射（Xshell「按键映射」）

public struct KeyMapping: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    /// 显示用快捷键文本，如 "⌘1"
    public var keys: String
    /// 发送到终端的内容（支持 \u{1B} 转义序列）
    public var action: String
    public var enabled: Bool

    public init(id: UUID = UUID(), name: String = "", keys: String = "",
                action: String = "", enabled: Bool = true) {
        self.id = id
        self.name = name
        self.keys = keys
        self.action = action
        self.enabled = enabled
    }
}

// MARK: - 会话日志回放（Xshell「会话录制/回放」）

public struct SessionRecording: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var filePath: String
    public var createdAt: Date
    public var byteCount: Int64

    public init(id: UUID = UUID(), name: String = "", filePath: String = "",
                createdAt: Date = Date(), byteCount: Int64 = 0) {
        self.id = id
        self.name = name
        self.filePath = filePath
        self.createdAt = createdAt
        self.byteCount = byteCount
    }
}

// MARK: - 宏（Xshell「宏」/ MobaXterm「Macro」）

public struct MacroItem: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    /// 逐行命令
    public var commands: [String]
    /// 每行发送后的延时（毫秒）
    public var delayMs: Int

    public init(id: UUID = UUID(), name: String = "", commands: [String] = [], delayMs: Int = 200) {
        self.id = id
        self.name = name
        self.commands = commands
        self.delayMs = delayMs
    }
}

// MARK: - 高级默认库

public enum AdvancedDefaults {
    public static let highlightRules: [HighlightRule] = [
        HighlightRule(name: "错误", pattern: "error|ERROR|失败|错误", color: "#FF6B6B", bold: true, useRegex: true),
        HighlightRule(name: "警告", pattern: "warn|WARN|警告", color: "#E8C55A", bold: true, useRegex: true),
        HighlightRule(name: "成功", pattern: "success|OK|成功", color: "#6FCF6F", bold: false, useRegex: true),
        HighlightRule(name: "root 提示符", pattern: "#\\s*$", color: "#6BA8E8", bold: true, useRegex: true),
    ]

    public static let keyMappings: [KeyMapping] = [
        KeyMapping(name: "Ctrl+C 中断", keys: "⌃C", action: "\u{03}"),
        KeyMapping(name: "Ctrl+D 结束输入", keys: "⌃D", action: "\u{04}"),
        KeyMapping(name: "Ctrl+Z 挂起", keys: "⌃Z", action: "\u{1A}"),
        KeyMapping(name: "Esc", keys: "Esc", action: "\u{1B}"),
        KeyMapping(name: "Tab", keys: "Tab", action: "\u{09}"),
        KeyMapping(name: "Up", keys: "↑", action: "\u{1B}[A"),
        KeyMapping(name: "Down", keys: "↓", action: "\u{1B}[B"),
        KeyMapping(name: "Left", keys: "←", action: "\u{1B}[D"),
        KeyMapping(name: "Right", keys: "→", action: "\u{1B}[C"),
    ]
}
