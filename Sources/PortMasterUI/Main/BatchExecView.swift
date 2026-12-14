import SwiftUI
import PortMasterCore
import PortMasterNet

/// 批量执行状态持有（规避 @State 宏在 CLT 环境的可用性问题）
@MainActor
final class BatchExecState: ObservableObject {
    @Published var selected: Set<UUID> = []
    @Published var command = ""
    @Published var results: [UUID: String] = [:]
    @Published var running = false
}

/// 批量执行（对应 MobaXterm 的 Multi-exec / Xshell 的多会话命令广播）。
/// 勾选多个 SSH 会话，并发执行同一命令，结果分区展示。
struct BatchExecView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: SessionStore
    @ObservedObject var connections: ConnectionManager
    @StateObject private var ui = BatchExecState()

    private var selectableSessions: [Session] {
        store.sessions.filter { $0.protocolKind == .ssh }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            sessionPicker
            Divider()
            commandArea
            Divider()
            resultArea
        }
        .frame(width: 620, height: 560)
    }

    private var header: some View {
        HStack {
            Label("批量执行", systemImage: "square.2.overlap.square")
            Spacer()
            Button("关闭") { dismiss() }
                .buttonStyle(GlassButton())
        }
        .padding(12)
    }

    private var sessionPicker: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                Label("选择会话（仅 SSH）", systemImage: "checklist")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                if selectableSessions.isEmpty {
                    Text("暂无 SSH 会话，请先新建")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(selectableSessions) { session in
                        BatchSessionRow(session: session,
                                        selected: ui.selected.contains(session.id),
                                        connected: connections.state(id: session.id) == .connected) {
                            if ui.selected.contains(session.id) {
                                ui.selected.remove(session.id)
                            } else {
                                ui.selected.insert(session.id)
                            }
                        }
                    }
                }
            }
            .padding(12)
        }
        .glassPanel(cornerRadius: AppTheme.controlRadius)
        .frame(maxHeight: 180)
    }

    private var commandArea: some View {
        VStack(spacing: 6) {
            Label("命令", systemImage: "terminal")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            TextEditor(text: $ui.command)
                .font(.system(.body, design: .monospaced))
                .frame(height: 44)
                .overlay(alignment: .topLeading) {
                    if ui.command.isEmpty {
                        Text("例如：uptime && df -h").foregroundStyle(.tertiary)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 6)
                    }
                }
                .glassPanel(cornerRadius: AppTheme.controlRadius)

            HStack {
                Button("执行") { run() }
                    .buttonStyle(GlassButton())
                    .disabled(ui.running || ui.selected.isEmpty || ui.command.trimmingCharacters(in: .whitespaces).isEmpty)
                Button("清空结果") { ui.results = [:] }
                    .buttonStyle(GlassButton())
                    .disabled(ui.running)
                Spacer()
                Text("\(ui.selected.count) 个会话")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(12)
    }

    private var resultRows: [(id: UUID, name: String, text: String)] {
        ui.results.map { key, value in
            let name = store.session(id: key)?.name ?? "会话"
            return (id: key, name: name, text: value)
        }
    }

    private var resultArea: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if ui.results.isEmpty {
                    Text("执行结果将显示在此处").foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding()
                } else {
                    ForEach(resultRows, id: \.id) { row in
                        BatchResultRow(name: row.name,
                                       connected: connections.state(id: row.id) == .connected,
                                       text: row.text)
                    }
                }
            }
            .padding(12)
        }
        .frame(maxHeight: 300)
    }

    private func run() {
        guard !ui.running else { return }
        ui.running = true
        ui.results = [:]
        var buffers: [UUID: String] = [:]
        let targets = selectableSessions.filter { ui.selected.contains($0.id) }
        connections.runCommandOn(sessions: targets, command: ui.command) { session, text in
            let current = buffers[session.id] ?? ""
            let merged = current + text
            buffers[session.id] = merged
            ui.results[session.id] = merged
        } onDone: {
            ui.running = false
        }
    }
}

/// 批量执行：会话勾选行
private struct BatchSessionRow: View {
    let session: Session
    let selected: Bool
    let connected: Bool
    let onToggle: () -> Void

    var body: some View {
        HStack {
            Toggle("", isOn: Binding(get: { selected }, set: { _ in onToggle() }))
                .labelsHidden()
            Text(session.name)
            Spacer()
            Text("\(session.displayTarget)")
                .font(.caption)
                .foregroundStyle(.secondary)
            Circle()
                .fill(connected ? AppTheme.connected : AppTheme.idle)
                .frame(width: 7, height: 7)
        }
        .padding(.vertical, 4)
    }
}

/// 批量执行：结果行
private struct BatchResultRow: View {
    let name: String
    let connected: Bool
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(name)
                    .font(.subheadline.bold())
                Circle()
                    .fill(connected ? AppTheme.connected : AppTheme.idle)
                    .frame(width: 7, height: 7)
            }
            Text(text)
                .font(.system(.footnote, design: .monospaced))
                .foregroundStyle(.primary)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 6)
                .padding(.horizontal, 8)
                .glassPanel(cornerRadius: AppTheme.smallRadius)
        }
    }
}
