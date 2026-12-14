import Foundation
import PortMasterCore

/// 统一命令进程封装：用于 SSH / Telnet / SFTP 会话。
/// stdout 与 stderr 合并后通过回调输出，stdin 可写入，支持终止与退出码。
public final class SessionProcess: @unchecked Sendable {

    public enum ProcessKind {
        case ssh(Session)
        case telnet(Session)
        case sftp(Session)
        case shell(command: String, args: [String], env: [String: String]?)

        public var executable: String {
            switch self {
            case .ssh: return "/usr/bin/ssh"
            case .sftp: return "/usr/bin/sftp"
            case .telnet: return "/usr/bin/telnet"
            case .shell(let command, _, _): return command
            }
        }

        public var arguments: [String] {
            switch self {
            case .ssh(let s): return SessionProcess.sshArguments(session: s)
            case .sftp(let s): return SessionProcess.sftpArguments(session: s)
            case .telnet(let s):
                return ["telnet", s.host, String(s.port)]
            case .shell(_, let args, _): return args
            }
        }

        public var environment: [String: String]? {
            switch self {
            case .shell(_, _, let env): return env
            default: return nil
            }
        }
    }

    private let process = Process()
    private let outputQueue = DispatchQueue(label: "portmaster.process.output")
    private var readHandle: DispatchIO?
    private var writeHandle: FileHandle?
    private var terminated = false

    public var onOutput: ((Data) -> Void)?
    public var onExit: ((Int32?) -> Void)?

    public let kind: ProcessKind

    public init(kind: ProcessKind) {
        self.kind = kind
    }

    public static func sshArguments(session: Session, command: String? = nil) -> [String] {
        var args = ["ssh", "-tt"]
        if session.protocolKind != .ssh {
            // SFTP 复用 ssh 传输，但用 sftp 命令更合适，这里仅用于 ssh 会话
        }
        if session.port > 0 { args += ["-p", String(session.port)] }
        // 认证方式
        if session.authMethod == .publicKey, let key = session.privateKeyPath, !key.isEmpty {
            args += ["-i", key]
            if let pass = session.passphrase, !pass.isEmpty {
                // 口令短语通过环境变量提供给 ssh-agent 解密流程（ssh 本身不直接读该变量，
                // 留作提示；用户可用 ssh-add 预先加载）
            }
        }
        if session.useAgent { args += ["-A"] }
        // 超时
        if session.connectTimeout > 0 {
            args += ["-o", "ConnectTimeout=\(session.connectTimeout)"]
        }
        // 主机密钥策略
        let policy = session.hostKeyPolicy
        if policy == "reject" {
            args += ["-o", "StrictHostKeyChecking=yes"]
        } else if policy == "accept" {
            args += ["-o", "StrictHostKeyChecking=no", "-o", "UserKnownHostsFile=/dev/null"]
        } else if policy == "accept-new" {
            args += ["-o", "StrictHostKeyChecking=accept-new"]
        }
        // X11 转发
        if session.x11Forward { args += ["-X"] }
        // 端口转发（Xshell 隧道）
        for rule in session.forwards where rule.enabled {
            if let arg = rule.toSSHArgument() {
                args += arg.split(separator: " ").map(String.init)
            }
        }
        // 目标
        let target = session.username.isEmpty ? session.host : "\(session.username)@\(session.host)"
        if let command, !command.isEmpty {
            args += [target, command]
        } else {
            args += [target]
        }
        return args
    }

    public static func sftpArguments(session: Session) -> [String] {
        var args = ["sftp"]
        if session.port > 0 { args += ["-P", String(session.port)] }
        if session.authMethod == .publicKey, let key = session.privateKeyPath, !key.isEmpty {
            args += ["-i", key]
        }
        let target = session.username.isEmpty ? session.host : "\(session.username)@\(session.host)"
        args.append(target)
        return args
    }

    public func start() throws {
        process.executableURL = URL(fileURLWithPath: kind.executable)
        process.arguments = kind.arguments
        if let env = kind.environment {
            process.environment = env
        }
        let outPipe = Pipe()
        let errPipe = Pipe()
        let inPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe
        process.standardInput = inPipe
        try process.run()

        let stdoutHandle = outPipe.fileHandleForReading
        let stderrHandle = errPipe.fileHandleForReading
        let writeHandle = inPipe.fileHandleForWriting
        self.writeHandle = writeHandle

        let group = DispatchGroup()
        group.enter()
        let qos = DispatchQoS.userInitiated

        readIO(handle: stdoutHandle, group: group)
        readIO(handle: stderrHandle, group: group)

        DispatchQueue.global(qos: qos.qosClass).async {
            _ = group.wait(timeout: .distantFuture)
            self.terminated = true
            self.onExit?(self.process.terminationStatus)
        }
    }

    private func readIO(handle: FileHandle, group: DispatchGroup) {
        handle.readabilityHandler = { [weak self] fh in
            let data = fh.availableData
            if data.isEmpty {
                fh.readabilityHandler = nil
                group.leave()
            } else if let self {
                DispatchQueue.main.async { self.onOutput?(data) }
            }
        }
    }

    /// 向进程 stdin 写入数据（用户键盘输入 / SFTP 命令）
    public func send(_ data: Data) {
        guard !terminated else { return }
        outputQueue.async { [writeHandle] in
            try? writeHandle?.write(data)
        }
    }

    public func send(_ text: String) {
        send(Data(text.utf8))
    }

    public func terminate() {
        guard !terminated, process.isRunning else { return }
        process.terminate()
    }

    public func isRunning() -> Bool {
        process.isRunning
    }
}
