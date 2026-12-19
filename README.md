<div align="center">

<img src="docs/images/icon.png" width="112" height="112" alt="刀锋网速图标" />

# 刀锋网速

一款原生 macOS 菜单栏网速监控小工具  
**菜单栏实时网速 · 每程序流量 · 内存 / CPU / GPU / 温度 · 一键结束程序**

[![macOS](https://img.shields.io/badge/macOS-13%2B-000000?logo=apple&logoColor=white)](https://github.com/LioraQ/IreliaQ/releases/latest)
[![Swift](https://img.shields.io/badge/Swift-5-F05138?logo=swift&logoColor=white)](https://www.swift.org/)
[![AppKit](https://img.shields.io/badge/UI-AppKit%20%E5%8E%9F%E7%94%9F-2C7BE5)](https://developer.apple.com/macos/)
[![Dependencies](https://img.shields.io/badge/dependencies-0-brightgreen)](#)
[![License](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Release](https://img.shields.io/github/v/release/LioraQ/IreliaQ?label=Download%20macOS&color=0A84FF&logo=github)](https://github.com/LioraQ/IreliaQ/releases/latest)

</div>

<p align="center">
  <img src="docs/images/hero.png" width="100%" alt="刀锋网速主视觉" />
</p>

## 简介

**刀锋网速**是一款为 macOS 打造的原生菜单栏网速监控小工具。它会安静地待在菜单栏里，实时显示当前网速；点开面板就能看到每个程序的实时网速和内存占用，还能查看整机的 CPU、GPU 和温度。双击程序图标即可结束卡死的程序，右键可以隐藏不想看到的程序。

整个应用使用 **Swift + AppKit** 编写，零第三方依赖，不联网，不上传任何数据。安装包只有几 MB，常驻内存约 10 MB。

---

## 下载安装

前往 [**Releases 页面**](https://github.com/LioraQ/IreliaQ/releases/latest) 下载最新的 `DaofengWangsu-v2.6.0-macOS-arm64.zip`，解压后把「刀锋网速.app」拖进「应用程序」即可。

- **系统要求**：macOS 13 Ventura 或更高版本
- **芯片支持**：当前发布包为 Apple Silicon（M1 / M2 / M3 / M4）原生版本
- **首次打开**：如果系统提示「无法验证开发者」，请到「系统设置 → 隐私与安全性」点击「仍要打开」；或在应用图标上右键选择「打开」
- **开机自启**：系统设置 → 通用 → 登录项与扩展 → 添加「刀锋网速」
- **温度显示**：顶部「温度」需要可选的小工具 `nsbtemp`，不安装也能正常使用（温度会显示 `—`）。安装方法见下方「可选：温度读取工具」

---

## 界面预览

### 主面板与设置

| 主面板 · 程序列表 | 设置 · 紧凑开关 |
| :---: | :---: |
| <img src="docs/images/main.png" width="290" alt="主面板程序列表" /> | <img src="docs/images/settings.png" width="290" alt="设置页紧凑开关" /> |

### 系统状态详情

| GPU 实时占用 | 温度传感器 |
| :---: | :---: |
| <img src="docs/images/gpu.png" width="290" alt="GPU 实时占用" /> | <img src="docs/images/temp.png" width="290" alt="温度传感器详情" /> |

### 菜单栏 · 实时网速

<p align="center">
  <img src="docs/images/menubar.png" width="520" alt="菜单栏实时网速显示" />
</p>

<p align="center">
  <img src="docs/images/menubar-real.png" width="340" alt="菜单栏实时网速与设置面板" />
</p>

---

## 功能特性

### 菜单栏实时网速

- 每秒采样一次，实时显示当前网速
- 支持三种显示方向：**仅下载 / 仅上传 / 上传 + 下载**
- 可以开关 ↑ ↓ 箭头
- 可以设置「仅网速超过 1 MB/s 时显示」，平时只留一个小速度表图标，安静不打扰
- 固定宽度：数字怎么变，菜单栏其他图标都不会被挤动
- 紧凑数字写法：`181K`、`4.5M`、`12M`、`1.2G`

### 主面板

- **顶部四格总览**：内存、CPU、GPU、温度，点任意一格进入对应详情页
- **程序列表**：分为「有窗口的程序」「无窗口的程序」两组，按内存从高到低排序，点分组标题可折叠
- **每程序网速**：每个程序显示图标、名称、内存占用和占比条，可选显示实时上传 / 下载速度
- **展开子进程**：单击程序名展开它的子进程和各自内存
- **双击结束程序**：双击程序图标关闭该程序（主进程 + 子进程），带扫描 → 解锁动效和提示音；关不掉会自动强制结束
- **右键隐藏**：右键程序即可隐藏，随时可在「设置 → 已隐藏的程序」中恢复
- **毛玻璃面板**：原生系统毛玻璃质感，圆角悬浮窗口
- **艾瑞莉娅背景图**：每个页面背后可铺一张很淡的原画，默认开启，深浅可在设置里从 0% 调到 100%；第一次打开会询问是否显示，设置里可随时开关
- **快捷收起**：按 Esc、再点一次菜单栏图标、或点面板外面任意位置，面板自动收起；打开面板时按 ⌘Q 退出软件

### 系统状态详情

- **CPU 排行**：按程序汇总 CPU 占用，列出最高的 12 个程序
- **GPU 占用**：显示整机 GPU 实时占用条（Apple 芯片不向第三方提供每程序 GPU 占用，因此只显示总占用）
- **温度传感器**：显示 CPU 核心、核心簇、电池、Wi-Fi 模块等温度读数
- **内存详情**：点顶部「内存」回到程序列表，显示已用内存 / 总内存

### 设置

- 紧凑的开关列表：显示方向、↑↓ 箭头、仅 1 MB/s 以上显示、显示艾瑞莉娅背景图、背景图深浅（0%～100% 滑块）、显示每个程序的网速、每程序网速低于 50 KB/s 留空、关闭成功提示音、已隐藏的程序
- 每个开关的作用解释统一放在「操作说明」页，设置界面只留开关本身，清爽不堆字

---

## 从源码构建

### 环境要求

- macOS 13 或更高版本
- 安装 Xcode 命令行工具即可（不需要完整 Xcode）：`xcode-select --install`
- 当前主要在 Apple Silicon 机器上开发和测试；Intel 机器理论可编译，尚未实测

### 构建步骤

```bash
git clone https://github.com/LioraQ/IreliaQ.git
cd IreliaQ
bash build.sh
open "build/刀锋网速.app"
```

构建产物在 `build/刀锋网速.app`。

安装到「应用程序」并覆盖旧版本：

```bash
bash install.sh
```

首次打开若被系统拦下：系统设置 → 隐私与安全性 → 仍要打开。

构建脚本会自动识别芯片架构；缺少 `AppIcon.icns` 时由仓库内的 SVG 分段文本自动生成图标；缺少 `faceid.wav` 时由 base64 文本还原自制提示音；缺少背景图时由分段文本还原 `irelia.jpg`；较大的两个 Swift 源码文件也会在构建时自动从压缩文本还原。

---

## 可选：温度读取工具（nsbtemp）

顶部「温度」需要读取 AppleSMC，而读取 SMC 需要 root 权限。仓库附带了几十行源码的小工具 `tools/nsbtemp.c`：装好后 App 直接调用、不弹密码。不装也能用，温度会显示 `—`（或退回系统传感器接口，读到就显示）。

```bash
cd tools
clang -O2 -framework IOKit -framework CoreFoundation -o nsbtemp nsbtemp.c
sudo mkdir -p /usr/local/libexec
sudo install -m 4755 -o root -g wheel nsbtemp /usr/local/libexec/nsbtemp
```

`chmod 4755`（setuid root）表示这个可执行文件会以 root 身份运行；它只做「读温度传感器并打印」这一件事，代码就在 `tools/nsbtemp.c`，安装前可以自己审阅。不想装 setuid 工具的话，也可以不装或改用 sudoers 白名单。

`tools/nsbgpu.c` 是早期实验用的「每程序 GPU 采样」小工具，当前版本界面未使用，可不安装。

---

## 隐私与资源占用

- **不联网**：网速来自系统网卡计数器，程序列表来自本机进程信息，全部在本机计算
- **网速采样**：每秒读一次网卡计数器，开销可忽略
- **程序列表**：只在打开面板时读一次，不后台轮询；面板关闭后所有定时刷新都会停
- **常驻内存**：实测约 10 MB
- **无账号、无统计、无广告、无上传**

---

## 技术实现

| 模块 | 实现方案 |
| :--- | :--- |
| 语言与界面 | Swift 5 · AppKit · 原生毛玻璃材质 `NSVisualEffectView` |
| 菜单栏 | `NSStatusItem` 固定宽度 · 每秒采样 · 紧凑数字格式 |
| 程序与内存 | 系统进程接口 + `proc_pidinfo` 读取每个进程的内存与子进程 |
| CPU 排行 | 两次采样瞬时差值汇总，列出占用最高的 12 个程序 |
| GPU 占用 | `IOAccelerator` 读取整机 GPU 实时占用 |
| 温度读取 | 可选 `nsbtemp` 小工具读取 AppleSMC 传感器 |
| 每程序网速 | 进程网络统计采样，可选显示与 50 KB/s 过滤 |
| 提示音 | 项目自制提示音，构建时还原为 `faceid.wav` |
| 背景图与图标 | 官方原画素材，文本分段保存，构建时自动还原 |

### 目录结构

```text
Sources/                      Swift 源码（AppKit）
  AppDelegate.swift           状态栏、面板窗口、采样定时器
  PanelViewController.swift   主面板、详情页、设置页、操作说明
  ProcessManager.swift        进程 / 内存 / CPU 排行采样
  NetSpeed.swift              整机网速采样与格式化
  PerAppNetworkMonitor.swift  每程序网速采样
  SystemStats.swift           CPU / GPU / 温度
  TemperatureReader.swift     SMC 温度读取
  Settings.swift              偏好设置
  SoundPlayer.swift           提示音
  GPURankingReader.swift      每程序 GPU 读取（实验，未启用）
  AppDelegate.swift.gz.b64              两个较大的源码以压缩文本保存（构建时自动还原）
  PanelViewController.swift.gz.b64.part01~04
  main.swift / procshim.h
Resources/
  appicon.svg.part01~35       应用图标源码分段文本
  faceid.m4a.base64           自制提示音（文本保存）
  irelia.jpg.b64.part01~19    艾瑞莉娅背景图分段文本
docs/images/                  README 使用的真实界面截图与主视觉
tools/
  nsbtemp.c                   可选：SMC 温度读取工具
  nsbgpu.c                    早期实验工具
Info.plist
build.sh / install.sh
README.md
LICENSE
```

---

## 提示音、图标与背景图

- **提示音**：关闭程序成功的提示音是本项目自制音效（风格类似 Face ID，不是苹果原版音效，无版权问题）。为了仓库只放文本文件，音频压缩后以文本形式保存在 `Resources/faceid.m4a.base64`，构建时会自动解码并转成 `faceid.wav` 放进 App；本地已经有 `Resources/faceid.wav` 时则直接使用。想换自己的音效，把 wav 放到 `Resources/faceid.wav` 再构建即可（该文件已加入 `.gitignore`）。
- **图标**：艾瑞莉娅头像，直接从《英雄联盟》官方基础原画（官方原画居中版）里裁出脸部做的圆角图标，不是第三方改图；图标源被拆成 `Resources/appicon.svg.part01` 到 `part35` 三十五段小文本保存（拼起来就是内嵌头像图的 SVG），构建时会自动拼回并生成 `AppIcon.icns`。
- **背景图**：界面里每个页面背后的淡淡原画来自《英雄联盟》艾瑞莉娅官方原画，图片以文本形式拆成 `Resources/irelia.jpg.b64.part01` 到 `part19` 十九段小文本保存，构建时自动拼回并解码成 jpg；不想显示可以在设置里关掉，深浅也可以在设置里从 0% 调到 100%。
- **版权说明**：图标与背景图中的角色艾瑞莉娅版权归 Riot Games 所有，仅作非商业同人展示（遵循 Riot Games 粉丝内容政策 Legal Jibber Jabber，与 Riot Games 官方无关、未获其背书）。

---

## 更新日志

### v2.6.0（2026-12-19，首个公开版本）

- 在 GitHub 首次发布完整源码与文档
- 新增漂亮的 GitHub 首页、真实界面截图和主视觉
- 设置页改为紧凑开关布局，说明文字统一移入「操作说明」
- 状态栏固定宽度、紧凑数字格式（K / M / G）
- 顶部内存 / CPU / GPU / 温度可点击进入详情
- 双击程序图标关闭程序（带动效与提示音），右键可隐藏并在设置中恢复
- 新增艾瑞莉娅背景图：每个页面背后可铺一张很淡的原画（默认开启，首次打开会询问是否显示，设置里可随时开关），设置里还可用滑块把深浅从 0% 调到 100%
- 应用图标换成艾瑞莉娅头像（从官方原画裁出的圆角方形图标）
- 构建脚本自动识别芯片架构，缺少资源时自动生成或还原

---

## 许可

本项目代码采用 [MIT License](LICENSE) 开源。图标与背景图素材版权归 Riot Games 所有，详见上方说明。