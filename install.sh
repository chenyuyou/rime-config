#!/usr/bin/env bash
# 重建 Rime 配置：上游雾凇 + 个人层（个人文件用软链接，改一处即改仓库）
set -euo pipefail

RIME_ICE="${RIME_ICE:-$HOME/rime-ice}"
RIME_DIR="${RIME_DIR:-$HOME/Library/Rime}"
HERE="$(cd "$(dirname "$0")" && pwd)"

[[ -d "$RIME_ICE" ]] || {
  echo "缺少上游仓库：$RIME_ICE"
  echo "先执行：git clone https://github.com/iDvel/rime-ice.git \"$RIME_ICE\""
  exit 1
}

mkdir -p "$RIME_DIR"

# 1) 上游：方案、词库、Lua、默认配置
rsync -a \
  --exclude '.git' --exclude 'build' --exclude '.github' \
  --exclude '*.custom.yaml' --exclude 'custom_phrase.txt' \
  --exclude 'user.yaml' --exclude 'installation.yaml' \
  "$RIME_ICE"/ "$RIME_DIR"/

# 2) 个人层：软链接，仓库即真相
for f in "$HERE"/*.custom.yaml "$HERE"/custom_phrase.txt; do
  [[ -e "$f" ]] || continue
  ln -sf "$f" "$RIME_DIR/$(basename "$f")"
done

# 3) 重新部署（仅 macOS 鼠鬚管）
SQUIRREL="/Library/Input Methods/Squirrel.app/Contents/MacOS/Squirrel"
if [[ -x "$SQUIRREL" ]]; then "$SQUIRREL" --reload; fi
echo "完成：$RIME_DIR"
