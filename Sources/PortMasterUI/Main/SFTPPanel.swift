import SwiftUI
import PortMasterCore
import PortMasterNet

/// SFTP 文件管理面板（对应 MobaXterm / Xshell 的 SFTP 文件浏览器）。
/// 基于系统 sftp 命令，支持目录浏览、上传/下载、删除、重命名、新建目录、权限修改。
@MainActor
final class SFTPBrowser: ObservableObject {
    @Published private(set) var entries: [SFTPClient.Entry] = []
    @Published var path = "~"
    @Published private(set) var message = ""
    @Published private(set) var busy = false

    @Published var selection: Set<String> = []
    @Published var renameEntry: SFTPClient.Entry?
    @Published var newFolderDialog = false
    @Published var removeDialog = false
    @Published var renameDialog = false
    @Published var folderName = ""
    @Published var renameName = ""

    private let client: SFTPClient?

    init(session: Session) {
        client = SFTPClient(session: session)
    }

    func refresh() {
        Task { await load() }
    }

    private func load() async {
        guard let client else { return }
        busy = true
        message = ""
        let result = await Task.detached(priority: .userInitiated) {
            let pwd = await client.currentPath()
            let list = await client.list()
            return (pwd, list)
        }.value
        path = result.0.isEmpty ? "~" : result.0
        entries = result.1
        busy = false
        message = entries.isEmpty ? "目录为空" : "\(entries.count) 项"
    }

    func changeDirectory(_ name: String) async {
        guard let client else { return }
        let target = name.hasPrefix("/") ? name : (path == "~" ? name : "\(path)/\(name)")
        let result = await Task.detached(priority: .userInitiated) {
            await client.changeDirectory(target)
            let pwd = await client.currentPath()
            let list = await client.list()
            return (pwd, list)
        }.value
        path = result.0.isEmpty ? "~" : result.0
        entries = result.1
    }

    func makeDirectory(_ name: String) async {
        guard let client else { return }
        busy = true
        message = ""
        let target = name.hasPrefix("/") ? name : "\(path)/\(name)"
        let out = await Task.detached(priority: .userInitiated) {
            await client.makeDirectory(target)
            return await client.list()
        }.value
        entries = out
        busy = false
        message = "目录已创建"
    }

    func removeEntry(_ entry: SFTPClient.Entry) async {
        guard let client else { return }
        busy = true
        message = ""
        let full = "\(path)/\(entry.name)"
        let out = await Task.detached(priority: .userInitiated) {
            entry.isDirectory ? await client.removeDirectory(full) : await client.remove(full)
            return await client.list()
        }.value
        entries = out
        busy = false
        message = "已删除 \(entry.name)"
    }

    func rename(_ entry: SFTPClient.Entry, to newName: String) async {
        guard let client else { return }
        busy = true
        message = ""
        let full = "\(path)/\(entry.name)"
        let target = newName.hasPrefix("/") ? newName : "\(path)/\(newName)"
        let out = await Task.detached(priority: .userInitiated) {
            await client.rename(full, to: target)
            return await client.list()
        }.value
        entries = out
        busy = false
        message = "已重命名为 \(newName)"
    }

    func changePermissions(_ entry: SFTPClient.Entry, mode: String) async {
        guard let client else { return }
        let full = "\(path)/\(entry.name)"
        await Task.detached(priority: .userInitiated) {
            _ = await client.changeMode(full, mode: mode)
        }.value
        message = "权限已修改：\(mode)"
    }

    /// 下载：通过系统 sftp 的 get 保存到用户指定位置
    func download(_ entry: SFTPClient.Entry) async {
        guard let client else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = entry.name
        panel.allowedContentTypes = [.item]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        busy = true
        message = "下载中…"
        let full = "\(path)/\(entry.name)"
        let out = await Task.detached(priority: .userInitiated) {
            await client.download(full, to: url.path)
            return "下载完成"
        }.value
        busy = false
        message = out
    }

    /// 上传：将本地文件复制到当前目录
    func upload() async {
        guard let client else { return }
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.item]
        guard panel.runModal() == .OK else { return }
        let urls = panel.urls
        busy = true
        message = "上传中…"
        var results: [String] = []
        for url in urls {
            let full = "\(path)/\(url.lastPathComponent)"
            let out = await Task.detached(priority: .userInitiated) {
                await client.upload(url.path, to: full)
                return url.lastPathComponent
            }.value
            results.append(out)
        }
        let list = await Task.detached(priority: .userInitiated) { await client.list() }.value
        entries = list
        busy = false
        message = "已上传 \(results.count) 个文件"
    }

    func close() {
        client?.close()
    }
}

struct SFTPPanel: View {
    @StateObject private var browser: SFTPBrowser

    init(session: Session) {
        _browser = StateObject(wrappedValue: SFTPBrowser(session: session))
    }

    var body: some View {
        VStack(spacing: 0) {
            // 路径栏
            HStack(spacing: 6) {
                Button {
                    Task { await browser.changeDirectory("..") }
                } label: {
                    Image(systemName: "chevron.left")
                }
                .buttonStyle(GlassButton())
                .disabled(browser.path == "~" || browser.busy)

                TextField("当前目录", text: $browser.path)
                    .textFieldStyle(.plain)
                    .onSubmit { Task { await browser.refresh() } }

                Button {
                    Task { await browser.refresh() }
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
                .buttonStyle(GlassButton())
                .disabled(browser.busy)

                Menu {
                    Button { Task { await browser.upload() } } label: { Label("上传…", systemImage: "arrow.up.arrow.down.brackets") }
                    Button { Task { browser.newFolderDialog = true } } label: { Label("新建文件夹", systemImage: "folder.badge.plus") }
                    Divider()
                    Button { Task { browser.removeDialog = true } } label: { Label("删除所选", systemImage: "trash") }
                    Button {
                        if let entry = browser.entries.first(where: { browser.selection.contains($0.id) }) {
                            browser.renameEntry = entry
                        }
                        browser.renameDialog = true
                    } label: { Label("重命名", systemImage: "pencil") }
                } label: {
                    Label("操作", systemImage: "ellipsis.circle")
                }
                .buttonStyle(GlassButton())
            }
            .padding(8)
            .glassBar(cornerRadius: AppTheme.controlRadius)

            Divider()

            // 文件列表
            List(selection: $browser.selection) {
                ForEach(browser.entries) { entry in
                    HStack {
                        Image(systemName: entry.isDirectory ? "folder.fill" : "doc")
                            .foregroundStyle(entry.isDirectory ? AppTheme.accent : .secondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.name).lineLimit(1)
                            Text("\(entry.permissions) · \(formatSize(entry.size)) · \(entry.modified)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .contextMenu {
                        if entry.isDirectory {
                            Button { Task { await browser.changeDirectory(entry.name) } } label: { Label("进入", systemImage: "folder") }
                        } else {
                            Button { Task { await browser.download(entry) } } label: { Label("下载", systemImage: "arrow.down.circle") }
                        }
                        Button { Task { await browser.removeEntry(entry) } } label: { Label("删除", systemImage: "trash") }
                        Button { browser.renameEntry = entry; browser.renameDialog = true } label: { Label("重命名", systemImage: "pencil") }
                    }
                    .onTapGesture {
                        if entry.isDirectory {
                            Task { await browser.changeDirectory(entry.name) }
                        }
                    }
                    .tag(entry.id)
                }
                .onDelete { offsets in
                    let removed = offsets.map { browser.entries[$0] }
                    Task {
                        for entry in removed { await browser.removeEntry(entry) }
                    }
                }
            }
            .listStyle(.plain)
            .frame(minHeight: 0)

            Divider()

            // 状态行
            HStack {
                Text(browser.message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if browser.busy {
                    ProgressView().controlSize(.small)
                }
            }
            .padding(8)
        }
        .alert("新建文件夹", isPresented: $browser.newFolderDialog) {
            TextField("文件夹名称", text: $browser.folderName)
            Button("创建") {
                let name = browser.folderName.trimmingCharacters(in: .whitespaces)
                guard !name.isEmpty else { return }
                Task { await browser.makeDirectory(name) }
            }
            Button("取消", role: .cancel) { }
        } message: {
            Text("在当前目录 \(browser.path) 下创建文件夹")
        }
        .alert("重命名", isPresented: $browser.renameDialog) {
            TextField("新名称", text: $browser.renameName)
            Button("重命名") {
                let name = browser.renameName.trimmingCharacters(in: .whitespaces)
                guard let entry = browser.renameEntry, !name.isEmpty else { return }
                Task { await browser.rename(entry, to: name) }
            }
            Button("取消", role: .cancel) { }
        } message: {
            Text("重命名 \(browser.renameEntry?.name ?? "")")
        }
        .alert("删除", isPresented: $browser.removeDialog) {
            Button("删除", role: .destructive) {
                let selected = browser.entries.filter { browser.selection.contains($0.id) }
                browser.selection.removeAll()
                Task {
                    for entry in selected { await browser.removeEntry(entry) }
                }
            }
            Button("取消", role: .cancel) { }
        } message: {
            Text("删除所选的 \(browser.selection.count) 项？此操作不可恢复")
        }
    }

    private func formatSize(_ bytes: Int64) -> String {
        if bytes < 1024 { return "\(bytes) B" }
        if bytes < 1024 * 1024 { return String(format: "%.1f KB", Double(bytes) / 1024) }
        return String(format: "%.1f MB", Double(bytes) / 1024 / 1024)
    }
}
