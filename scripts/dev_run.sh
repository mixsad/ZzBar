#!/usr/bin/env bash
# 开发期快速重启：结束旧进程 -> 重新打包 -> 前台启动。
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

pkill -x ZzBar 2>/dev/null || true
bash scripts/build_app.sh "$@"
open dist/ZzBar.app
echo "已启动。日志：log stream --predicate 'subsystem == \"com.innerai.zzbar\"' --level debug"
