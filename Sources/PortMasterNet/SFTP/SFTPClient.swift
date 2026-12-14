import Foundation
import PortMasterCore

/// SFTP 客户端：基于系统 sftp 命令的交互式封装。
/// 提供目录浏览、上传/下载、删除、重命名、新建目录、权限修改等能力（对应 MobaXterm SFTP 文件管理）。
public final class SFTPClient: @unchecked Sendable {

    public struct Entry: Identifiable, Hashable, Sendable {
        public let id: String
        public let name: String
        public let isDirectory: Bool
        public let permissions: String
        public let size: Int64
        public let modified: String

        public init(name: String, isDirectory: Bool, permissions: String,
                    size: Int64, modified: String) {
            self.id = name
            self.name = name
            self.isDirectory = isDirectory
            self.permissions = permissions
            self.size = size
            self.modified = modified
        }
    }

    private let process: SessionProcess
    private let prompt = "sftp> "
    private var buffer = ""
    private var continuation: CheckedContinuation<String, Never>?

    public init(session: Session) {
        process = SessionProcess(kind: .sftp(session))
        process.onOutput = { [weak self] data in
            self?.handleOutput(data)
        }
        try? process.start()
    }

    private func handleOutput(_ data: Data) {
        buffer.append(String(data: data, encoding: .utf8) ?? "")
        if buffer.hasSuffix(prompt) {
            let content = String(buffer.dropLast(prompt.count))
            buffer = ""
            let cont = continuation
            continuation = nil
            cont?.resume(returning: content)
        }
    }

    /// 执行一条 sftp 命令并等待输出（不含提示符）
    public func run(_ command: String) async -> String {
        // 若上一条命令的响应尚未消费，先释放其 continuation
        if let pending = continuation {
            pending.resume(returning: "")
            continuation = nil
        }
        return await withCheckedContinuation { cont in
            continuation = cont
            buffer = ""
            process.send(command + "\n")
        }
    }

    // MARK: - 目录浏览

    public func list(_ path: String? = nil) async -> [Entry] {
        let cmd = path == nil ? "ls" : "ls \(path!)"
        let out = await run(cmd)
        return Self.parseLs(out)
    }

    public func currentPath() async -> String {
        let out = await run("pwd")
        return out.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public func changeDirectory(_ path: String) async -> String {
        return await run("cd \(path)")
    }

    // MARK: - 文件操作

    public func makeDirectory(_ path: String) async -> String {
        return await run("mkdir \(path)")
    }

    public func remove(_ path: String) async -> String {
        return await run("rm \(path)")
    }

    public func removeDirectory(_ path: String) async -> String {
        return await run("rmdir \(path)")
    }

    public func rename(_ from: String, to: String) async -> String {
        return await run("rename \(from) \(to)")
    }

    public func changeMode(_ path: String, mode: String) async -> String {
        return await run("chmod \(mode) \(path)")
    }

    /// 下载：将远程文件保存到本地
    public func download(_ remotePath: String, to localPath: String) async -> String {
        return await run("get \(remotePath) \(localPath)")
    }

    /// 上传：将本地文件复制到远程
    public func upload(_ localPath: String, to remotePath: String) async -> String {
        return await run("put \(localPath) \(remotePath)")
    }

    public func close() {
        process.send("bye\n")
        process.terminate()
    }

    // MARK: - 解析

    /// 解析 sftp `ls` 输出（兼容 OpenSSH sftp 的 ls -l 风格输出）
    public static func parseLs(_ text: String) -> [Entry] {
        var entries: [Entry] = []
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            let line = line.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, !line.hasPrefix("sftp") else { continue }
            let parts = line.split(separator: " ", maxSplits: 6, omittingEmptySubsequences: true)
            if parts.count < 6 { continue }
            let perm = String(parts[0])
            let isDir = perm.hasPrefix("d")
            let size = Int64(parts[4]) ?? 0
            let modified = String(parts[5])
            // parts[5] 是日期时间，名称从 parts[6] 开始；若仅 6 段则把末段当名称（老版本格式）
            let namePart = parts.count >= 7 ? String(parts[6]) : String(parts[5])
            entries.append(Entry(name: namePart, isDirectory: isDir,
                                 permissions: perm, size: size, modified: modified))
        }
        return entries
    }
}
