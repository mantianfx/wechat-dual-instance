#!/bin/zsh

SOURCE="/Applications/WeChat.app"
TARGET="/Applications/WeChat2.app"
BUNDLE_ID="com.tencent.xinWeChat2"

clear
echo "======================================"
echo "       WeChat2 更新工具"
echo "======================================"
echo

if [ ! -d "$SOURCE" ]; then
    echo "❌ 没有找到官方微信：$SOURCE"
    read "?按回车退出..."
    exit 1
fi

SOURCE_VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$SOURCE/Contents/Info.plist" 2>/dev/null)
TARGET_VERSION=""
if [ -d "$TARGET" ]; then
    TARGET_VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$TARGET/Contents/Info.plist" 2>/dev/null)
fi

# 不认识的版本号不能安全比较，宁可停止也不覆盖现有分身。
if [[ ! "$SOURCE_VERSION" =~ '^[0-9]+(\.[0-9]+)*$' ]] || { [ -d "$TARGET" ] && [[ ! "$TARGET_VERSION" =~ '^[0-9]+(\.[0-9]+)*$' ]]; }; then
    echo "❌ 无法读取或比较微信版本，已停止，WeChat2 未修改。"
    read "?按回车退出..."
    exit 1
fi

echo "官方微信版本：$SOURCE_VERSION"
echo "WeChat2 版本：${TARGET_VERSION:-尚未创建}"
echo

autoload -Uz is-at-least
BASE="$SOURCE"
if [ -d "$TARGET" ]; then
    if [ "$SOURCE_VERSION" = "$TARGET_VERSION" ]; then
        echo "✅ 版本相同，直接启动 WeChat2。"
        BASE="$TARGET"
    elif is-at-least "$SOURCE_VERSION" "$TARGET_VERSION"; then
        echo "✅ 分身版本更高，保持现状并启动 WeChat2。"
        BASE="$TARGET"
    else
        echo "官方微信版本更高，准备同步更新 WeChat2。"
    fi
fi

if [ "$BASE" = "$TARGET" ]; then
    CURRENT_ID=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$TARGET/Contents/Info.plist" 2>/dev/null)
    if [ "$CURRENT_ID" = "$BUNDLE_ID" ] && [ ! -e "$TARGET/Contents/_MASReceipt" ] && ! xattr -p com.apple.appstore.metadata "$TARGET" >/dev/null 2>&1 && codesign -dv "$TARGET" 2>&1 | grep -q 'Signature=adhoc'; then
        open -na "$TARGET"
        read "?按回车关闭窗口..."
        exit 0
    fi
    echo "检测到分身带有 App Store 身份信息，准备修复并重新签名。"
fi

if [ ! -w /Applications ]; then
    echo "❌ 当前账户不能写入 /Applications，WeChat2 未修改。"
    read "?按回车退出..."
    exit 1
fi

echo "→ 准备临时副本..."
STAGE_DIR=$(/usr/bin/mktemp -d /Applications/.WeChat2.XXXXXX) || {
    echo "❌ 无法在 /Applications 创建临时目录，WeChat2 未修改。"
    read "?按回车退出..."
    exit 1
}
trap '/bin/rm -rf "$STAGE_DIR"' EXIT
STAGED="$STAGE_DIR/WeChat2.app"

if ! /bin/cp -cR "$BASE" "$STAGED" 2>/dev/null; then
    /bin/rm -rf "$STAGED"
    /bin/cp -R "$BASE" "$STAGED" || exit 1
fi

STAGED_PLIST="$STAGED/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $BUNDLE_ID" "$STAGED_PLIST" || exit 1
/usr/libexec/PlistBuddy -c "Set :CFBundleName WeChat2" "$STAGED_PLIST" 2>/dev/null || /usr/libexec/PlistBuddy -c "Add :CFBundleName string WeChat2" "$STAGED_PLIST" || exit 1
/usr/libexec/PlistBuddy -c "Set :CFBundleDisplayName WeChat2" "$STAGED_PLIST" 2>/dev/null || /usr/libexec/PlistBuddy -c "Add :CFBundleDisplayName string WeChat2" "$STAGED_PLIST" || exit 1

# 收据和商店元数据属于官方 App，不能带到独立签名的分身中。
/bin/rm -rf "$STAGED/Contents/_MASReceipt" "$STAGED/Contents/_CodeSignature" || exit 1
for ATTRIBUTE in com.apple.appstore.metadata com.apple.appstore.store_cohort com.apple.appstore.storefront com.apple.appstore.vendor_name com.apple.quarantine; do
    xattr -dr "$ATTRIBUTE" "$STAGED" 2>/dev/null || true
done

echo "→ 重新签名并验证临时副本..."
codesign --force --deep --sign - --timestamp=none "$STAGED" || exit 1
codesign --verify --deep --strict "$STAGED" || exit 1
if [ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$STAGED_PLIST")" != "$BUNDLE_ID" ] || [ -e "$STAGED/Contents/_MASReceipt" ]; then
    echo "❌ 分身身份验证失败，原 App 未修改。"
    exit 1
fi

echo "→ 替换 WeChat2.app..."
pkill -f "/Applications/WeChat2.app/Contents/MacOS/WeChat" 2>/dev/null || true
sleep 1
if [ -d "$TARGET" ]; then
    /bin/mv "$TARGET" "$STAGE_DIR/Old.app" || exit 1
fi
if ! /bin/mv "$STAGED" "$TARGET"; then
    if [ -d "$STAGE_DIR/Old.app" ] && ! /bin/mv "$STAGE_DIR/Old.app" "$TARGET"; then
        trap - EXIT
        echo "❌ 恢复失败，旧 App 保留在：$STAGE_DIR/Old.app"
        exit 1
    fi
    echo "❌ 替换失败，原 WeChat2 已恢复。"
    exit 1
fi

echo "✅ WeChat2 已就绪：$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$TARGET/Contents/Info.plist")"
echo "聊天记录和登录数据未删除。"
open -na "$TARGET"
read "?按回车关闭窗口..."
