# PortMaster

macOS 平台的多端口连接控制运维终端，融合 Xshell 与 MobaXterm 的核心能力，采用 Swift 6 + SwiftUI + Swift Package Manager 构建，界面为石墨深色基底搭配液态玻璃（Liquid Glass）风格。

## 功能特性

- **多会话管理**：会话树、分组、搜索过滤、导入导出（Xshell `.xsh` / MobaXterm `.msession` / JSON）
- **多协议连接**：SSH、SFTP、Telnet、串口、本地 Shell、Rlogin、FTP、RDP、VNC
- **多标签终端**：SwiftTerm 终端引擎、分屏、查找栏、批量执行、会话锁定
- **端口转发**：本地 `-L` / 远程 `-R` / 动态 `-D` SOCKS 转发
- **终端主题**：6 套配色方案（Xshell / One Dark / Dracula / Solarized / Monokai / Linux），ANSI 16 色
- **高级功能**：SSH 密钥管理、文本高亮、按键映射、宏、会话录制与回放
- **网络工具箱**：ping、traceroute、nslookup、dig、whois、nc、netstat、curl、finger、wget
- **系统监控**：CPU / 内存 / 网络流量状态栏
- **窗口内菜单栏**：将 macOS 系统菜单完整镜像为 Xshell 风格平铺文字菜单

## 项目结构

```
PortMaster/
├── Package.swift
├── Sources/
│   ├── PortMasterCore/   # 模型、存储、导入导出
│   ├── PortMasterNet/    # 连接引擎、SFTP、串口、网络工具、录制
│   ├── PortMasterUI/     # 界面（主窗口、终端、会话树、工具箱、主题）
│   └── portmaster/       # 应用入口
└── PortMaster.app/       # 打包产物（未纳入版本控制）
```

## 构建与运行

```bash
cd PortMaster
swift build --disable-sandbox
```

打包为标准应用（避免裸可执行文件在 macOS 下的键盘焦点问题）：

```bash
mkdir -p PortMaster.app/Contents/MacOS
cp .build/debug/portmaster PortMaster.app/Contents/MacOS/portmaster
open -a PortMaster.app
```

## 环境要求

- macOS 14+
- Swift 6 工具链
- 系统自带 OpenSSH（ssh / sftp / telnet）

## 说明

本项目为运维终端工具，连接凭据请统一存放在密码库，不要提交到代码仓库。
