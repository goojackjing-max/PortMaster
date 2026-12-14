import SwiftUI
import AppKit
import PortMasterCore

// MARK: - 会话录制回放管理器（Xshell「会话录制」/ MobaXterm「Recordings」）

@MainActor
final class RecordingPanelState: ObservableObject {
    @Published var selectedRecording: SessionRecording?
    @Published var replayText = ""
}

struct RecordingManagerView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: SessionStore
    @StateObject private var recorder = RecordingPanelState()

    private let logsDir = SessionStore.appSupportDir().appendingPathComponent("Logs", isDirectory: true)

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                IconBadge(systemImage: "doc.text.magnifyingglass", size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text("会话录制管理").font(.title3.weight(.semibold))
                    Text("查看与回放已录制的会话日志").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button { refreshFromDisk() } label: { Label("刷新", systemImage: "arrow.clockwise") }
                    .buttonStyle(GlassButton())
            }

            HStack(spacing: 0) {
                List(store.settings.recordings) { rec in
                    HStack {
                        Image(systemName: "doc.text").foregroundStyle(AppTheme.accent)
                        VStack(alignment: .leading) {
                            Text(rec.name).font(.subheadline)
                            Text("\(rec.createdAt.formatted(date: .abbreviated, time: .shortened)) · \(rec.byteCount) B")
                                .font(.caption2).foregroundStyle(.tertiary)
                        }
                        Spacer()
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { recorder.selectedRecording = rec; loadReplay(rec) }
                    .tag(rec.id)
                }
                .listStyle(.plain)
                .frame(width: 260)

                Divider()

                VStack(alignment: .leading, spacing: 8) {
                    if let rec = recorder.selectedRecording {
                        HStack {
                            Text(rec.name).font(.headline)
                            Spacer()
                            Button("导出…") { export(rec) }.buttonStyle(GlassButton())
                            Button("删除") { delete(rec) }.buttonStyle(GlassButton())
                        }
                        ScrollView {
                            Text(recorder.replayText.isEmpty ? "（日志为空）" : recorder.replayText)
                                .font(.system(size: 11, design: .monospaced))
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .glassSurface(cornerRadius: AppTheme.controlRadius)
                    } else {
                        VStack(spacing: 8) {
                            Image(systemName: "doc.text.magnifyingglass").font(.system(size: 40)).foregroundStyle(.tertiary)
                            Text("选择左侧录制记录进行回放").foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .padding(12)
            }

            HStack { Spacer(); Button("完成") { dismiss() }.buttonStyle(ProminentGlassButton()) }
        }
        .padding(20)
        .frame(width: 760, height: 560)
        .onAppear { refreshFromDisk() }
    }

    private func refreshFromDisk() {
        guard let files = try? FileManager.default.contentsOfDirectory(at: logsDir, includingPropertiesForKeys: nil) else { return }
        for url in files where url.pathExtension == "log" {
            let name = url.deletingPathExtension().lastPathComponent
            if store.settings.recordings.contains(where: { $0.filePath == url.path }) { continue }
            let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int64) ?? 0
            store.addRecording(SessionRecording(name: name, filePath: url.path, byteCount: size))
        }
    }

    private func loadReplay(_ rec: SessionRecording) {
        recorder.replayText = (try? String(contentsOfFile: rec.filePath, encoding: .utf8)) ?? "（无法读取日志）"
    }

    private func export(_ rec: SessionRecording) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = rec.name + ".log"
        panel.allowedContentTypes = [.plainText, .item]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        try? recorder.replayText.write(to: url, atomically: true, encoding: .utf8)
    }

    private func delete(_ rec: SessionRecording) {
        store.removeRecording(id: rec.id)
        recorder.selectedRecording = nil
        recorder.replayText = ""
    }
}

// MARK: - 编码 / 代理设置（Xshell「编码」「代理」）

struct ConnectionSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: SessionStore

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 10) {
                IconBadge(systemImage: "network", size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text("连接与编码设置").font(.title3.weight(.semibold))
                    Text("字符编码、代理、鼠标行为").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("字符编码", systemImage: "textformat").font(.subheadline.bold()).foregroundStyle(AppTheme.accent)
                        Picker("终端编码", selection: $store.settings.encoding) {
                            ForEach(TerminalEncoding.allCases) { enc in
                                Text(enc.displayName).tag(enc.rawValue)
                            }
                        }
                        Text("编码用于正确显示远端输出的中文/日文等字符").font(.caption2).foregroundStyle(.tertiary)
                    }
                    .padding(12).glassPanel(cornerRadius: AppTheme.controlRadius)

                    VStack(alignment: .leading, spacing: 8) {
                        Label("代理", systemImage: "network").font(.subheadline.bold()).foregroundStyle(AppTheme.accent)
                        Toggle("启用代理", isOn: $store.settings.proxy.enabled)
                        if store.settings.proxy.enabled {
                            Picker("代理类型", selection: $store.settings.proxy.type) {
                                Text("SOCKS5").tag("socks5")
                                Text("SOCKS4").tag("socks4")
                                Text("HTTP").tag("http")
                            }
                            HStack {
                                TextField("代理主机", text: $store.settings.proxy.host).textFieldStyle(.roundedBorder)
                                TextField("端口", text: Binding(
                                    get: { String(store.settings.proxy.port) },
                                    set: { store.settings.proxy.port = Int($0) ?? 1080 }
                                )).textFieldStyle(.roundedBorder).frame(width: 80)
                            }
                            HStack {
                                TextField("用户名（可选）", text: $store.settings.proxy.username).textFieldStyle(.roundedBorder)
                                SecureField("密码（可选）", text: $store.settings.proxy.password).textFieldStyle(.roundedBorder)
                            }
                            Text("代理配置在建立 SSH 连接时通过 -o ProxyCommand 生效")
                                .font(.caption2).foregroundStyle(.tertiary)
                        }
                    }
                    .padding(12).glassPanel(cornerRadius: AppTheme.controlRadius)

                    VStack(alignment: .leading, spacing: 8) {
                        Label("鼠标", systemImage: "cursorarrow").font(.subheadline.bold()).foregroundStyle(AppTheme.accent)
                        Picker("右键行为", selection: $store.settings.mouseRightClickAction) {
                            Text("显示菜单").tag("menu")
                            Text("粘贴").tag("paste")
                        }
                        Toggle("选中即复制", isOn: $store.settings.mouseCopyOnSelect)
                        Toggle("输出时自动滚动", isOn: $store.settings.scrollOnOutput)
                    }
                    .padding(12).glassPanel(cornerRadius: AppTheme.controlRadius)

                    VStack(alignment: .leading, spacing: 8) {
                        Label("外观与提示", systemImage: "eye").font(.subheadline.bold()).foregroundStyle(AppTheme.accent)
                        Toggle("显示工具栏", isOn: $store.settings.showToolbar)
                        Toggle("显示状态栏", isOn: $store.settings.showStatusBar)
                        Toggle("显示快速连接栏", isOn: $store.settings.showQuickConnect)
                        Toggle("响铃提示", isOn: $store.settings.bellEnabled)
                        Toggle("光标闪烁", isOn: $store.settings.cursorBlink)
                    }
                    .padding(12).glassPanel(cornerRadius: AppTheme.controlRadius)
                }
            }

            HStack {
                Spacer()
                Button("完成") { store.save(); dismiss() }.buttonStyle(ProminentGlassButton())
            }
        }
        .padding(20)
        .frame(width: 540, height: 620)
    }
}
