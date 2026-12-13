#!/usr/bin/env bash
# 一次产出两个独立包（Apple Silicon / Intel），zip 放在项目根目录。
# 用法：bash scripts/build_pair.sh
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
VERSION="$(cat VERSION)"

for pair in "arm64:AppleSilicon" "x86_64:Intel"; do
  arch="${pair%%:*}"
  label="${pair##*:}"
  ARCH="$arch" APP_SUFFIX="$label" bash scripts/build_app.sh
  rm -f "ZzBar-$VERSION-$label.zip"
  # 去掉扩展属性，避免 zip 里混进 ._ 影子文件
  xattr -cr "dist/ZzBar-$label.app"
  ditto -c -k --norsrc --keepParent "dist/ZzBar-$label.app" "ZzBar-$VERSION-$label.zip"
  echo "打包：ZzBar-$VERSION-$label.zip"
done

echo
ls -lh ZzBar-"$VERSION"-*.zip
