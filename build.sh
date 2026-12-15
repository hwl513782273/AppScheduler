#!/bin/bash
set -e
cd "$(dirname "$0")"

SRC=Sources
BUILD=build
APP=AppScheduler.app
DMG=12-AppScheduler-1.1.19-beta_b37-universal.dmg
PY=/Users/banqiu/.workbuddy/binaries/python/envs/default/bin/python

mkdir -p "$BUILD"

# 1) 图标
"$PY" make_icon.py
iconutil -c icns AppIcon.iconset

# 2) 编译 universal（arm64 + x86_64）
swiftc -O -target arm64-apple-macosx12.0 \
  "$SRC/ScheduleStore.swift" "$SRC/Scheduler.swift" "$SRC/AppSchedulerApp.swift" "$SRC/ContentView.swift" "$SRC/ImmersiveCountdown.swift" "$SRC/MenuBarManager.swift" "$SRC/SettingsView.swift" \
  -o "$BUILD/as-arm64"
swiftc -O -target x86_64-apple-macosx12.0 \
  "$SRC/ScheduleStore.swift" "$SRC/Scheduler.swift" "$SRC/AppSchedulerApp.swift" "$SRC/ContentView.swift" "$SRC/ImmersiveCountdown.swift" "$SRC/MenuBarManager.swift" "$SRC/SettingsView.swift" \
  -o "$BUILD/as-x86_64"
lipo -create -output "$BUILD/AppScheduler" "$BUILD/as-arm64" "$BUILD/as-x86_64"
lipo -info "$BUILD/AppScheduler"

# 3) 组装 .app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BUILD/AppScheduler" "$APP/Contents/MacOS/AppScheduler"
cp AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp "$SRC/open_app.sh" "$APP/Contents/Resources/open_app.sh"
chmod +x "$APP/Contents/Resources/open_app.sh"
cp Info.plist "$APP/Contents/Info.plist"
codesign --force --deep --sign - "$APP"

# 4) 打 DMG（拖入 /Applications 即用）
rm -f "$DMG"
hdiutil create -volname "定时启动器" -srcfolder "$APP" -ov -format UDZO "$DMG"

# 5) 同步到 DMG 归档根目录（additive-only）
cp "$DMG" /Users/banqiu/WorkBuddy/DMG/"$DMG"

echo "BUILD OK -> $DMG"
