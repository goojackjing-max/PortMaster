import Foundation
import Darwin

/// 串口终端（对应 Xshell / MobaXterm 的 Serial 会话）。
/// 基于 POSIX termios，通过 /dev/cu.* 或 /dev/tty.* 设备通信。
public final class SerialPort: @unchecked Sendable {

    public struct Config: Sendable {
        public var path: String
        public var baudRate: Int
        public var dataBits: Int       // 7 / 8
        public var stopBits: Int       // 1 / 2
        public var parity: Parity      // none / even / odd
        public var flowControl: Bool

        public init(path: String, baudRate: Int = 9600, dataBits: Int = 8,
                    stopBits: Int = 1, parity: Parity = .none, flowControl: Bool = false) {
            self.path = path
            self.baudRate = baudRate
            self.dataBits = dataBits
            self.stopBits = stopBits
            self.parity = parity
            self.flowControl = flowControl
        }
    }

    public enum Parity: String, Sendable {
        case none = "无"
        case even = "偶"
        case odd = "奇"
    }

    private var fd: Int32 = -1
    private var readSource: DispatchSourceRead?
    private let ioQueue = DispatchQueue(label: "portmaster.serial.io")

    public var onData: ((Data) -> Void)?
    public var onDisconnected: (() -> Void)?

    public init() {}

    /// 扫描系统串口设备（/dev/cu.* 优先，其次 /dev/tty.*）
    public static func listPorts() -> [String] {
        var ports: [String] = []
        let fm = FileManager.default
        guard let entries = try? fm.contentsOfDirectory(atPath: "/dev") else { return [] }
        for entry in entries {
            if entry.hasPrefix("cu.") || entry.hasPrefix("tty.") {
                if !entry.hasPrefix(".") && !entry.hasPrefix("wd") {
                    ports.append("/dev/" + entry)
                }
            }
        }
        return ports.sorted { $0 > $1 }
    }

    public func isOpen() -> Bool {
        fd >= 0
    }

    public func open(config: Config) throws {
        close()
        let path = config.path
        fd = Darwin.open(path, O_RDWR | O_NOCTTY | O_NONBLOCK)
        if fd < 0 {
            throw NSError(domain: "SerialPort", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "无法打开串口 \(path)：请检查设备权限（可能需要加入访达/终端的例外或授予访问）"])
        }

        var termios = termios()
        // 原始模式
        _ = tcgetattr(fd, &termios)
        cfmakeraw(&termios)

        // 波特率
        let speed = SerialPort.baudRate(config.baudRate)
        if speed == 0 {
            throw NSError(domain: "SerialPort", code: 2,
                          userInfo: [NSLocalizedDescriptionKey: "不支持的波特率：\(config.baudRate)"])
        }
        _ = cfsetispeed(&termios, speed)
        _ = cfsetospeed(&termios, speed)

        // 数据位 / 停止位 / 校验
        let bits: tcflag_t = config.dataBits == 7 ? UInt(CS7) : UInt(CS8)
        termios.c_cflag &= ~UInt(CSIZE)
        termios.c_cflag |= bits
        if config.stopBits == 2 {
            termios.c_cflag |= UInt(CSTOPB)
        } else {
            termios.c_cflag &= ~UInt(CSTOPB)
        }
        switch config.parity {
        case .none:
            termios.c_cflag &= ~(UInt(PARENB) | UInt(PARODD))
        case .even:
            termios.c_cflag |= UInt(PARENB)
            termios.c_cflag &= ~UInt(PARODD)
        case .odd:
            termios.c_cflag |= UInt(PARENB) | UInt(PARODD)
        }
        termios.c_cflag |= (UInt(CLOCAL) | UInt(CREAD))
        termios.c_cc.0 = 0   // VMIN
        termios.c_cc.1 = 0   // VTIME

        // 流控
        if config.flowControl {
            termios.c_cflag |= UInt(CRTSCTS)
        } else {
            termios.c_cflag &= ~UInt(CRTSCTS)
        }

        _ = tcsetattr(fd, TCSANOW, &termios)
        _ = tcflush(fd, TCIOFLUSH)

        // 异步读取
        let source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: ioQueue)
        source.setEventHandler { [weak self] in
            self?.readAvailable()
        }
        source.setCancelHandler { [weak self] in
            self?.readSource = nil
        }
        readSource = source
        source.resume()
    }

    private func readAvailable() {
        var buffer = [UInt8](repeating: 0, count: 4096)
        let n = read(fd, &buffer, buffer.count)
        if n > 0 {
            let data = Data(buffer[0..<n])
            DispatchQueue.main.async { [weak self] in
                self?.onData?(data)
            }
        } else if n == 0 {
            // 设备断开
            DispatchQueue.main.async { [weak self] in self?.onDisconnected?() }
            close()
        }
    }

    public func write(_ data: Data) {
        guard fd >= 0 else { return }
        data.withUnsafeBytes { raw in
            _ = Darwin.write(fd, raw.baseAddress, raw.count)
        }
    }

    public func close() {
        readSource?.cancel()
        readSource = nil
        if fd >= 0 {
            Darwin.close(fd)
            fd = -1
        }
    }

    deinit {
        close()
    }

    private static func baudRate(_ rate: Int) -> speed_t {
        switch rate {
        case 1200: return UInt(B1200)
        case 2400: return UInt(B2400)
        case 4800: return UInt(B4800)
        case 9600: return UInt(B9600)
        case 19200: return UInt(B19200)
        case 38400: return UInt(B38400)
        case 57600: return UInt(B57600)
        case 115200: return UInt(B115200)
        case 230400: return UInt(B230400)
        default: return 0
        }
    }
}
