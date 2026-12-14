import Foundation
import PortMasterCore

/// 网络工具执行器：调用系统自带命令实现 MobaXterm 风格的网络诊断工具箱。
///  ping / traceroute / nslookup / dig / whois / nc 端口扫描 / netstat / curl。
@MainActor
public final class NetworkToolRunner: ObservableObject {
    @Published public var output = ""
    @Published public var running = false
    @Published public var lastTool: NetworkToolKind?

    private var process: Process?

    public init() {}

    public func run(tool: NetworkToolKind, target: String, port: String = "") {
        stop()
        lastTool = tool
        output = "▶ \(tool.displayName) \(tool.needsTarget ? target : "")\n"
        running = true

        let (path, args) = command(for: tool, target: target, port: port)
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        p.standardInput = nil

        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            if data.isEmpty {
                handle.readabilityHandler = nil
                return
            }
            if let text = String(data: data, encoding: .utf8) {
                DispatchQueue.main.async {
                    self?.output += text
                }
            }
        }
        p.terminationHandler = { [weak self] _ in
            DispatchQueue.main.async {
                self?.running = false
                self?.output += "\n✔ 完成\n"
            }
        }
        do {
            try p.run()
            process = p
        } catch {
            output += "✘ 启动失败：\(error.localizedDescription)\n"
            running = false
        }
    }

    public func stop() {
        guard let p = process, p.isRunning else { return }
        p.terminate()
        process = nil
        running = false
    }

    public func clear() {
        output = ""
        lastTool = nil
    }

    private func command(for tool: NetworkToolKind, target: String, port: String) -> (String, [String]) {
        switch tool {
        case .ping:
            return ("/sbin/ping", ["-c", "4", target])
        case .traceroute:
            return ("/usr/sbin/traceroute", [target])
        case .nslookup:
            return ("/usr/bin/nslookup", [target])
        case .dig:
            return ("/usr/bin/dig", [target])
        case .whois:
            return ("/usr/bin/whois", [target])
        case .portScan:
            let ports = port.isEmpty ? "20,21,22,23,25,53,80,110,143,443,465,587,993,995,3306,3389,8080" : port
            let script = """
            for p in $(echo \(ports) | tr ',' ' '); do
              nc -z -G 1 \(target) $p >/dev/null 2>&1 && echo "开放: $p"
            done
            echo "扫描完成"
            """
            return ("/bin/zsh", ["-c", script])
        case .netstat:
            return ("/usr/sbin/netstat", ["-an", "-p", "tcp"])
        case .httpHeader:
            let url = target.hasPrefix("http://") || target.hasPrefix("https://") ? target : "https://\(target)"
            return ("/usr/bin/curl", ["-sS", "-I", "-L", "--max-time", "10", url])
        case .finger:
            return ("/usr/bin/finger", [target])
        case .wget:
            return ("/usr/bin/curl", ["-sS", "-L", "--max-time", "20", target])
        case .dnsLookup:
            return ("/usr/bin/dig", [target, "ANY"])
        }
    }
}
