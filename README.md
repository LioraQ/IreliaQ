# 刀锋网速

![platform](https://img.shields.io/badge/platform-macOS%2013%2B-blue)
![language](https://img.shields.io/badge/language-Swift%205-orange)
![license](https://img.shields.io/badge/license-MIT-green)

一款原生 macOS 菜单栏网速监控小工具：在菜单栏实时显示网速；点开面板就能看到每个程序的网速和内存占用，以及整机 CPU / GPU / 温度，还能双击图标一键关闭程序。

纯 AppKit + 系统接口实现，零第三方依赖，不联网、不上传任何数据。

## 功能

### 菜单栏

- 实时网速（每秒采样），支持 仅下载 / 仅上传 / 上传 + 下载 三种方向
- 可开关 ↑ ↓ 箭头
- 可设置「仅网速超过 1 MB/s 时显示」，平时只留一个小速度表图标
- 固定宽度：数字怎么变，菜单栏其他图标都不会被挤动
- 数字采用紧凑写法：`181K`、`4.5M`、`12M`、`1.2G`

### 主面板

- 顶部四格总览：内存、CPU、GPU、温度（灰色小标签 + 彩色数字），点任意一格进入对应详情
- 程序列表分「有窗口的程序」「无窗口的程序」两组，按内存从高到低排序；点分组标题可折叠
- 每个程序显示图标、名称、内存占用（带占比条），可选显示该程序实时网速（↑ 上传 / ↓ 下载）
- 单击程序名：展开它的子进程和各自内存
- 双击程序图标：关闭该程序（主进程 + 子进程），带扫描 → 解锁动效和提示音；关不掉会自动强制结束
- 右键程序：隐藏该程序，设置里点「已隐藏的程序」可随时恢复
- 右上角有齿轮（设置）和电源（退出整个软件）两个按钮
- 每个页面背后都铺着一张很淡的艾瑞莉娅原画背景（默认开启，深浅可在设置里用滑块从 0% 调到 100%；第一次打开会问你是否显示，设置里可随时开关）
- 按 Esc、再点一次菜单栏图标、或点面板外面任意位置，面板自动收起
- 打开面板时按 ⌘Q 退出软件

### 详情页

- 内存：点顶部「内存」回到程序列表
- CPU 排行：按程序汇总 CPU 占用，列出最高的 12 个（top 两次采样的瞬时值）
- GPU：显示整机 GPU 实时占用条（Apple 芯片不向第三方提供每个程序的 GPU 占用，因此只显示总占用）
- 温度：显示各温度传感器读数（需要可选辅助工具 nsbtemp，见下文）

### 设置

- 紧凑的开关列表：显示方向、↑↓ 箭头、仅 1 MB/s 以上显示、显示艾瑞莉娅背景图、背景图深浅（0%～100% 拖动调节）、显示每个程序的网速、每程序网速低于 50 KB/s 留空、关闭成功提示音、已隐藏的程序
- 每个开关的作用解释统一放在「操作说明」页，界面上不堆小字

## 环境要求

- macOS 13 或更高版本
- 安装 Xcode 命令行工具即可（不需要完整 Xcode）：`xcode-select --install`
- 主要在当前 Apple Silicon 机器上开发和测试；Intel 机器理论可编译，未实测

## 构建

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

开机自启：系统设置 → 通用 → 登录项与扩展 → 添加「刀锋网速」。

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

## 隐私与资源占用

- 不联网：网速来自系统网卡计数器，程序列表来自本机进程信息，全部在本机计算
- 网速：每秒读一次网卡计数器，开销可忽略
- 程序列表：只在打开面板时读一次，不后台轮询；面板关闭后所有定时刷新都会停
- 实测常驻内存约 10 MB

## 目录结构

```text
Sources/                     Swift 源码（AppKit）
  AppDelegate.swift          状态栏、面板窗口、采样定时器
  PanelViewController.swift  主面板、详情页、设置页、操作说明
  ProcessManager.swift       进程 / 内存 / CPU 排行采样
  NetSpeed.swift             整机网速采样与格式化
  PerAppNetworkMonitor.swift 每程序网速采样
  SystemStats.swift          CPU / GPU / 温度
  TemperatureReader.swift    SMC 温度读取
  Settings.swift             偏好设置
  SoundPlayer.swift          提示音
  GPURankingReader.swift     每程序 GPU 读取（实验，未启用）
  main.swift / procshim.h
  AppDelegate.swift.gz.b64           两个较大的源码以压缩文本保存（构建时自动还原）
  PanelViewController.swift.gz.b64.part01~04
Resources/
  appicon.svg.part01~35      应用图标源码分段文本（按顺序拼起来是 SVG，艾瑞莉娅头像，构建时自动生成 AppIcon.icns）
  faceid.m4a.base64          自制提示音（文本保存，构建时还原成 wav）
  irelia.jpg.b64.part01~19   艾瑞莉娅背景图分段文本（按顺序拼起来解码，构建时还原成 jpg）
tools/
  nsbtemp.c                  可选：SMC 温度读取工具
  nsbgpu.c                   早期实验工具
Info.plist
build.sh / install.sh
```

## 提示音、图标与背景图

- 提示音：关闭程序成功的提示音是本项目自制音效（风格类似 Face ID，不是苹果原版音效，无版权问题）。为了仓库只放文本文件，音频压缩后以文本形式保存在 `Resources/faceid.m4a.base64`，构建时会自动解码并转成 `faceid.wav` 放进 App；本地已经有 `Resources/faceid.wav` 时则直接使用。想换自己的音效，把 wav 放到 `Resources/faceid.wav` 再构建即可（该文件已加入 `.gitignore`）。
- 图标：艾瑞莉娅头像，直接从《英雄联盟》官方基础原画（官方原画居中版）里裁出脸部做的圆角图标，不是第三方改图；原画版权归 Riot Games 所有，仅作非商业同人展示（遵循 Riot Games 粉丝内容政策 Legal Jibber Jabber，与 Riot Games 官方无关、未获其背书）。图标源被拆成 `Resources/appicon.svg.part01` 到 `part35` 三十五段小文本保存（拼起来就是内嵌头像图的 SVG），构建时会自动拼回并生成 `AppIcon.icns`。
- 背景图：界面里每个页面背后的淡淡原画来自《英雄联盟》艾瑞莉娅官方原画，版权归 Riot Games 所有，仅作非商业同人展示（遵循 Riot Games 粉丝内容政策 Legal Jibber Jabber，与 Riot Games 官方无关、未获其背书）。图片以文本形式拆成 `Resources/irelia.jpg.b64.part01` 到 `part19` 十九段小文本保存，构建时自动拼回并解码成 jpg；不想显示可以在设置里关掉，深浅也可以在设置里从 0% 调到 100%。

## 更新日志

### v2.6.0（2026-12-19，首个公开版本）

- 在 GitHub 首次发布完整源码与文档
- 设置页改为紧凑开关布局，说明文字统一移入「操作说明」
- 状态栏固定宽度、紧凑数字格式（K / M / G）
- 顶部内存 / CPU / GPU / 温度可点击进入详情
- 双击程序图标关闭程序（带动效与提示音），右键可隐藏并在设置中恢复
- 新增艾瑞莉娅背景图：每个页面背后可铺一张很淡的原画（默认开启，首次打开会询问是否显示，设置里可随时开关），设置里还可用滑块把深浅从 0% 调到 100%
- 应用图标换成艾瑞莉娅头像（从官方原画裁出的圆角方形图标，构建时由 `Resources/appicon.svg.part01~35` 自动生成）
- 构建脚本自动识别芯片架构，缺少 AppIcon.icns 时由 SVG 源码自动生成图标，缺少 faceid.wav 时由 base64 文本还原自制提示音，背景图和图标源码以分段文本方式保存在仓库里；两个较大的源码文件也以压缩分段文本保存，构建时自动还原

## 许可

[MIT](LICENSE)