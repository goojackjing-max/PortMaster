import SwiftUI
import UniformTypeIdentifiers
import PortMasterCore

/// 会话属性编辑器（对应 Xshell「会话属性」对话框）。
/// 覆盖：常规、协议、认证、隧道（端口转发）、终端、记录等全部字段。
struct SessionEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: SessionStore

    var session: Session
    var onSave: (Session) -> Void

    @StateObject private var draftHolder: DraftHolder

    init(session: Session, store: SessionStore, onSave: @escaping (Session) -> Void) {
        self.session = session
        self.store = store
        self.onSave = onSave
        _draftHolder = StateObject(wrappedValue: DraftHolder(session: session))
    }

    private var draft: Session {
        draftHolder.draft
    }

    private func field<Value>(_ keyPath: WritableKeyPath<Session, Value>) -> Binding<Value> {
        Binding(get: { draftHolder.draft[keyPath: keyPath] },
                set: { draftHolder.draft[keyPath: keyPath] = $0 })
    }

    private var portBinding: Binding<String> {
        Binding(get: { String(draftHolder.draft.port) },
                set: { draftHolder.draft.port = Int($0) ?? 22 })
    }

    private var timeoutBinding: Binding<String> {
        Binding(get: { String(draftHolder.draft.connectTimeout) },
                set: { draftHolder.draft.connectTimeout = Int($0) ?? 15 })
    }

    private var fontSizeBinding: Binding<String> {
        Binding(get: { String(draftHolder.draft.fontSize) },
                set: { draftHolder.draft.fontSize = Double($0) ?? 13 })
    }

    private var passphraseBinding: Binding<String> {
        Binding(get: { draftHolder.draft.passphrase ?? "" },
                set: { draftHolder.draft.passphrase = $0 })
    }

    private var workingDirectoryBinding: Binding<String> {
        Binding(get: { draftHolder.draft.workingDirectory ?? "" },
                set: { draftHolder.draft.workingDirectory = $0 })
    }

    private var privateKeyPathBinding: Binding<String> {
        Binding(get: { draftHolder.draft.privateKeyPath ?? "" },
                set: { draftHolder.draft.privateKeyPath = $0 })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                generalSection
                protocolSection
                authSection
                tunnelSection
                terminalSection
                footer
            }
            .padding(20)
        }
        .frame(width: 560, height: 640)
        .glassPanel(cornerRadius: AppTheme.panelRadius)
    }

    // MARK: - 常规

    private var generalSection: some View {
        SectionCard(title: "常规", systemImage: "slider.horizontal.3") {
            Form {
                labeledText("会话名称", text: field(\.name))
                labeledText("分组路径", text: field(\.groupPath),
                            tip: "多级分组用 / 分隔，如 生产环境/核心设备")
                labeledText("注释", text: field(\.comment))
            }
        }
    }

    // MARK: - 协议与连接

    private var protocolSection: some View {
        SectionCard(title: "协议与连接", systemImage: "network") {
            Form {
                Picker("协议", selection: field(\.protocolKind)) {
                    ForEach(SessionProtocolKind.allCases, id: \.self) {
                        Text($0.displayName).tag($0)
                    }
                }

                if draft.protocolKind.needsHost {
                    labeledText("主机地址", text: field(\.host))
                    labeledText("端口", text: portBinding)
                }
                labeledText("用户名", text: field(\.username))
                labeledText("连接超时（秒）", text: timeoutBinding)
                Picker("主机密钥策略", selection: field(\.hostKeyPolicy)) {
                    Text("询问").tag("ask")
                    Text("首次自动接受").tag("accept-new")
                    Text("全部接受").tag("accept")
                    Text("全部拒绝").tag("reject")
                }
            }
        }
    }

    // MARK: - 认证

    private var authSection: some View {
        SectionCard(title: "认证方式", systemImage: "key.fill") {
            Form {
                Picker("认证", selection: field(\.authMethod)) {
                    ForEach(AuthMethod.allCases, id: \.self) {
                        Text($0.displayName).tag($0)
                    }
                }

                if draft.authMethod == .password {
                    labeledSecure("密码", text: field(\.password))
                }
                if draft.authMethod == .publicKey {
                    keyFileField()
                    labeledSecure("私钥口令短语", text: passphraseBinding)
                }
                Toggle("使用 ssh-agent", isOn: field(\.useAgent))
                Toggle("X11 转发", isOn: field(\.x11Forward))
            }
        }
    }

    @ViewBuilder
    private func keyFileField() -> some View {
        HStack {
            Text("私钥文件")
            Spacer()
            TextField("", text: privateKeyPathBinding)
                .textFieldStyle(.plain)
                .disabled(true)
            Button("选择…") {
                let panel = NSOpenPanel()
                panel.allowsMultipleSelection = false
                let keyType = UTType("public.openssh-key") ?? UTType.item
                panel.allowedContentTypes = [keyType, .item]
                if panel.runModal() == .OK, let url = panel.url {
                    draftHolder.draft.privateKeyPath = url.path
                }
            }
            .buttonStyle(GlassButton())
        }
        .padding(.vertical, 4)
    }

    // MARK: - 隧道（端口转发，对应 Xshell 隧道）

    private var tunnelSection: some View {
        SectionCard(title: "隧道（端口转发）", systemImage: "arrow.left.arrow.right") {
            VStack(spacing: 8) {
                if draftHolder.draft.forwards.isEmpty {
                    Text("暂无转发规则").foregroundStyle(.secondary)
                }
                ForEach(Array(draftHolder.draft.forwards.enumerated()), id: \.offset) { _, rule in
                    HStack {
                        Toggle("", isOn: Binding(
                            get: { rule.enabled },
                            set: { draftHolder.draft.forwards[draftHolder.draft.forwards.firstIndex(where: { $0.id == rule.id })!].enabled = $0 }
                        ))
                        .labelsHidden()
                        Picker("类型", selection: Binding(
                            get: { rule.type },
                            set: { if let i = draftHolder.draft.forwards.firstIndex(where: { $0.id == rule.id }) { draftHolder.draft.forwards[i].type = $0 } }
                        )) {
                            ForEach(ForwardType.allCases, id: \.self) { Text($0.displayName).tag($0) }
                        }
                        .frame(width: 150)

                        if rule.type != .dynamic {
                            labeledText("监听端口", text: bindingInt(rule.id, \.listenPort), width: 70)
                            labeledText("目标主机", text: bindingText(rule.id, \.destinationHost), width: 120)
                            labeledText("目标端口", text: bindingInt(rule.id, \.destinationPort), width: 70)
                        } else {
                            labeledText("SOCKS 端口", text: bindingInt(rule.id, \.listenPort), width: 90)
                            Spacer(minLength: 0)
                        }

                        Button {
                            withAnimation { draftHolder.draft.forwards.removeAll { $0.id == rule.id } }
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(GlassButton())
                        .disabled(!rule.enabled)
                    }
                    .opacity(rule.enabled ? 1 : 0.5)
                }

                Button {
                    let rule = PortForwardRule(type: .local, listenPort: 8080,
                                               destinationHost: "127.0.0.1", destinationPort: 80)
                    withAnimation { draftHolder.draft.forwards.append(rule) }
                } label: {
                    Label("添加转发规则", systemImage: "plus")
                }
                .buttonStyle(GlassButton())
            }
        }
    }

    private func bindingText(_ id: UUID, _ keyPath: WritableKeyPath<PortForwardRule, String>) -> Binding<String> {
        Binding(
            get: { draftHolder.draft.forwards.first { $0.id == id }?[keyPath: keyPath] ?? "" },
            set: { if let i = draftHolder.draft.forwards.firstIndex(where: { $0.id == id }) { draftHolder.draft.forwards[i][keyPath: keyPath] = $0 } }
        )
    }

    private func bindingInt(_ id: UUID, _ keyPath: WritableKeyPath<PortForwardRule, Int>) -> Binding<String> {
        Binding(
            get: { String(draftHolder.draft.forwards.first { $0.id == id }?[keyPath: keyPath] ?? 0) },
            set: { if let i = draftHolder.draft.forwards.firstIndex(where: { $0.id == id }), let v = Int($0) { draftHolder.draft.forwards[i][keyPath: keyPath] = v } }
        )
    }

    // MARK: - 终端与记录

    private var terminalSection: some View {
        SectionCard(title: "终端与记录", systemImage: "terminal") {
            Form {
                labeledText("字体大小", text: fontSizeBinding)
                Picker("配色", selection: field(\.colorScheme)) {
                    Text("深色").tag("dark")
                    Text("浅色").tag("light")
                }
                labeledText("工作目录", text: workingDirectoryBinding,
                            tip: "留空使用远端默认目录")
                Toggle("记录会话日志", isOn: field(\.recordLog))
            }
        }
    }

    // MARK: - 底部

    private var footer: some View {
        HStack {
            if store.session(id: session.id) != nil {
                Button("删除此会话", role: .destructive) {
                    store.remove(id: session.id)
                    dismiss()
                }
            }
            Spacer()
            Button("取消") { dismiss() }
            Button("应用") { onSave(draft); dismiss() }
                .buttonStyle(GlassButton())
                .disabled(draft.name.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }
}

// MARK: - 小组件

private struct SectionCard<Content: View>: View {
    let title: String
    let systemImage: String
    let content: Content

    init(title: String, systemImage: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.systemImage = systemImage
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: systemImage)
                .font(.subheadline.bold())
                .foregroundStyle(AppTheme.accent)
            content
                .padding(12)
                .glassPanel(cornerRadius: AppTheme.controlRadius)
        }
    }
}

private func labeledText(_ title: String, text: Binding<String>, tip: String? = nil, width: CGFloat? = nil) -> some View {
    HStack {
        Text(title).frame(width: 80, alignment: .trailing)
        if let width {
            TextField("", text: text)
                .textFieldStyle(.plain)
                .frame(width: width)
            Spacer(minLength: 0)
        } else {
            TextField("", text: text)
                .textFieldStyle(.plain)
            Spacer(minLength: 0)
        }
    }
    .padding(.vertical, 4)
}

private func labeledSecure(_ title: String, text: Binding<String>) -> some View {
    HStack {
        Text(title).frame(width: 80, alignment: .trailing)
        SecureField("", text: text)
            .textFieldStyle(.plain)
        Spacer(minLength: 0)
    }
    .padding(.vertical, 4)
}

/// 编辑器草稿持有（规避 @State 宏在 CLT 环境的可用性问题）
@MainActor
final class DraftHolder: ObservableObject {
    @Published var draft: Session

    init(session: Session) {
        draft = session
    }
}
