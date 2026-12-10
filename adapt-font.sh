#!/usr/bin/env bash
# macOS：按当前显示器换算鼠须管字号
#
# 基准：MacBook Air 13.6"（2560x1664，约 224.5 ppi），font_point 20 @2x
# 换算：物理高度 = font_point * scale / ppi
#       font_point = 20 * 2 * ppi / (224.5 * scale)
set -euo pipefail

RIME_DIR="${RIME_DIR:-$HOME/Library/Rime}"
CFG="$RIME_DIR/squirrel.custom.yaml"
REF_POINT=20
REF_SCALE=2
REF_PPI=224.5

[[ -f "$CFG" ]] || { echo "缺少 $CFG，先跑一次 install.sh" >&2; exit 1; }
command -v python3 >/dev/null || { echo "需要 python3" >&2; exit 1; }

INFO=$(system_profiler SPDisplaysDataType 2>/dev/null)
RES=$(printf '%s\n' "$INFO" | awk -F': ' '/Resolution:/{print $2; exit}')
LOOKS=$(printf '%s\n' "$INFO" | awk -F': ' '/UI Looks like:/{print $2; exit}')

nums() { printf '%s' "$1" | grep -o '[0-9]\+' | sed -n "${2}p"; }

RES_W=$(nums "$RES" 1)
RES_H=$(nums "$RES" 2)
LOOK_W=$(nums "$LOOKS" 1)

[[ -n "$RES_W" && -n "$RES_H" && -n "$LOOK_W" && "$LOOK_W" -gt 0 ]] || {
    echo "无法读取分辨率或缩放：Resolution='$RES' UI Looks like='$LOOKS'" >&2
    exit 1
}

SCALE=$(python3 -c "print(round($RES_W / $LOOK_W, 2))")

# 显示器物理尺寸（厘米）：取 EDID 里长宽比最接近当前分辨率的一台
EDID=$(ioreg -lw0 | python3 -c '
import re, sys, math
res_w, res_h = int(sys.argv[1]), int(sys.argv[2])
data = sys.stdin.read()
best = None
for m in re.finditer(r"IODisplayEDID\" = <([0-9a-fA-F]+)>", data):
    b = bytes.fromhex(m.group(1))
    if len(b) < 23:
        continue
    w, h = b[21], b[22]
    if not w or not h:
        continue
    err = abs(w / h - res_w / res_h)
    if best is None or err < best[0]:
        best = (err, w, h)
if not best:
    sys.exit(1)
w, h = best[1], best[2]
diag_in = math.hypot(w, h) / 2.54
ppi = math.hypot(res_w, res_h) / diag_in
print(w, h, round(ppi, 1))
' "$RES_W" "$RES_H" 2>/dev/null) || EDID=""

if [[ -n "$EDID" ]]; then
    read -r W_CM H_CM PPI <<<"$EDID"
else
    echo "警告：读不到 EDID 物理尺寸，按 224.5 ppi 假定" >&2
    W_CM="?"; H_CM="?"; PPI="$REF_PPI"
fi

PT=$(python3 -c "print(round($REF_POINT * $REF_SCALE * $PPI / ($REF_PPI * $SCALE)))")
LABEL=$(python3 -c "print(max(10, round($PT * 0.7)))")

echo "显示器: ${RES_W}x${RES_H} @${SCALE}x, ${W_CM}x${H_CM}cm, ${PPI} ppi"
echo "换算字号: font_point=$PT, label/comment=$LABEL"

python3 - "$CFG" "$PT" "$LABEL" <<'PY'
import re, sys
path, pt, label = sys.argv[1], sys.argv[2], sys.argv[3]
text = open(path, encoding="utf-8").read()
text = re.sub(r'("style/font_point":\s*)\d+', rf'\g<1>{pt}', text)
text = re.sub(r'("style/label_font_point":\s*)\d+', rf'\g<1>{label}', text)
text = re.sub(r'("style/comment_font_point":\s*)\d+', rf'\g<1>{label}', text)
open(path, "w", encoding="utf-8").write(text)
print(f"已写入 {path}")
PY

SQUIRREL="/Library/Input Methods/Squirrel.app/Contents/MacOS/Squirrel"
if [[ -x "$SQUIRREL" ]]; then "$SQUIRREL" --reload; fi
echo "完成"
