import SwiftUI
import PortMasterCore

/// 应用设置（对应 Xshell 选项 / MobaXterm 设置）。
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: SessionStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                settingHeader("终端", systemImage: "terminal")
                glassCard {
                    Form {
                        Picker("默认字体大小", selection: $store.settings.defaultFontSize) {
                            ForEach([10, 11, 12, 13, 14, 15, 16, 18, 20], id: \.self) { size in
                                Text("\(size) pt").tag(Double(size))
                            }
                        }
                        Picker("默认配色", selection: $store.settings.defaultColorScheme) {
                            Text("深色").tag("dark")
                            Text("浅色").tag("light")
                        }
                        Picker("终端配色方案", selection: Binding(
                            get: { store.settings.terminalTheme },
                            set: { newID in
                                store.settings.terminalTheme = newID
                                store.save()
                                NotificationCenter.default.post(
                                    name: .terminalThemeDidChange,
                                    object: TerminalThemeLibrary.theme(id: newID))
                            }
                        )) {
                            ForEach(TerminalThemeLibrary.all) { theme in
                                Text(theme.name).tag(theme.id)
                            }
                        }
                        Picker("光标样式", selection: $store.settings.cursorStyle) {
                            Text("方块").tag("block")
                            Text("下划线").tag("underline")
                            Text("竖线").tag("bar")
                        }
                        Stepper("回滚缓冲区 \(store.settings.scrollbackLines) 行",
                                value: $store.settings.scrollbackLines, in: 1000...100000, step: 1000)
                        Toggle("显示快捷命令入口", isOn: $store.settings.showQuickCommands)
                    }
                }

                settingHeader("外观", systemImage: "paintbrush")
                glassCard {
                    Form {
                        Picker("主题风格", selection: $store.settings.glassStyle) {
                            Text("液态玻璃").tag("liquid")
                            Text("经典").tag("classic")
                        }
                        Picker("强调色", selection: $store.settings.themeAccent) {
                            Text("蓝色").tag("blue")
                            Text("紫色").tag("purple")
                            Text("绿色").tag("green")
                            Text("橙色").tag("orange")
                        }
                    }
                }

                settingHeader("高级功能", systemImage: "slider.horizontal.3")
                glassCard {
                    VStack(spacing: 8) {
                        HStack {
                            Button { PMCommand.post(PMCommand.colorScheme) } label: {
                                Label("终端配色方案（色块预览）", systemImage: "paintpalette")
                            }.buttonStyle(GlassButton())
                            Spacer()
                        }
                        HStack {
                            Button { PMCommand.post(PMCommand.highlightRules) } label: {
                                Label("文本高亮集", systemImage: "paintbrush")
                            }.buttonStyle(GlassButton())
                            Spacer()
                        }
                        HStack {
                            Button { PMCommand.post(PMCommand.sshKeyManager) } label: {
                                Label("用户密钥管理", systemImage: "key.fill")
                            }.buttonStyle(GlassButton())
                            Spacer()
                        }
                        HStack {
                            Button { PMCommand.post(PMCommand.keyMapping) } label: {
                                Label("按键映射", systemImage: "command")
                            }.buttonStyle(GlassButton())
                            Spacer()
                        }
                        HStack {
                            Button { PMCommand.post(PMCommand.encodingMenu) } label: {
                                Label("编码 · 代理 · 鼠标 · 外观", systemImage: "network")
                            }.buttonStyle(GlassButton())
                            Spacer()
                        }
                        HStack {
                            Button { PMCommand.post(PMCommand.macros) } label: {
                                Label("宏管理", systemImage: "repeat")
                            }.buttonStyle(GlassButton())
                            Spacer()
                        }
                        HStack {
                            Button { PMCommand.post(PMCommand.recordingManager) } label: {
                                Label("会话录制管理", systemImage: "doc.text.magnifyingglass")
                            }.buttonStyle(GlassButton())
                            Spacer()
                        }
                    }
                }

                settingHeader("数据", systemImage: "folder")
                glassCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("会话存储目录：\(SessionStore.appSupportDir().path)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("剪贴板历史：\(store.settings.clipboardHistory.count) / \(store.settings.maxClipboardHistory)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        HStack {
                            Button("保存设置") { store.save() }
                                .buttonStyle(GlassButton())
                            Button("重置所有设置") {
                                store.settings = AppSettings()
                                store.save()
                            }
                            .buttonStyle(GlassButton())
                            Spacer()
                        }
                    }
                }

                HStack {
                    Spacer()
                    Button("完成") { store.save(); dismiss() }
                        .buttonStyle(ProminentGlassButton())
                }
            }
            .padding(20)
        }
        .frame(width: 520, height: 620)
        .glassPanel(cornerRadius: AppTheme.panelRadius)
        .onDisappear { store.save() }
    }

    private func settingHeader(_ title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.subheadline.bold())
            .foregroundStyle(AppTheme.accent)
    }

    private func glassCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(12)
            .glassPanel(cornerRadius: AppTheme.controlRadius)
    }
}
