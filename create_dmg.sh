#!/bin/bash

# 创建带 Applications 快捷方式的 DMG 安装包
# 用法: ./create_dmg.sh <app路径> [输出dmg名称]

set -euo pipefail

APP_PATH="${1:-ParticleFX.app}"
DMG_NAME="${2:-$(basename "$APP_PATH" .app).dmg}"
APP_NAME=$(basename "$APP_PATH" .app)
VOL_NAME="${APP_NAME}"
TEMP_DMG="temp_${APP_NAME}_$$.dmg"
MOUNT_POINT=""

# 退出时兜底卸载临时卷，防止残留挂载占用卷名导致后续打包拷贝错位置
cleanup() {
    if [ -n "$MOUNT_POINT" ] && mount | grep -qF " on $MOUNT_POINT "; then
        hdiutil detach "$MOUNT_POINT" -force >/dev/null 2>&1 || true
    fi
    rm -f "$TEMP_DMG"
}
trap cleanup EXIT

# 前置检查
if [ ! -d "$APP_PATH" ]; then
    echo "错误: 找不到 $APP_PATH"
    echo "用法: $0 <app路径> [输出dmg名称]"
    exit 1
fi

echo "=== 创建 DMG: $APP_NAME ==="

# 1. 创建临时可读写 DMG（随机文件名避免与残留文件冲突）
echo "创建临时 DMG..."
rm -f "$TEMP_DMG"
hdiutil create "$TEMP_DMG" -size 200m -volname "$VOL_NAME" -fs HFS+ -type UDIF >/dev/null

# 2. 挂载 DMG，并从输出解析实际挂载点（可能是 /Volumes/xxx 1）
echo "挂载 DMG..."
ATTACH_OUTPUT=$(hdiutil attach "$TEMP_DMG" -noverify -nobrowse)
MOUNT_POINT=$(echo "$ATTACH_OUTPUT" | grep -oE '/Volumes/.*' | head -n 1 || true)

if [ -z "$MOUNT_POINT" ] || [ ! -d "$MOUNT_POINT" ] || ! mount | grep -qF " on $MOUNT_POINT "; then
    echo "错误: DMG 挂载失败，输出为: $ATTACH_OUTPUT"
    exit 1
fi
echo "实际挂载点: $MOUNT_POINT"

# 3. 复制 .app 到实际挂载点
echo "复制应用..."
cp -R "$APP_PATH" "$MOUNT_POINT/"
[ -d "$MOUNT_POINT/${APP_NAME}.app" ] || { echo "错误: 应用未成功复制到挂载点"; exit 1; }

# 4. 创建 Applications 符号链接 + 附带首次打开放行说明
echo "创建 Applications 链接..."
ln -sf /Applications "$MOUNT_POINT/Applications"
if [ -f "docs/首次打开放行.txt" ]; then
    cp "docs/首次打开放行.txt" "$MOUNT_POINT/"
fi

# 5. 设置窗口布局
echo "设置窗口布局..."
mkdir -p "$MOUNT_POINT/.background"

# AppleScript 使用文件系统卷标名（hdiutil -volname 指定），与实际挂载路径名无关
osascript <<EOF
tell application "Finder"
    tell disk "$VOL_NAME"
        open
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        set bounds of container window to {100, 100, 600, 510}

        set icon size of icon view options of container window to 96
        set text size of icon view options of container window to 14
        set arrangement of icon view options of container window to not arranged

        set position of item "${APP_NAME}.app" of container window to {140, 175}
        set position of item "Applications" of container window to {360, 175}
        if exists item "首次打开放行.txt" of container window then
            set position of item "首次打开放行.txt" of container window to {250, 305}
        end if

        close
    end tell
end tell
EOF

# 等待 Finder 写入 .DS_Store
sleep 2

# 6. 卸载临时 DMG（带重试与结果校验）
echo "卸载 DMG..."
for i in 1 2 3; do
    hdiutil detach "$MOUNT_POINT" -force >/dev/null 2>&1 || true
    mount | grep -qF " on $MOUNT_POINT " || break
    sleep 1
done
if mount | grep -qF " on $MOUNT_POINT "; then
    echo "错误: 临时 DMG 无法卸载: $MOUNT_POINT"
    exit 1
fi
MOUNT_POINT=""

# 7. 转换为只读压缩 DMG
echo "压缩为最终 DMG..."
rm -f "$DMG_NAME"
hdiutil convert "$TEMP_DMG" -format UDZO -o "$DMG_NAME" >/dev/null
rm -f "$TEMP_DMG"
trap - EXIT

echo ""
echo "=== 完成 ==="
echo "输出文件: $DMG_NAME"
