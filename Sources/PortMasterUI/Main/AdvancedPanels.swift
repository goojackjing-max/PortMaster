import SwiftUI
import AppKit
import PortMasterCore

// MARK: - SSH 密钥管理器（Xshell「用户密钥管理者」/ MobaXterm「SSH keys」）

@MainActor
final class SSHKeyPanelState: ObservableObject {
    @Published var adding = false
    @Published var name = ""
    @Published var type = "ED25519"
    @Published var comment = ""
}

struct SSHKeyManagerView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: SessionStore
    @StateObject private var ui = SSHKeyPanelState()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                IconBadge(systemImage: "key.fill", size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text("用户密钥管理者").font(.title3.weight(.semibold))
                    Text("管理 SSH 公私钥对，供会话公钥认证使用").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button { ui.adding.toggle() } label: { Label("导入密钥", systemImage: "plus") }
                    .buttonStyle(GlassButton())
            }

            if ui.adding {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        TextField("密钥名称", text: $ui.name).textFieldStyle(.roundedBorder).frame(width: 160)
                        Picker("类型", selection: $ui.type) {
                            ForEach(["ED25519", "RSA", "ECDSA", "DSA"], id: \.self) { Text($0).tag($0) }
                        }.frame(width: 130)
                        TextField("注释", text: $ui.comment).textFieldStyle(.roundedBorder)
                    }
                    HStack {
                        Button("选择私钥文件…") { chooseKey() }
                            .buttonStyle(GlassButton())
                        Spacer()
                        Button("取消") { ui.adding = false }.buttonStyle(GlassButton())
                    }
                }
                .padding(12)
                .glassPanel(cornerRadius: AppTheme.controlRadius)
            }

            if store.settings.sshKeys.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "key").font(.system(size: 44)).foregroundStyle(.tertiary)
                    Text("暂无密钥").foregroundStyle(.secondary)
                    Text("点击「导入密钥」添加已有的 SSH 私钥").font(.caption).foregroundStyle(.tertiary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(store.settings.sshKeys) { key in
                        HStack(spacing: 10) {
                            Image(systemName: key.isDefault ? "key.fill" : "key")
                                .foregroundStyle(key.isDefault ? AppTheme.accent : .secondary)
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(key.name).font(.subheadline.weight(.medium))
                                    if key.isDefault {
                                        Text("默认").font(.caption2).padding(.horizontal, 5).padding(.vertical, 1)
                                            .background(AppTheme.accent.opacity(0.2), in: Capsule())
                                            .foregroundStyle(AppTheme.accent)
                                    }
                                }
                                Text("\(key.type) · \(key.path)").font(.caption2).foregroundStyle(.tertiary).lineLimit(1)
                            }
                            Spacer()
                            if !key.isDefault {
                                Button("设为默认") { store.setDefaultSSHKey(id: key.id) }
                                    .buttonStyle(GlassButton()).font(.caption)
                            }
                            Button { store.removeSSHKey(id: key.id) } label: {
                                Image(systemName: "trash")
                            }.buttonStyle(GlassButton())
                        }
                        .padding(.vertical, 4)
                    }
                }
                .listStyle(.plain)
            }

            HStack {
                Spacer()
                Button("完成") { store.save(); dismiss() }.buttonStyle(ProminentGlassButton())
            }
        }
        .padding(20)
        .frame(width: 620, height: 480)
    }

    private func chooseKey() {
        let panel = NSOpenPanel()
        panel.title = "选择 SSH 私钥"
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.item]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let key = SSHKeyItem(
            name: ui.name.isEmpty ? url.lastPathComponent : ui.name,
            path: url.path,
            publicKeyPath: url.path + ".pub",
            type: ui.type,
            comment: ui.comment,
            isDefault: store.settings.sshKeys.isEmpty
        )
        store.addSSHKey(key)
        ui.adding = false
        ui.name = ""; ui.comment = ""
    }
}

// MARK: - 文本高亮集（Xshell「文本高亮集」）

@MainActor
final class HighlightPanelState: ObservableObject {
    @Published var editing: HighlightRule?
}

struct HighlightRulesView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: SessionStore
    @StateObject private var ui = HighlightPanelState()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                IconBadge(systemImage: "paintbrush", size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text("文本高亮集").font(.title3.weight(.semibold))
                    Text("按关键字 / 正则为终端文本着色").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("启用高亮", isOn: $store.settings.highlightEnabled)
                    .toggleStyle(.switch)
                Button { ui.editing = HighlightRule() } label: { Label("新增", systemImage: "plus") }
                    .buttonStyle(GlassButton())
            }

            if let editing = Binding($ui.editing) {
                HighlightRuleEditor(rule: editing) {
                    if store.settings.highlightRules.contains(where: { $0.id == editing.wrappedValue.id }) {
                        store.updateHighlightRule(editing.wrappedValue)
                    } else {
                        store.addHighlightRule(editing.wrappedValue)
                    }
                    ui.editing = nil
                } onCancel: { ui.editing = nil }
                .padding(12)
                .glassPanel(cornerRadius: AppTheme.controlRadius)
            }

            List {
                ForEach(store.settings.highlightRules) { rule in
                    HStack(spacing: 10) {
                        Rectangle().fill(Color(hex: rule.color)).frame(width: 16, height: 16)
                            .overlay(RoundedRectangle(cornerRadius: 2).stroke(.white.opacity(0.2), lineWidth: 0.5))
                        Toggle("", isOn: Binding(
                            get: { rule.enabled },
                            set: { var r = rule; r.enabled = $0; store.updateHighlightRule(r) }
                        )).labelsHidden()
                        VStack(alignment: .leading, spacing: 2) {
                            Text(rule.name).font(.subheadline)
                            Text(rule.pattern).font(.caption2).foregroundStyle(.tertiary).lineLimit(1)
                        }
                        Spacer()
                        if rule.bold { Text("B").font(.caption.bold()).foregroundStyle(AppTheme.accent) }
                        if rule.useRegex { Text(".*").font(.caption2).foregroundStyle(.secondary) }
                        Button { ui.editing = rule } label: { Image(systemName: "pencil") }
                            .buttonStyle(GlassButton())
                        Button { store.removeHighlightRule(id: rule.id) } label: { Image(systemName: "trash") }
                            .buttonStyle(GlassButton())
                    }
                    .padding(.vertical, 3)
                }
            }
            .listStyle(.plain)

            HStack {
                Spacer()
                Button("完成") { store.save(); dismiss() }.buttonStyle(ProminentGlassButton())
            }
        }
        .padding(20)
        .frame(width: 600, height: 520)
    }
}

private struct HighlightRuleEditor: View {
    @Binding var rule: HighlightRule
    let onSave: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                TextField("名称", text: $rule.name).textFieldStyle(.roundedBorder).frame(width: 140)
                TextField("匹配文本 / 正则", text: $rule.pattern).textFieldStyle(.roundedBorder)
                ColorPicker("", selection: Binding(
                    get: { Color(hex: rule.color) },
                    set: { rule.color = hexString($0) }
                )).frame(width: 44)
            }
            HStack {
                Toggle("正则", isOn: $rule.useRegex).toggleStyle(.checkbox)
                Toggle("区分大小写", isOn: $rule.caseSensitive).toggleStyle(.checkbox)
                Toggle("加粗", isOn: $rule.bold).toggleStyle(.checkbox)
                Spacer()
                Button("取消") { onCancel() }.buttonStyle(GlassButton())
                Button("保存") { onSave() }.buttonStyle(ProminentGlassButton())
            }
        }
    }

    private func hexString(_ color: Color) -> String {
        let c = NSColor(color)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
    }
}

// MARK: - 按键映射（Xshell「按键映射」）

struct KeyMappingView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: SessionStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                IconBadge(systemImage: "command", size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text("按键映射").font(.title3.weight(.semibold))
                    Text("自定义按键发送的控制序列").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
            }
            List {
                ForEach(store.settings.keyMappings) { m in
                    HStack(spacing: 10) {
                        Text(m.keys).font(.system(size: 11, weight: .medium, design: .monospaced))
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(AppTheme.accent.opacity(0.14), in: Capsule())
                            .foregroundStyle(AppTheme.accent).frame(width: 70)
                        VStack(alignment: .leading) {
                            Text(m.name).font(.subheadline)
                            Text(m.action.debugDescription).font(.caption2).foregroundStyle(.tertiary)
                        }
                        Spacer()
                        Button { store.removeKeyMapping(id: m.id) } label: { Image(systemName: "trash") }
                            .buttonStyle(GlassButton())
                    }
                    .padding(.vertical, 3)
                }
            }
            .listStyle(.plain)
            Text("映射序列在终端中通过右键「发送输入」或工具栏调用")
                .font(.caption2).foregroundStyle(.tertiary)
            HStack { Spacer(); Button("完成") { store.save(); dismiss() }.buttonStyle(ProminentGlassButton()) }
        }
        .padding(20)
        .frame(width: 560, height: 500)
    }
}

// MARK: - 宏管理（Xshell「宏」/ MobaXterm「Macro」）

@MainActor
final class MacroPanelState: ObservableObject {
    @Published var editing: MacroItem?
}

struct MacroManagerView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: SessionStore
    @StateObject private var ui = MacroPanelState()
    var onRun: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                IconBadge(systemImage: "repeat", size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text("宏").font(.title3.weight(.semibold))
                    Text("录制并回放一组命令序列").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button { ui.editing = MacroItem(name: "新宏") } label: { Label("新建宏", systemImage: "plus") }
                    .buttonStyle(GlassButton())
            }
            if let binding = Binding($ui.editing) {
                MacroEditor(macro: binding) {
                    if store.settings.macros.contains(where: { $0.id == binding.wrappedValue.id }) {
                        store.updateMacro(binding.wrappedValue)
                    } else { store.addMacro(binding.wrappedValue) }
                    ui.editing = nil
                } onCancel: { ui.editing = nil }
                .padding(12).glassPanel(cornerRadius: AppTheme.controlRadius)
            }
            List {
                ForEach(store.settings.macros) { m in
                    HStack {
                        Image(systemName: "repeat.circle").foregroundStyle(AppTheme.accent)
                        VStack(alignment: .leading) {
                            Text(m.name).font(.subheadline)
                            Text("\(m.commands.count) 条命令 · \(m.delayMs)ms").font(.caption2).foregroundStyle(.tertiary)
                        }
                        Spacer()
                        Button("运行") {
                            onRun(m.commands.joined(separator: "\n") + "\n")
                            dismiss()
                        }.buttonStyle(GlassButton())
                        Button { ui.editing = m } label: { Image(systemName: "pencil") }.buttonStyle(GlassButton())
                        Button { store.removeMacro(id: m.id) } label: { Image(systemName: "trash") }.buttonStyle(GlassButton())
                    }.padding(.vertical, 3)
                }
            }.listStyle(.plain)
            HStack { Spacer(); Button("完成") { store.save(); dismiss() }.buttonStyle(ProminentGlassButton()) }
        }
        .padding(20).frame(width: 580, height: 500)
    }
}

private struct MacroEditor: View {
    @Binding var macro: MacroItem
    let onSave: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                TextField("宏名称", text: $macro.name).textFieldStyle(.roundedBorder)
                Stepper("延时 \(macro.delayMs)ms", value: $macro.delayMs, in: 0...5000, step: 50)
            }
            TextEditor(text: Binding(
                get: { macro.commands.joined(separator: "\n") },
                set: { macro.commands = $0.split(separator: "\n").map(String.init) }
            ))
            .font(.system(.body, design: .monospaced))
            .frame(height: 100)
            .glassPanel(cornerRadius: AppTheme.smallRadius)
            HStack {
                Spacer()
                Button("取消") { onCancel() }.buttonStyle(GlassButton())
                Button("保存") { onSave() }.buttonStyle(ProminentGlassButton())
            }
        }
    }
}
