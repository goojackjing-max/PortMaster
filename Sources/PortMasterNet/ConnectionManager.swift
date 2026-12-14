import Foundation
import Combine
import PortMasterCore

/// 会话流量统计
public struct Traffic: Equatable {
    public var rx: Int
    public var tx: Int
}

/// 连接总控：管理会话连接的建立、断开、状态与流量统计，支持批量命令执行。
/// 对应 Xshell 的连接状态栏与 MobaXterm 的批量执行能力。
@MainActor
public final class ConnectionManager: ObservableObject {

    @Published public private(set) var states: [UUID: ConnectionState] = [:]
    @Published public private(set) var traffic: [UUID: Traffic] = [:]

    private var processes: [UUID: SessionProcess] = [:]
    private var outputHandlers: [UUID: (Data) -> Void] = [:]

    public init() {}

    public func state(id: UUID) -> ConnectionState {
        states[id] ?? .idle
    }

    public func setState(_ state: ConnectionState, for id: UUID) {
        states[id] = state
    }

    // MARK: - 连接管理

    /// 打开交互式会话（SSH / Telnet）
    public func connect(_ session: Session) {
        guard session.protocolKind != .local, session.protocolKind != .serial else { return }
        setState(.connecting, for: session.id)
        traffic[session.id] = Traffic(rx: 0, tx: 0)

        let kind: SessionProcess.ProcessKind
        switch session.protocolKind {
        case .ssh: kind = .ssh(session)
        case .telnet: kind = .telnet(session)
        default: return
        }
        let process = SessionProcess(kind: kind)
        process.onOutput = { [weak self] data in
            guard let self else { return }
            if self.traffic[session.id] != nil {
                self.traffic[session.id]!.rx += data.count
            }
            self.outputHandlers[session.id]?(data)
        }
        process.onExit = { [weak self] _ in
            guard let self else { return }
            if self.processes[session.id] === process {
                self.processes.removeValue(forKey: session.id)
            }
            self.setState(.closed, for: session.id)
        }
        processes[session.id] = process
        try? process.start()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            guard let self else { return }
            if self.state(id: session.id) == .connecting {
                self.setState(.connected, for: session.id)
            }
        }
    }

    /// 向会话进程发送输入（终端键盘 / SFTP 命令）
    public func sendInput(_ data: Data, to id: UUID) {
        if traffic[id] != nil {
            traffic[id]!.tx += data.count
        }
        processes[id]?.send(data)
    }

    public func disconnect(id: UUID) {
        guard let process = processes[id] else { return }
        setState(.disconnecting, for: id)
        process.terminate()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            self?.setState(.closed, for: id)
        }
    }

    public func isConnected(_ id: UUID) -> Bool {
        states[id] == .connected
    }

    /// 底层进程（供 SFTP 面板等直接使用）
    public func process(id: UUID) -> SessionProcess? {
        processes[id]
    }

    /// 记录流量（供由 TerminalPanel 直接驱动的终端进程统计收发字节数）
    public func recordTraffic(_ data: Data, for id: UUID) {
        if traffic[id] != nil {
            traffic[id]!.rx += data.count
        }
    }

    /// 记录发送流量
    public func recordSentTraffic(_ data: Data, for id: UUID) {
        if traffic[id] != nil {
            traffic[id]!.tx += data.count
        }
    }

    /// 重置某会话的流量统计
    public func resetTraffic(for id: UUID) {
        traffic[id] = Traffic(rx: 0, tx: 0)
    }

    // MARK: - 输出订阅（供终端 / SFTP 面板消费）

    public func subscribeOutput(_ id: UUID, handler: @escaping (Data) -> Void) {
        outputHandlers[id] = handler
    }

    public func unsubscribeOutput(_ id: UUID) {
        outputHandlers[id] = nil
    }

    // MARK: - 批量执行（MobaXterm Multi-exec）

    /// 在多个会话上并发执行命令，结果按会话回调。
    public func runCommandOn(sessions: [Session], command: String,
                             onOutput: @escaping (Session, String) -> Void,
                             onDone: (() -> Void)? = nil) {
        let group = DispatchGroup()
        for session in sessions {
            guard session.protocolKind == .ssh else { continue }
            group.enter()
            let args = SessionProcess.sshArguments(session: session, command: command)
            let process = SessionProcess(kind: .shell(command: "/usr/bin/ssh", args: args, env: nil))
            process.onOutput = { data in
                if let text = String(data: data, encoding: .utf8) {
                    onOutput(session, text)
                }
            }
            process.onExit = { [weak self] _ in
                group.leave()
                self?.setState(.closed, for: session.id)
            }
            try? process.start()
        }
        group.notify(queue: .main) {
            onDone?()
        }
    }
}
