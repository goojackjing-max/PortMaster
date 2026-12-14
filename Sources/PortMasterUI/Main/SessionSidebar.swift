import SwiftUI
import PortMasterCore
import PortMasterNet

/// 侧栏状态持有（规避 @State 宏在 CLT 环境的可用性问题）
@MainActor
final class SidebarState: ObservableObject {
    @Published var searchText = ""
    @Published var selectedID: String?
    /// Xshell 会话树搜索过滤：区分大小写 / 正则
    @Published var caseSensitive = false
    @Published var useRegex = false
}

/// 会话侧栏（对应 Xshell 会话管理器）：分组树 + 会话列表 + 上下文菜单。
struct SessionSidebar: View {
    @ObservedObject var store: SessionStore
    @ObservedObject var connections: ConnectionManager
    @StateObject private var ui = SidebarState()

    var onOpenSession: (Session) -> Void
    var onConnect: (Session) -> Void
    var onEdit: (Session) -> Void
    var onDelete: (Session) -> Void
    var onRename: (Session) -> Void
    var onDuplicate: (Session) -> Void
    var onNewSession: () -> Void
    var onNewGroup: () -> Void
    var onImport: () -> Void
    var onExport: () -> Void
    var onConnectGroup: (String) -> Void = { _ in }
    var onDisconnectGroup: (String) -> Void = { _ in }

    private var tree: [SessionStore.GroupNode] {
        store.groupTree()
    }

    private func matches(_ text: String, keyword: String) -> Bool {
        if keyword.isEmpty { return true }
        if ui.useRegex {
            let options: String.CompareOptions = ui.caseSensitive ? [.regularExpression] : [.regularExpression, .caseInsensitive]
            return text.range(of: keyword, options: options) != nil
        }
        return ui.caseSensitive
            ? text.localizedCaseInsensitiveCompare(keyword) == .orderedSame || text.contains(keyword)
            : text.localizedCaseInsensitiveContains(keyword)
    }

    private func filteredRows(_ node: SessionStore.GroupNode) -> [RowItem] {
        let keyword = ui.searchText
        let sessions = node.sessions.filter { matches($0.name, keyword: keyword) || matches($0.host, keyword: keyword) }
        let children = node.children.flatMap { filteredRows($0) }
        if sessions.isEmpty && children.isEmpty { return [] }
        return [RowItem(node: node, sessions: sessions, children: children)]
    }

    var body: some View {
        VStack(spacing: 0) {
            // 搜索框 + Xshell 风格过滤按钮（Aa 区分大小写 / .* 正则）
            HStack(spacing: 4) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("在会话中搜索", text: $ui.searchText)
                    .textFieldStyle(.plain)
                filterButton(title: "区分大小写", symbol: "a.circle", active: ui.caseSensitive) {
                    ui.caseSensitive.toggle()
                }
                filterButton(title: "正则表达式", symbol: "asterisk", active: ui.useRegex) {
                    ui.useRegex.toggle()
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .glassBar(cornerRadius: AppTheme.controlRadius)

            Divider()

            // 操作按钮行
            HStack(spacing: 6) {
                Button { onNewSession() } label: {
                    Label("新建", systemImage: "plus")
                }
                .buttonStyle(GlassButton())
                Button { onNewGroup() } label: {
                    Label("分组", systemImage: "folder.badge.plus")
                }
                .buttonStyle(GlassButton())
                Button { onImport() } label: {
                    Label("导入", systemImage: "square.and.arrow.down")
                }
                .buttonStyle(GlassButton())
                Button { onExport() } label: {
                    Label("导出", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(GlassButton())
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)

            Divider()

            // 会话树
            List(selection: $ui.selectedID) {
                if tree.isEmpty {
                    Text("暂无会话，点击「新建」开始")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding()
                } else {
                    ForEach(tree.flatMap { filteredRows($0) }) { item in
                        SidebarRow(item: item, connections: connections) { session in
                            switch session {
                            case .session(let s):
                                onOpenSession(s)
                            case .group:
                                break
                            }
                        } menu: { item in
                            AnyView(Menu(content: {
                                switch item {
                                case .session(let session):
                                    Button { onConnect(session) } label: { Label("连接", systemImage: "cable.connector") }
                                    Button { onEdit(session) } label: { Label("属性", systemImage: "gear") }
                                    Button { onDuplicate(session) } label: { Label("复制", systemImage: "copy") }
                                    Button { onRename(session) } label: { Label("重命名", systemImage: "pencil") }
                                    Divider()
                                    Button(role: .destructive) { onDelete(session) } label: { Label("删除", systemImage: "trash") }
                                case .group(let path):
                                    Button { onConnectGroup(path) } label: { Label("连接该组全部", systemImage: "cable.connector") }
                                    Button { onDisconnectGroup(path) } label: { Label("断开该组全部", systemImage: "power") }
                                }
                            }, label: { EmptyView() }))
                        }
                    }
                }
            }
            .listStyle(.plain)
            .frame(minHeight: 0)

            // Xshell 风格会话属性面板
            propertyPanel
        }
        .padding(8)
    }

    /// 当前选中的会话（用于属性面板）
    private var panelSession: Session? {
        guard let sel = ui.selectedID, sel.hasPrefix("session-") else { return nil }
        let raw = String(sel.dropFirst("session-".count))
        guard let uuid = UUID(uuidString: raw) else { return nil }
        return store.sessions.first { $0.id == uuid }
    }

    private var propertyPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            Divider()
            if let s = panelSession {
                propRow("名称", s.name)
                propRow("类型", "会话")
                propRow("主机", s.host.isEmpty ? "-" : s.host)
                propRow("协议", s.protocolKind.displayName)
                propRow("端口", String(s.port))
                propRow("用户", s.username.isEmpty ? "-" : s.username)
            } else {
                propRow("名称", "所有会话")
                propRow("类型", "文件夹")
                propRow("文件数", "\(store.sessions.count)")
            }
        }
        .font(.caption)
        .frame(height: 132)
    }

    private func propRow(_ key: String, _ value: String) -> some View {
        HStack(spacing: 4) {
            Text(key)
                .frame(width: 46, alignment: .leading)
                .foregroundStyle(.secondary)
            Text(value)
                .lineLimit(1)
                .foregroundStyle(.primary)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 3)
        .padding(.horizontal, 4)
    }

    private func filterButton(title: String, symbol: String, active: Bool,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(active ? AppTheme.accent : .secondary)
                .frame(width: 18, height: 18)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(title)
    }
}

enum SidebarSession {
    case session(Session)
    case group(String)
}

struct RowItem: Identifiable {
    let id: String
    let name: String
    let kind: SidebarSession
    var children: [RowItem]?

    init(node: SessionStore.GroupNode, sessions: [Session], children: [RowItem]) {
        self.id = node.id.isEmpty ? "root" : node.id
        self.name = node.name
        self.kind = .group(node.id)
        self.children = children.isEmpty && sessions.isEmpty ? nil : (children.isEmpty ? nil : children)
        // 会话作为叶子节点挂在分组下
        if !sessions.isEmpty {
            var all = children
            all.append(contentsOf: sessions.map { RowItem(session: $0) })
            self.children = all
        }
    }

    init(session: Session) {
        self.id = "session-\(session.id.uuidString)"
        self.name = session.name
        self.kind = .session(session)
        self.children = nil
    }
}

struct SidebarRow: View {
    let item: RowItem
    @ObservedObject var connections: ConnectionManager
    var onTap: (SidebarSession) -> Void
    var menu: (SidebarSession) -> AnyView

    var body: some View {
        Group {
            switch item.kind {
            case .session(let session):
                HStack {
                    Circle()
                        .fill(stateColor(session))
                        .frame(width: 8, height: 8)
                    Text(item.name)
                        .lineLimit(1)
                    Spacer()
                    Text("\(session.protocolKind.displayName)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .contextMenu { menu(.session(session)) }
                .onTapGesture { onTap(.session(session)) }
                .tag(item.id)
            case .group(let path):
                DisclosureGroup(isExpanded: .constant(true)) {
                    ForEach(item.children ?? []) { child in
                        SidebarRow(item: child, connections: connections, onTap: onTap, menu: menu)
                    }
                } label: {
                    Label(item.name, systemImage: "folder")
                        .font(.callout)
                }
                .tag(item.id)
            }
        }
    }

    private func stateColor(_ session: Session) -> Color {
        switch connections.state(id: session.id) {
        case .connected: return AppTheme.connected
        case .connecting: return AppTheme.connecting
        case .failed: return AppTheme.failed
        default: return AppTheme.idle
        }
    }
}
