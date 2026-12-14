import Foundation
import Combine
import AppKit

/// 会话存储：负责会话的增删改查、分组树构建、plist 持久化。
/// 对应 Xshell「会话管理器」的会话树能力。
@MainActor
public final class SessionStore: ObservableObject {

    @Published public private(set) var sessions: [Session] = []
    @Published public var settings: AppSettings

    private let sessionsURL: URL
    private let settingsURL: URL

    public init() {
        let dir = Self.appSupportDir()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        sessionsURL = dir.appendingPathComponent("sessions.plist")
        settingsURL = dir.appendingPathComponent("settings.plist")
        settings = Self.loadSettings(settingsURL)
        sessions = Self.loadSessions(sessionsURL)
    }

    // MARK: - 路径

    public static func appSupportDir() -> URL {
        if let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first {
            return url.appendingPathComponent("PortMaster")
        }
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".PortMaster")
    }

    // MARK: - 持久化

    public func save() {
        do {
            let data = try PropertyListEncoder().encode(sessions)
            try data.write(to: sessionsURL, options: .atomic)
        } catch {
            print("[PortMaster] 保存会话失败: \(error)")
        }
        do {
            let data = try PropertyListEncoder().encode(settings)
            try data.write(to: settingsURL, options: .atomic)
        } catch {
            print("[PortMaster] 保存设置失败: \(error)")
        }
    }

    private static func loadSessions(_ url: URL) -> [Session] {
        guard let data = try? Data(contentsOf: url),
              let list = try? PropertyListDecoder().decode([Session].self, from: data) else {
            return []
        }
        return list.sorted { $0.sortIndex < $1.sortIndex }
    }

    private static func loadSettings(_ url: URL) -> AppSettings {
        guard let data = try? Data(contentsOf: url),
              let s = try? PropertyListDecoder().decode(AppSettings.self, from: data) else {
            return AppSettings()
        }
        return s
    }

    // MARK: - CRUD

    public func add(_ session: Session) {
        sessions.append(session)
        save()
    }

    public func update(_ session: Session) {
        if let idx = sessions.firstIndex(where: { $0.id == session.id }) {
            sessions[idx] = session
            save()
        }
    }

    public func remove(id: UUID) {
        sessions.removeAll { $0.id == id }
        save()
    }

    public func removeGroup(groupPath: String) {
        sessions.removeAll { $0.groupPath == groupPath || $0.groupPath.hasPrefix(groupPath + "/") }
        save()
    }

    public func session(id: UUID) -> Session? {
        sessions.first { $0.id == id }
    }

    public func renameSession(id: UUID, newName: String) {
        if let idx = sessions.firstIndex(where: { $0.id == id }) {
            sessions[idx].name = newName
            save()
        }
    }

    public func moveSession(id: UUID, toGroupPath groupPath: String, sortIndex: Int) {
        if let idx = sessions.firstIndex(where: { $0.id == id }) {
            sessions[idx].groupPath = groupPath
            sessions[idx].sortIndex = sortIndex
            save()
        }
    }

    /// 生成新会话的默认名称
    public func suggestedName(protocolKind: SessionProtocolKind, host: String) -> String {
        if protocolKind == .local { return "本地终端" }
        let base = host.isEmpty ? "新会话" : host
        var i = 1
        var name = "\(base)-\(protocolKind.displayName)"
        while sessions.contains(where: { $0.name == name }) {
            i += 1
            name = "\(base)-\(protocolKind.displayName)-\(i)"
        }
        return name
    }

    // MARK: - 分组树

    public struct GroupNode: Identifiable {
        public let id: String        // 分组路径（空串为根）
        public let name: String
        public var children: [GroupNode]
        public var sessions: [Session]

        public init(id: String, name: String) {
            self.id = id
            self.name = name
            self.children = []
            self.sessions = []
        }
    }

    /// 构建分组树：按 groupPath 的 "/" 层级聚合
    public func groupTree() -> [GroupNode] {
        let root = GroupNode(id: "", name: "全部会话")
        var nodes: [String: GroupNode] = ["": root]

        let sorted = sessions.sorted { $0.sortIndex < $1.sortIndex }
        for session in sorted {
            let components = session.groupPath.split(separator: "/").map(String.init)
            var path = ""
            var current = root
            for component in components {
                path = path.isEmpty ? component : path + "/" + component
                if nodes[path] == nil {
                    let node = GroupNode(id: path, name: component)
                    nodes[path] = node
                    current.children.append(node)
                }
                current = nodes[path]!
            }
            current.sessions.append(session)
        }
        return root.children.isEmpty ? [] : [root]
    }

    /// 扁平化所有分组路径（供新建会话时选择父分组）
    public func allGroupPaths() -> [String] {
        var paths = Set<String>()
        for s in sessions {
            let comps = s.groupPath.split(separator: "/").map(String.init)
            var path = ""
            for c in comps {
                path = path.isEmpty ? c : path + "/" + c
                paths.insert(path)
            }
        }
        return paths.sorted()
    }

    // MARK: - 剪贴板历史（对应 Xshell 剪贴板历史）

    public func addClipboard(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        settings.clipboardHistory.removeAll { $0 == trimmed }
        settings.clipboardHistory.insert(trimmed, at: 0)
        if settings.clipboardHistory.count > settings.maxClipboardHistory {
            settings.clipboardHistory = Array(settings.clipboardHistory.prefix(settings.maxClipboardHistory))
        }
        save()
    }

    public func clearClipboardHistory() {
        settings.clipboardHistory.removeAll()
        save()
    }

    public func copyToPasteboard(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        addClipboard(text)
    }

    // MARK: - 快捷命令（对应 Xshell 快速命令集）

    public func addQuickCommand(_ cmd: QuickCommand) {
        settings.quickCommands.append(cmd)
        save()
    }

    public func removeQuickCommand(id: UUID) {
        settings.quickCommands.removeAll { $0.id == id }
        save()
    }

    public func updateQuickCommand(_ cmd: QuickCommand) {
        if let idx = settings.quickCommands.firstIndex(where: { $0.id == cmd.id }) {
            settings.quickCommands[idx] = cmd
            save()
        }
    }

    // MARK: - 文本高亮规则（Xshell 高亮集）
    public func addHighlightRule(_ rule: HighlightRule) { settings.highlightRules.append(rule); save() }
    public func removeHighlightRule(id: UUID) { settings.highlightRules.removeAll { $0.id == id }; save() }
    public func updateHighlightRule(_ rule: HighlightRule) {
        if let i = settings.highlightRules.firstIndex(where: { $0.id == rule.id }) {
            settings.highlightRules[i] = rule; save()
        }
    }

    // MARK: - SSH 密钥（Xshell 用户密钥管理者）
    public func addSSHKey(_ key: SSHKeyItem) {
        if key.isDefault {
            for i in settings.sshKeys.indices { settings.sshKeys[i].isDefault = false }
        }
        settings.sshKeys.append(key); save()
    }
    public func removeSSHKey(id: UUID) { settings.sshKeys.removeAll { $0.id == id }; save() }
    public func updateSSHKey(_ key: SSHKeyItem) {
        if let i = settings.sshKeys.firstIndex(where: { $0.id == key.id }) {
            settings.sshKeys[i] = key; save()
        }
    }
    public func setDefaultSSHKey(id: UUID) {
        for i in settings.sshKeys.indices { settings.sshKeys[i].isDefault = (settings.sshKeys[i].id == id) }
        save()
    }

    // MARK: - 按键映射
    public func addKeyMapping(_ m: KeyMapping) { settings.keyMappings.append(m); save() }
    public func removeKeyMapping(id: UUID) { settings.keyMappings.removeAll { $0.id == id }; save() }

    // MARK: - 宏
    public func addMacro(_ m: MacroItem) { settings.macros.append(m); save() }
    public func removeMacro(id: UUID) { settings.macros.removeAll { $0.id == id }; save() }
    public func updateMacro(_ m: MacroItem) {
        if let i = settings.macros.firstIndex(where: { $0.id == m.id }) { settings.macros[i] = m; save() }
    }

    // MARK: - 会话录制索引
    public func addRecording(_ r: SessionRecording) { settings.recordings.insert(r, at: 0); save() }
    public func removeRecording(id: UUID) {
        if let r = settings.recordings.first(where: { $0.id == id }) {
            try? FileManager.default.removeItem(atPath: r.filePath)
        }
        settings.recordings.removeAll { $0.id == id }; save()
    }
}
