import Foundation
import SwiftUI
import PortMasterCore

/// 菜单命令总线：Scene 层菜单栏通过通知把动作投递给主窗口。
/// 由于 SwiftUI `.commands` 定义在 Scene 层，无法直接持有 MainWindowView 的状态，
/// 这里用 NotificationCenter 解耦，并用一个 @MainActor 状态桥让菜单项反映当前上下文。
enum PMCommand {
    static let notification = Notification.Name("com.portmaster.command")
    static let actionKey = "action"

    static func post(_ action: String) {
        NotificationCenter.default.post(name: notification, object: nil,
                                        userInfo: [actionKey: action])
    }

    // 文件
    static let newSession = "newSession"
    static let localTerminal = "localTerminal"
    static let newGroup = "newGroup"
    static let importSessions = "importSessions"
    static let exportSessions = "exportSessions"
    static let closeWindow = "closeWindow"

    // 会话
    static let connect = "connect"
    static let disconnect = "disconnect"
    static let reconnect = "reconnect"
    static let sessionProperties = "sessionProperties"
    static let openSFTP = "openSFTP"
    static let duplicateSession = "duplicateSession"
    static let renameSession = "renameSession"
    static let deleteSession = "deleteSession"
    static let connectAll = "connectAll"
    static let disconnectAll = "disconnectAll"

    // 视图
    static let toggleSidebar = "toggleSidebar"
    static let splitHorizontal = "splitHorizontal"
    static let splitVertical = "splitVertical"
    static let toggleSplit = "toggleSplit"
    static let zoomIn = "zoomIn"
    static let zoomOut = "zoomOut"
    static let resetZoom = "resetZoom"
    static let toggleFullscreen = "toggleFullscreen"

    // 终端
    static let find = "find"
    static let clearScreen = "clearScreen"
    static let copyTerminal = "copyTerminal"
    static let pasteTerminal = "pasteTerminal"
    static let selectAllTerminal = "selectAllTerminal"

    // 工具
    static let batch = "batch"
    static let toolbox = "toolbox"
    static let quickCommand = "quickCommand"

    // 高级功能（Xshell / MobaXterm 全功能对齐）
    static let sshKeyManager = "sshKeyManager"
    static let highlightRules = "highlightRules"
    static let keyMapping = "keyMapping"
    static let colorScheme = "colorScheme"
    static let macros = "macros"
    static let systemMonitor = "systemMonitor"
    static let recordingManager = "recordingManager"
    static let sendBreak = "sendBreak"
    static let resetTerminal = "resetTerminal"
    static let encodingMenu = "encodingMenu"
    static let reconnectAll = "reconnectAll"
    static let lockSession = "lockSession"
    static let clearAll = "clearAll"

    // 帮助
    static let shortcuts = "shortcuts"
    static let about = "about"
    static let settings = "settings"
}

/// 主窗口 -> 菜单层的只读状态桥，供菜单项动态启用/禁用与切换标题。
@MainActor
final class AppStateBridge: ObservableObject {
    static let shared = AppStateBridge()

    @Published var hasCurrentSession = false
    @Published var currentSessionName = ""
    @Published var isConnected = false
    @Published var hasTabs = false
    @Published var splitEnabled = false
    @Published var sidebarVisible = true
    @Published var selectedIsSSH = false

    private init() {}

    func update(session: Session?, connected: Bool, hasTabs: Bool,
                split: Bool, sidebar: Bool) {
        self.hasCurrentSession = session != nil
        self.currentSessionName = session?.name ?? ""
        self.isConnected = connected
        self.hasTabs = hasTabs
        self.splitEnabled = split
        self.sidebarVisible = sidebar
        self.selectedIsSSH = session?.protocolKind == .ssh
    }
}
