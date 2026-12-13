#!/usr/bin/env bash
# 构建 ZzBar.app（release），产物落在 dist/。
#
# 用法：
#   bash scripts/build_app.sh                     # 本机架构，dist/ZzBar.app
#   ARCH=arm64 bash scripts/build_app.sh          # Apple Silicon
#   ARCH=x86_64 bash scripts/build_app.sh         # Intel
#   ARCH=universal bash scripts/build_app.sh      # 通用二进制
#   ARCH=x86_64 APP_SUFFIX=Intel bash scripts/build_app.sh
#                                                 # dist/ZzBar-Intel.app
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

CONFIG="${CONFIG:-release}"
ARCH="${ARCH:-host}"
APP_NAME="ZzBar"
DIST="${DIST:-$ROOT/dist}"
VERSION="$(cat VERSION 2>/dev/null || echo 0.0.0)"
BUILD_NUMBER="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
APP="$DIST/$APP_NAME${APP_SUFFIX:+-$APP_SUFFIX}.app"

case "$ARCH" in
  host) BUILD_ARGS=() ;;
  arm64|x86_64) BUILD_ARGS=(--arch "$ARCH") ;;
  universal) BUILD_ARGS=(--arch arm64 --arch x86_64) ;;
  *) echo "未知 ARCH：${ARCH}（可选 host / arm64 / x86_64 / universal）" >&2; exit 2 ;;
esac

# bash 3.2 在 set -u 下把空数组当成未定义，这里统一包一层。
swift_build() {
  if [[ ${#BUILD_ARGS[@]} -eq 0 ]]; then
    swift build "$@"
  else
    swift build "$@" "${BUILD_ARGS[@]}"
  fi
}

echo "==> 编译（${CONFIG}，${ARCH}）"
swift_build -c "$CONFIG"
BIN="$(swift_build -c "$CONFIG" --show-bin-path)/$APP_NAME"

if [[ "$ARCH" != "host" && "$ARCH" != "universal" ]]; then
  ACTUAL="$(lipo -archs "$BIN")"
  if [[ "$ACTUAL" != *"$ARCH"* ]]; then
    echo "架构不符：期望 ${ARCH}，实际 ${ACTUAL}" >&2
    exit 3
  fi
fi

echo "==> 组装 $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/$APP_NAME"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
printf 'APPL????' > "$APP/Contents/PkgInfo"

if [[ -f "$ROOT/Resources/AppIcon.icns" ]]; then
  cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
fi

/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NUMBER" "$APP/Contents/Info.plist"

echo "==> 签名（ad-hoc）"
codesign --force --sign - --timestamp=none "$APP" >/dev/null

echo "==> 校验"
codesign --verify --strict --verbose=1 "$APP" 2>&1 | tail -2
/usr/bin/plutil -lint "$APP/Contents/Info.plist"
lipo -archs "$APP/Contents/MacOS/$APP_NAME"

echo
echo "完成：${APP}"
echo "运行：open \"$APP\""
