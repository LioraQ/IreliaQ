#!/bin/bash
# 覆盖安装「刀锋网速」：编译后把新包内容 cp 覆盖进 /Applications。
# 全程不删除旧包 → 不触发系统"移到回收站"确认框。以后更新只跑这一条：
#   ./install.sh
set -e
cd "$(dirname "$0")"

bash ./build.sh

SRC="build/刀锋网速.app"
DST="/Applications/刀锋网速.app"
LSREG="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

# 构建目录里这份和 /Applications 里那份是同一个应用编号；只让系统保留 /Applications 这一份登记，
# 否则 macOS 可能把菜单栏图标排到屏幕外，看起来就像没启动
"$LSREG" -u "$SRC" >/dev/null 2>&1 || true

# 先停掉正在运行的旧实例，避免覆盖时占用
# 注意：macOS 进程名会被截断成 15 字节，pkill -x 中文全名匹配不到，必须按路径 -f 匹配
pkill -f "Contents/MacOS/刀锋网速" 2>/dev/null || true
sleep 0.8
# 个别情况下旧进程不理会普通退出信号，强制再清一次，确保 open 启动的是新版本
pkill -9 -f "Contents/MacOS/刀锋网速" 2>/dev/null || true
sleep 0.3

mkdir -p "$DST"
# 覆盖 Contents 内容（不删整个 app）
cp -Rf "$SRC/." "$DST/"
"$LSREG" -f "$DST" >/dev/null 2>&1 || true

open "$DST"
echo "✅ 覆盖安装并启动完成（未删除旧包，不弹回收站确认框）：$DST"
