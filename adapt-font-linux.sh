#!/usr/bin/env bash
# Linux：按当前显示器换算 fcitx5 候选框字号
#
# fcitx5-rime 的候选窗由 fcitx5 的 classicui 主题绘制，字号不在 Rime 配置里，
# 而是写在 ~/.config/fcitx5/conf/classicui.conf 的 Font。
# 换算公式与 Windows 版相同：
#   font_point = 20 * 2 * 72 * ppi / (224.5 * dpi)
set -euo pipefail

REF_POINT=20
REF_SCALE=2
REF_PPI=224.5
FAMILY="${FONT_FAMILY:-Sans}"
CONF="${FCITX_CONF:-$HOME/.config/fcitx5/conf/classicui.conf}"
FORCE_PT=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        -FontPoint|--font-point) FORCE_PT="$2"; shift 2 ;;
        *) echo "未知参数：$1" >&2; exit 1 ;;
    esac
done

if pgrep -x ibus-daemon >/dev/null 2>&1 && ! pgrep -x fcitx5 >/dev/null 2>&1; then
    cat <<'EOF'
检测到 ibus。ibus-rime 的候选窗由 GTK 主题绘制，没有单独的字号配置项。
可选做法：
  1. 调系统的文字缩放（GNOME：设置 → 辅助功能 → 大号文本，或 text-scaling-factor）
  2. 换用 fcitx5-rime：deb 系装 fcitx5-rime，然后重跑本脚本
EOF
    exit 0
fi

command -v xrandr >/dev/null 2>&1 || { echo "需要 xrandr（X11/XWayland）" >&2; exit 1; }

# 分辨率：取第一个连接的输出
MODE=$(xrandr --current | awk '/ connected/ {for (i=1;i<=NF;i++) if ($i ~ /^[0-9]+x[0-9]+\+/) {print $i; exit}}')
RES_W=$(printf '%s' "$MODE" | cut -dx -f1)
RES_H=$(printf '%s' "$MODE" | cut -dx -f2 | cut -d+ -f1)

# 物理尺寸：同一输出的 Dimensions
SIZE=$(xrandr --verbose | awk '
    / connected/ {on=1; next}
    /^[^ \t]/ {on=0}
    on && /Dimensions:/ {print $2, $4; exit}
')
W_MM=$(printf '%s' "$SIZE" | awk '{print $1}' | tr -d 'mm')
H_MM=$(printf '%s' "$SIZE" | awk '{print $2}' | tr -d 'mm')

# DPI / 缩放
DPI=$(xrdb -query 2>/dev/null | awk -F'\t' '/Xft.dpi:/ {print int($2); exit}')
if [[ -z "${DPI:-}" ]] && command -v gsettings >/dev/null 2>&1; then
    FACTOR=$(gsettings get org.gnome.desktop.interface text-scaling-factor 2>/dev/null | tr -dc '0-9.')
    if [[ -n "$FACTOR" ]]; then
        DPI=$(python3 -c "print(round(96 * $FACTOR))")
    fi
fi
DPI=${DPI:-96}

[[ -n "$RES_W" && -n "$RES_H" ]] || { echo "读不到分辨率" >&2; exit 1; }

if [[ -n "${W_MM:-}" && "$W_MM" -gt 0 && -n "${H_MM:-}" && "$H_MM" -gt 0 ]]; then
    PPI=$(python3 -c "import math; print(round(math.hypot($RES_W, $RES_H) / (math.hypot($W_MM, $H_MM) / 25.4), 1))")
    SIZE_DESC="${W_MM}x${H_MM}mm"
else
    PPI=$REF_PPI
    SIZE_DESC="未知"
    echo "警告：读不到显示器物理尺寸，按 224.5 ppi 假定" >&2
fi

if [[ "$FORCE_PT" -gt 0 ]]; then
    PT=$FORCE_PT
else
    PT=$(python3 -c "print(round($REF_POINT * $REF_SCALE * 72 * $PPI / ($REF_PPI * $DPI)))")
fi
LABEL=$(python3 -c "print(max(10, round($PT * 0.7)))")

echo "显示器: ${RES_W}x${RES_H}, ${SIZE_DESC}, ${PPI} ppi, dpi ${DPI}"
echo "换算字号: ${FAMILY} ${PT}"

mkdir -p "$(dirname "$CONF")"
[[ -f "$CONF" ]] || printf '[ClassicUI]\n' > "$CONF"

if grep -q '^Font=' "$CONF"; then
    sed -i "s/^Font=.*/Font=\"${FAMILY} ${PT}\"/" "$CONF"
else
    if grep -q '^\[ClassicUI\]' "$CONF"; then
        sed -i "/^\[ClassicUI\]/a Font=\"${FAMILY} ${PT}\"" "$CONF"
    else
        printf '[ClassicUI]\nFont="%s %s"\n' "$FAMILY" "$PT" >> "$CONF"
    fi
fi
echo "已写入 $CONF"

if command -v fcitx5-remote >/dev/null 2>&1; then
    fcitx5-remote -r >/dev/null 2>&1 || true
else
    pkill -USR1 fcitx5 >/dev/null 2>&1 || true
fi
echo "完成，候选框字号约为 ${PT}pt（序号/注释另由主题控制）"
