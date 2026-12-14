import Foundation

/// 会话导入导出：
/// - 导出 Xshell 会话文件（.xsh，XML 格式）
/// - 导入 Xshell .xsh
/// - 导出/导入 MobaXterm 会话文件（.msession，Key=Value 文本）
/// - 导入/导出 PortMaster 原生 JSON
public enum SessionImportExport {

    // MARK: - Xshell

    /// 导出为 Xshell 风格的 XML（.xsh）
    public static func exportXshell(sessions: [Session], to url: URL) throws {
        var xml = XML
        xml += "<sessions>\n"
        for s in sessions {
            xml += "  <session>\n"
            xml += "    <name>\(esc(s.name))</name>\n"
            xml += "    <protocol>\(s.protocolKind.rawValue)</protocol>\n"
            if s.protocolKind != .local {
                xml += "    <host>\(esc(s.host))</host>\n"
                xml += "    <port>\(s.port)</port>\n"
            }
            xml += "    <user>\(esc(s.username))</user>\n"
            xml += "    <authMethod>\(s.authMethod.rawValue)</authMethod>\n"
            xml += "    <password>\(esc(s.password))</password>\n"
            if let key = s.privateKeyPath {
                xml += "    <privateKeyPath>\(esc(key))</privateKeyPath>\n"
            }
            if s.useAgent { xml += "    <useAgent>1</useAgent>\n" }
            xml += "    <hostKeyPolicy>\(esc(s.hostKeyPolicy))</hostKeyPolicy>\n"
            xml += "    <timeout>\(s.connectTimeout)</timeout>\n"
            xml += "    <group>\(esc(s.groupPath))</group>\n"
            xml += "    <fontSize>\(s.fontSize)</fontSize>\n"
            xml += "    <colorScheme>\(esc(s.colorScheme))</colorScheme>\n"
            xml += "    <x11Forward>\(s.x11Forward ? 1 : 0)</x11Forward>\n"
            xml += "    <recordLog>\(s.recordLog ? 1 : 0)</recordLog>\n"
            xml += "    <comment>\(esc(s.comment))</comment>\n"
            for f in s.forwards where f.enabled {
                xml += "    <tunnel type=\"\(f.type.rawValue)\" listen=\(f.listenPort) dstHost=\"\(esc(f.destinationHost))\" dstPort=\(f.destinationPort)\"/>\n"
            }
            xml += "  </session>\n"
        }
        xml += "</sessions>\n"
        try xml.write(to: url, atomically: true, encoding: .utf8)
    }

    /// 导入 Xshell .xsh（宽松解析：兼容不同版本标签命名）
    public static func importXshell(from url: URL) throws -> [Session] {
        guard let data = try? Data(contentsOf: url) else {
            return []
        }
        // 用 XMLParser 容错解析
        let parser = XMLParser(data: data)
        let reader = XshellXMLReader()
        parser.delegate = reader
        parser.parse()
        return reader.sessions
    }

    private final class XshellXMLReader: NSObject, XMLParserDelegate {
        private(set) var sessions: [Session] = []
        private var currentName: String?
        private var tags: [String: String] = [:]
        private var inSession = false

        func parser(_ parser: XMLParser, didStartElement elementName: String,
                    namespaceURI: String?, qualifiedName qName: String?,
                    attributes attributeDict: [String: String] = [:]) {
            if elementName == "session" {
                inSession = true
                tags = [:]
            } else if inSession, let attr = attributeDict["type"] {
                // tunnel 行属性已在 attributeDict，暂存
                tags["__tunnel_type"] = attr
            }
            currentName = elementName
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            guard let name = currentName else { return }
            let key = name.lowercased()
            if tags[key] == nil { tags[key] = string.trimmingCharacters(in: .whitespacesAndNewlines) }
        }

        func parser(_ parser: XMLParser, didEndElement elementName: String,
                    namespaceURI: String?, qualifiedName qName: String?) {
            currentName = nil
            if elementName == "session" {
                if let session = makeSession(tags: tags) { sessions.append(session) }
                inSession = false
                tags = [:]
            }
        }

        private func makeSession(tags: [String: String]) -> Session? {
            let protocolRaw = (tags["protocol"] ?? "ssh").lowercased()
            let protocolKind: SessionProtocolKind
            switch protocolRaw {
            case "ssh": protocolKind = .ssh
            case "sftp": protocolKind = .sftp
            case "telnet": protocolKind = .telnet
            case "serial": protocolKind = .serial
            case "tcp", "raw", "smtp", "ftp", "rlogin": protocolKind = .tcp
            default: protocolKind = .ssh
            }
            let name = tags["name"] ?? tags["sessionname"] ?? "导入的会话"
            let host = tags["host"] ?? tags["servername"] ?? tags["server"] ?? ""
            let port = Int(tags["port"] ?? "") ?? (protocolKind == .ssh ? 22 : 23)
            let username = tags["user"] ?? tags["username"] ?? ""
            let password = tags["password"] ?? ""
            let authRaw = (tags["authmethod"] ?? tags["auth"] ?? "password").lowercased()
            let authMethod: AuthMethod
            switch authRaw {
            case "publickey", "key", "pubkey": authMethod = .publicKey
            case "keyboard-interactive", "keyboardinteractive": authMethod = .keyboardInteractive
            case "none": authMethod = .none
            default: authMethod = .password
            }
            var session = Session(
                name: name,
                protocolKind: protocolKind,
                host: host,
                port: port,
                username: username,
                password: password,
                authMethod: authMethod,
                privateKeyPath: tags["privatekeypath"] ?? tags["keypath"],
                passphrase: tags["passphrase"],
                useAgent: tags["useagent"] == "1" || tags["useagent"] == "true",
                hostKeyPolicy: tags["hostkeypolicy"] ?? "accept-new",
                connectTimeout: Int(tags["timeout"] ?? "") ?? 15,
                groupPath: tags["group"] ?? tags["grouppath"] ?? "",
                fontSize: Double(tags["fontsize"] ?? "") ?? 13,
                colorScheme: tags["colorscheme"] ?? "dark",
                x11Forward: tags["x11forward"] == "1" || tags["x11forward"] == "true",
                recordLog: tags["recordlog"] == "1" || tags["recordlog"] == "true",
                comment: tags["comment"] ?? ""
            )
            // 解析隧道（可能以属性或子元素形式出现，这里支持属性形式）
            var forwards: [PortForwardRule] = []
            if let t = tags["__tunnel_type"] {
                let listen = Int(tags["listen"] ?? tags["__tunnel_listen"] ?? "0") ?? 0
                let dstHost = tags["dsthost"] ?? tags["__tunnel_dsthost"] ?? ""
                let dstPort = Int(tags["dstport"] ?? tags["__tunnel_dstport"] ?? "0") ?? 0
                let type = ForwardType(rawValue: t) ?? .local
                forwards.append(PortForwardRule(type: type, listenPort: listen,
                    destinationHost: dstHost, destinationPort: dstPort))
            }
            session.forwards = forwards
            return session
        }
    }

    // MARK: - MobaXterm

    /// 导出为 MobaXterm .msession 文本格式
    public static func exportMobaXterm(sessions: [Session], to url: URL) throws {
        var lines: [String] = ["# PortMaster 导出 - MobaXterm 会话格式"]
        for s in sessions {
            lines.append("Session.name=\(s.name)")
            lines.append("Session.protocol=\(s.protocolKind.rawValue)")
            if s.protocolKind != .local {
                lines.append("Session.host=\(s.host)")
                lines.append("Session.port=\(s.port)")
            }
            lines.append("Session.username=\(s.username)")
            lines.append("Session.password=\(s.password)")
            lines.append("Session.auth=\(s.authMethod.rawValue)")
            if let key = s.privateKeyPath { lines.append("Session.privatekey=\(key)") }
            lines.append("Session.group=\(s.groupPath)")
            lines.append("Session.timeout=\(s.connectTimeout)")
            lines.append("")
        }
        try lines.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
    }

    /// 导入 MobaXterm .msession
    public static func importMobaXterm(from url: URL) throws -> [Session] {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        var dict: [String: String] = [:]
        for line in text.split(separator: "\n") {
            let line = line.trimmingCharacters(in: .whitespaces)
            guard line.contains("="), let range = line.firstIndex(of: "=") else { continue }
            let key = String(line[..<range]).lowercased()
            let value = String(line[line.index(after: range)...])
            dict[key] = value
        }
        // MobaXterm 多会话用分节，这里按 Session.xxx 键聚合（单文件通常为单会话；多会话以重复键取最后，
        // 为兼容多会话，按空行分块解析）
        var result: [Session] = []
        let blocks = text.split(separator: "\n\n", omittingEmptySubsequences: false)
        for block in blocks {
            var d: [String: String] = [:]
            for line in block.split(separator: "\n") {
                let line = line.trimmingCharacters(in: .whitespaces)
                guard line.contains("="), let range = line.firstIndex(of: "=") else { continue }
                let key = String(line[..<range]).lowercased()
                d[key] = String(line[line.index(after: range)...])
            }
            guard !d.isEmpty else { continue }
            let protocolRaw = (d["session.protocol"] ?? "ssh").lowercased()
            let protocolKind: SessionProtocolKind
            switch protocolRaw {
            case "ssh": protocolKind = .ssh
            case "sftp": protocolKind = .sftp
            case "telnet": protocolKind = .telnet
            case "serial": protocolKind = .serial
            case "ftp": protocolKind = .tcp
            default: protocolKind = .ssh
            }
            let authRaw = d["session.auth"] ?? "password"
            let authMethod = AuthMethod(rawValue: authRaw) ?? .password
            var session = Session(
                name: d["session.name"] ?? "导入的会话",
                protocolKind: protocolKind
            )
            session.host = d["session.host"] ?? ""
            session.port = Int(d["session.port"] ?? "") ?? (protocolKind == .ssh ? 22 : 23)
            session.username = d["session.username"] ?? ""
            session.password = d["session.password"] ?? ""
            session.authMethod = authMethod
            session.privateKeyPath = d["session.privatekey"]
            session.groupPath = d["session.group"] ?? ""
            session.connectTimeout = Int(d["session.timeout"] ?? "") ?? 15
            result.append(session)
        }
        return result
    }

    // MARK: - JSON

    public static func exportJSON(sessions: [Session], to url: URL) throws {
        let data = try JSONEncoder().encode(sessions)
        try data.write(to: url)
    }

    public static func importJSON(from url: URL) throws -> [Session] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        return try JSONDecoder().decode([Session].self, from: data)
    }

    private static func esc(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    private static let XML = """
    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
    """
}
