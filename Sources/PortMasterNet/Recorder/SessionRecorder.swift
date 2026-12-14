import Foundation

/// 会话录制 / 日志（融合 Xshell 日志记录与 MobaXterm 会话录制）。
/// 按行缓冲输出，每行附加时间戳写入日志文件。
public final class SessionRecorder: @unchecked Sendable {

    private let url: URL
    private let lock = NSLock()
    private var handle: FileHandle?
    private var buffer = Data()
    private var startedAt: Date

    public init(url: URL) {
        self.url = url
        self.startedAt = Date()
        if !FileManager.default.fileExists(atPath: url.path) {
            FileManager.default.createFile(atPath: url.path, contents: nil)
        }
        handle = try? FileHandle(forWritingTo: url)
    }

    public func append(_ data: Data) {
        lock.lock()
        defer { lock.unlock() }
        guard let handle else { return }
        buffer.append(data)
        // 按行切分，保留不完整行在缓冲区
        while let range = buffer.range(of: Data([0x0A])) {
            let line = buffer.subdata(in: buffer.startIndex..<range.lowerBound)
            buffer.removeSubrange(buffer.startIndex...range.lowerBound)
            writeLine(line)
        }
    }

    public func flush() {
        lock.lock()
        defer { lock.unlock() }
        if !buffer.isEmpty {
            writeLine(buffer)
            buffer.removeAll(keepingCapacity: true)
        }
    }

    private func writeLine(_ line: Data) {
        guard let handle else { return }
        let ts = Self.timestamp(date: startedAt)
        var out = "[\(ts)] ".data(using: .utf8)!
        out.append(line)
        out.append(Data([0x0A]))
        try? handle.write(out)
    }

    public func close() {
        flush()
        lock.lock()
        try? handle?.close()
        handle = nil
        lock.unlock()
    }

    private static func timestamp(date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return f.string(from: date)
    }
}
