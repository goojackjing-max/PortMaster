import SwiftUI
import AppKit
import PortMasterCore

// MARK: - 配色方案面板（Xshell「配色方案」/ MobaXterm「Color scheme」带色块）

struct ThemePaletteView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: SessionStore
    /// 本地选中态：保证点击后卡片高亮立即刷新，不依赖 ObservableObject 的异步合并
    @StateObject private var selection = ThemeSelectionState()

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                IconBadge(systemImage: "paintpalette", size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text("终端配色方案").font(.title3.weight(.semibold))
                    Text("点击色块即时切换当前所有终端的配色").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
            }

            ScrollView {
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(TerminalThemeLibrary.all) { theme in
                        ThemePaletteCard(theme: theme, selected: selection.themeID == theme.id) {
                            selection.themeID = theme.id
                            store.settings.terminalTheme = theme.id
                            store.save()
                            // 显式广播：所有存活终端立即换色
                            NotificationCenter.default.post(
                                name: .terminalThemeDidChange, object: theme)
                        }
                    }
                }
            }

            HStack {
                Text("色块从左到右：背景 · 前景 · 光标 · ANSI 8 色").font(.caption2).foregroundStyle(.tertiary)
                Spacer()
                Button("完成") { store.save(); dismiss() }.buttonStyle(ProminentGlassButton())
            }
        }
        .padding(20)
        .frame(width: 720, height: 560)
        .onAppear { selection.themeID = store.settings.terminalTheme }
    }
}

@MainActor
final class ThemeSelectionState: ObservableObject {
    @Published var themeID: String = "xshell"
}

private struct ThemePaletteCard: View {
    let theme: TerminalTheme
    let selected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 10) {
                // 终端预览：用主题真实配色渲染一段示例文本
                ZStack(alignment: .topLeading) {
                    Color(hex: theme.background)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("user@host:~$ ls -la")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(Color(hex: theme.ansi[2]))
                        Text("drwxr-xr-x  project")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(Color(hex: theme.foreground))
                        Text("error: connection failed")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(Color(hex: theme.ansi[1]))
                        Text("user@host:~$ ▌")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(Color(hex: theme.cursor))
                    }
                    .padding(10)
                }
                .frame(height: 88)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(selected ? AppTheme.accent : Color.white.opacity(0.12), lineWidth: selected ? 2 : 1))

                HStack(spacing: 6) {
                    Text(theme.name).font(.subheadline.weight(selected ? .semibold : .regular))
                    Spacer()
                    // 16 色 ANSI 色块条
                    HStack(spacing: 0) {
                        ForEach(Array(theme.ansi.enumerated()), id: \.offset) { _, hex in
                            Color(hex: hex).frame(width: 5, height: 12)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 2))
                    if selected {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(AppTheme.accent)
                    }
                }
            }
            .padding(10)
            .glassPanel(cornerRadius: AppTheme.controlRadius)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 系统监控（MobaXterm「System monitor」CPU / 内存 / 进程 / 磁盘）

@MainActor
final class SystemMonitorState: ObservableObject {
    @Published var cpuUsage: Double = 0
    @Published var memoryUsed: Double = 0
    @Published var memoryTotal: Double = 0
    @Published var diskUsed: Double = 0
    @Published var diskTotal: Double = 0
    @Published var processes: [ProcessInfo] = []
    @Published var history: [Double] = Array(repeating: 0, count: 40)

    struct ProcessInfo: Identifiable {
        let id = UUID()
        var pid: Int32
        var name: String
        var cpu: Double
    }

    private var timer: Timer?

    func start() {
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
    }

    func stop() { timer?.invalidate(); timer = nil }

    func refresh() {
        // 内存：读取 vm_stat 获取已用页数
        let mem = runCommand("/bin/sh", ["-c", "vm_stat | awk '/Pages active/{print $3}'"])
        let pages = Double(mem.replacingOccurrences(of: ".", with: "")) ?? 0
        memoryUsed = pages * 4096 / 1024 / 1024
        memoryTotal = Double(Foundation.ProcessInfo.processInfo.physicalMemory) / 1024 / 1024

        // CPU 使用率：从 top 采样
        let out = runCommand("/bin/sh", ["-c", "top -l 2 -n 0 | grep 'CPU usage' | tail -1"])
        if let match = out.range(of: #"(\d+\.\d+)% user"#, options: .regularExpression) {
            let str = out[match].dropLast(7)
            cpuUsage = Double(str) ?? 0
        }
        history.append(cpuUsage)
        if history.count > 40 { history.removeFirst() }

        // 磁盘
        let df = runCommand("/bin/sh", ["-c", "df -k / | tail -1"])
        let parts = df.split(whereSeparator: { $0 == " " }).map(String.init)
        if parts.count >= 4 {
            diskTotal = (Double(parts[1]) ?? 0) / 1024 / 1024
            diskUsed = (Double(parts[2]) ?? 0) / 1024 / 1024
        }

        // Top 进程
        let ps = runCommand("/bin/sh", ["-c", "ps -Ao pid,comm,%cpu -r | head -12"])
        processes = ps.split(separator: "\n").dropFirst().compactMap { line in
            let p = line.split(whereSeparator: { $0 == " " }).map(String.init)
            guard p.count >= 3, let pid = Int32(p[0]), let cpu = Double(p[2]) else { return nil }
            return ProcessInfo(pid: pid, name: p[1], cpu: cpu)
        }
    }

    private func runCommand(_ path: String, _ args: [String]) -> String {
        let task = Process()
        task.launchPath = path
        task.arguments = args
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = Pipe()
        try? task.run()
        return String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    }
}

// 避免与 Swift 的 ProcessInfo 命名冲突
private typealias ProcessInfo0 = Foundation.ProcessInfo

struct SystemMonitorView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var monitor = SystemMonitorState()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                IconBadge(systemImage: "chart.xyaxis.line", size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text("系统监控").font(.title3.weight(.semibold))
                    Text("本机 CPU / 内存 / 磁盘 / 进程实时状态").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                MetricCard(title: "CPU", value: String(format: "%.1f%%", monitor.cpuUsage),
                           progress: monitor.cpuUsage / 100, color: AppTheme.accent,
                           systemImage: "cpu")
                MetricCard(title: "内存", value: String(format: "%.0f / %.0f MB", monitor.memoryUsed, monitor.memoryTotal),
                           progress: monitor.memoryTotal > 0 ? monitor.memoryUsed / monitor.memoryTotal : 0,
                           color: .purple, systemImage: "memorychip")
                MetricCard(title: "磁盘", value: String(format: "%.0f / %.0f GB", monitor.diskUsed / 1024, monitor.diskTotal / 1024),
                           progress: monitor.diskTotal > 0 ? monitor.diskUsed / monitor.diskTotal : 0,
                           color: .orange, systemImage: "internaldrive")
            }

            // CPU 历史曲线
            VStack(alignment: .leading) {
                Text("CPU 使用率趋势").font(.caption).foregroundStyle(.secondary)
                CPUSparkline(values: monitor.history)
                    .frame(height: 70)
            }
            .padding(10)
            .glassPanel(cornerRadius: AppTheme.controlRadius)

            Text("进程（按 CPU 排序）").font(.caption).foregroundStyle(.secondary)
            List(monitor.processes) { p in
                HStack {
                    Text("\(p.pid)").font(.caption.monospacedDigit()).foregroundStyle(.tertiary).frame(width: 50)
                    Text(p.name).font(.callout)
                    Spacer()
                    Text(String(format: "%.1f%%", p.cpu)).font(.caption.monospacedDigit()).foregroundStyle(AppTheme.accent)
                }
            }
            .listStyle(.plain)
            .glassSurface(cornerRadius: AppTheme.controlRadius)

            HStack { Spacer(); Button("关闭") { dismiss() }.buttonStyle(ProminentGlassButton()) }
        }
        .padding(20)
        .frame(width: 680, height: 620)
        .onAppear { monitor.start() }
        .onDisappear { monitor.stop() }
    }
}

private struct MetricCard: View {
    let title: String
    let value: String
    let progress: Double
    let color: Color
    let systemImage: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: systemImage).foregroundStyle(color)
                Text(title).font(.caption).foregroundStyle(.secondary)
            }
            Text(value).font(.system(size: 15, weight: .semibold, design: .monospaced)).lineLimit(1)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.08))
                    Capsule().fill(color).frame(width: geo.size.width * CGFloat(min(1, max(0, progress))))
                }
            }
            .frame(height: 5)
        }
        .padding(12)
        .glassPanel(cornerRadius: AppTheme.controlRadius)
    }
}

private struct CPUSparkline: View {
    let values: [Double]
    var body: some View {
        GeometryReader { geo in
            Path { path in
                guard values.count > 1 else { return }
                let step = geo.size.width / CGFloat(values.count - 1)
                for (i, v) in values.enumerated() {
                    let x = CGFloat(i) * step
                    let y = geo.size.height * (1 - CGFloat(min(1, max(0, v / 100))))
                    if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
                    else { path.addLine(to: CGPoint(x: x, y: y)) }
                }
            }
            .stroke(AppTheme.accent, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            .background(
                GeometryReader { _ in Color.clear }
            )
        }
    }
}
