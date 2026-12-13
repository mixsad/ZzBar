#!/usr/bin/env bash
#
# 采样 ZzBar 的 CPU 与内存占用。
#
#   bash scripts/energy_probe.sh                 # 面板关闭时采样 30 秒
#   DURATION=60 bash scripts/energy_probe.sh     # 自定义时长
#
# 想对比「面板打开」的开销：先按一次 ⌃⌥Z 让面板保持打开，再执行本脚本。
#
# 为什么用 cputime 差值而不是只看 top 快照：
#   `top -l` 每秒的点是瞬时值，菜单栏程序本来就是「大部分时间在 mach_msg 里睡觉、
#   偶尔醒来干 10 ms」，快照很容易采到 0.0% 或 8.0% 这种噪声。
#   用 ps 的累计 CPU 时间做首尾差分，才是这段时间的真实平均。
#
set -euo pipefail

DURATION="${DURATION:-30}"
INTERVAL="${INTERVAL:-5}"

PID="$(pgrep -x ZzBar | head -1 || true)"
if [[ -z "${PID}" ]]; then
    echo "ZzBar 没有在运行。先执行：bash scripts/dev_run.sh"
    exit 1
fi

cpu_seconds() {
    ps -p "${PID}" -o cputime= | tr -d ' ' | awk -F: '
        NF == 1 { printf "%.2f", $1; next }
        NF == 2 { printf "%.2f", $1 * 60 + $2; next }
        { printf "%.2f", $1 * 3600 + $2 * 60 + $3 }
    '
}

echo "ZzBar pid=${PID}  采样 ${DURATION}s  间隔 ${INTERVAL}s"
echo "（建议先让面板处于你关心的状态，再开始采样）"
echo

START_CPU="$(cpu_seconds)"

top -l $(( DURATION / INTERVAL + 1 )) -s "${INTERVAL}" -pid "${PID}" \
    -stats pid,cpu,mem,threads 2>/dev/null \
    | awk -v pid="${PID}" '
        $1 == pid {
            gsub(/-$/, "", $3)
            printf "  CPU %6s%%   MEM %s   线程 %s\n", $2, $3, $4
        }'

END_CPU="$(cpu_seconds)"

echo
awk -v a="${START_CPU}" -v b="${END_CPU}" -v d="${DURATION}" '
    BEGIN {
        printf "  ----\n  %d s 内累计 CPU %.2f s → 平均 %.2f%%（cputime 差值，可信口径）\n", d, b - a, (b - a) / d * 100
    }'

echo
echo "参考（Apple Silicon / macOS 27.2，release 构建，2026-12 实测）："
echo "  空闲（面板关闭）   CPU ≈ 0.10%   MEM 21 MB"
echo "  面板打开     CPU ≈ 0.1–0.3%             （2 s 采样指标）"
echo "  持续 > 2%    说明有轮询或重绘风暴，看 docs/05-排错.md"
