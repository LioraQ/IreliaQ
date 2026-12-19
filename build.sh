#!/bin/bash
# 构建「刀锋网速」App（无需 Xcode，仅需 Command Line Tools）
set -e
cd "$(dirname "$0")"

APP_NAME="刀锋网速"
BIN_NAME="$APP_NAME"
ARCH=$(uname -m)

export CLANG_MODULE_CACHE_PATH="${TMPDIR:-/tmp}/nsb_cache"
export SWIFT_MODULECACHE_PATH="${TMPDIR:-/tmp}/nsb_cache"
mkdir -p "$CLANG_MODULE_CACHE_PATH"

SDK=$(xcrun --show-sdk-path)
mkdir -p build/gen

# 干净克隆时：两个较大的源码文件以压缩文本保存在仓库里，先还原成 build/gen 下的 .swift
GEN_SWIFT=()
if [ ! -f "Sources/AppDelegate.swift" ] && [ -f "Sources/AppDelegate.swift.gz.b64" ]; then
  if tr -d '\n' < "Sources/AppDelegate.swift.gz.b64" | base64 -D 2>/dev/null | gunzip > "build/gen/AppDelegate.swift" 2>/dev/null; then
    GEN_SWIFT+=("build/gen/AppDelegate.swift")
  fi
fi
if [ ! -f "Sources/PanelViewController.swift" ] && [ -f "Sources/PanelViewController.swift.gz.b64.part01" ]; then
  if cat Sources/PanelViewController.swift.gz.b64.part* | tr -d '\n' | base64 -D 2>/dev/null | gunzip > "build/gen/PanelViewController.swift" 2>/dev/null; then
    GEN_SWIFT+=("build/gen/PanelViewController.swift")
  fi
fi

swiftc -sdk "$SDK" -module-cache-path "$CLANG_MODULE_CACHE_PATH" -O \
  -target "${ARCH}-apple-macos13.0" \
  -import-objc-header Sources/procshim.h \
  Sources/*.swift "${GEN_SWIFT[@]}" -o "build/$BIN_NAME"

APP="build/$APP_NAME.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "build/$BIN_NAME" "$APP/Contents/MacOS/$BIN_NAME"
cp Info.plist "$APP/Contents/Info.plist"

# 拷贝可选资源（存在才拷，方便从源码仓库干净构建）
for f in AppIcon.icns faceid.wav StatusIcon.png irelia.jpg; do
  if [ -f "Resources/$f" ]; then
    cp "Resources/$f" "$APP/Contents/Resources/$f"
  fi
done

# 没有现成的 faceid.wav 时，从 Resources/faceid.m4a.base64 还原自制提示音
if [ ! -f "$APP/Contents/Resources/faceid.wav" ] && [ -f "Resources/faceid.m4a.base64" ]; then
  if base64 -D -i "Resources/faceid.m4a.base64" -o "build/faceid.m4a" 2>/dev/null \
     && afconvert -f WAVE -d LEI16@44100 "build/faceid.m4a" "$APP/Contents/Resources/faceid.wav" 2>/dev/null; then
    rm -f "build/faceid.m4a"
  fi
fi

# 没有现成的 irelia.jpg 时，按顺序拼回 Resources/irelia.jpg.b64.part01、02… 再解码还原背景图
if [ ! -f "$APP/Contents/Resources/irelia.jpg" ] && [ -f "Resources/irelia.jpg.b64.part01" ]; then
  cat Resources/irelia.jpg.b64.part* > build/irelia.b64
  if base64 -D -i "build/irelia.b64" -o "build/irelia.jpg" 2>/dev/null; then
    mv "build/irelia.jpg" "$APP/Contents/Resources/irelia.jpg"
  fi
  rm -f "build/irelia.b64"
fi

# 没有现成的 AppIcon.icns 时，用图标源码现场生成应用图标（干净克隆时按顺序拼回 SVG）
ICON_SVG="Resources/appicon.svg"
if [ ! -f "$APP/Contents/Resources/AppIcon.icns" ]; then
  if [ ! -f "$ICON_SVG" ] && [ -f "Resources/appicon.svg.part01" ]; then
    cat Resources/appicon.svg.part* | tr -d '\n' > build/appicon.svg
    ICON_SVG="build/appicon.svg"
  fi
  if [ -f "$ICON_SVG" ]; then
    echo "🎨 用图标源码（艾瑞莉娅头像）生成应用图标…"
    ICON_SET="build/AppIcon.iconset"
    RENDERED="build/appicon.svg.png"
    rm -rf "$ICON_SET" "$RENDERED"
    mkdir -p "$ICON_SET"
    qlmanage -t -s 1024 -o build "$ICON_SVG" >/dev/null 2>&1 || true
    if [ -f "$RENDERED" ]; then
      for s in 16 32 128 256 512; do
        sips -z $s $s "$RENDERED" --out "$ICON_SET/icon_${s}x${s}.png" >/dev/null
        sips -z $((s * 2)) $((s * 2)) "$RENDERED" --out "$ICON_SET/icon_${s}x${s}@2x.png" >/dev/null
      done
      iconutil -c icns "$ICON_SET" -o "$APP/Contents/Resources/AppIcon.icns"
      rm -rf "$ICON_SET" "$RENDERED"
    fi
  fi
fi

codesign --force --deep -s - "$APP"

echo "✅ 构建完成: $APP"