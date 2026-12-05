#!/usr/bin/env bash
set -euo pipefail

WITH_FRONTEND_PRESET=0
DRY_RUN=0

for arg in "$@"; do
  case "$arg" in
    --with-frontend-preset) WITH_FRONTEND_PRESET=1 ;;
    --dry-run) DRY_RUN=1 ;;
    -h|--help)
      echo "用法: bash ./install.sh [--with-frontend-preset] [--dry-run]"
      exit 0
      ;;
    *)
      echo "未知参数: $arg" >&2
      exit 1
      ;;
  esac
done

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_DST="${HOME}/.gemini/config/plugins/gemini-codex-collab"
BIN_DST="${HOME}/.local/bin"

if [[ "$DRY_RUN" -eq 1 ]]; then
  echo "[DryRun] 插件安装目录: ${PLUGIN_DST}"
  echo "[DryRun] 命令安装目录: ${BIN_DST}"
  echo "[DryRun] 附带前端规范模板: ${WITH_FRONTEND_PRESET}"
  exit 0
fi

mkdir -p "${PLUGIN_DST}/rules" "${PLUGIN_DST}/skills/codex-collab" "${BIN_DST}"

cp "${REPO_ROOT}/plugin/gemini-codex-collab/plugin.json" "${PLUGIN_DST}/plugin.json"
cp "${REPO_ROOT}/plugin/gemini-codex-collab/rules/AGENTS.md" "${PLUGIN_DST}/rules/AGENTS.md"
cp "${REPO_ROOT}/plugin/gemini-codex-collab/skills/codex-collab/SKILL.md" "${PLUGIN_DST}/skills/codex-collab/SKILL.md"

if [[ "$WITH_FRONTEND_PRESET" -eq 1 && -f "${REPO_ROOT}/presets/frontend-minimal.md" ]]; then
  printf '\n\n' >> "${PLUGIN_DST}/rules/AGENTS.md"
  awk '/^# 前端界面设计规范/{flag=1} flag' "${REPO_ROOT}/presets/frontend-minimal.md" >> "${PLUGIN_DST}/rules/AGENTS.md"
fi

for cmd in codex-plan codex-worker codex-review; do
  cp "${REPO_ROOT}/bin/unix/${cmd}" "${BIN_DST}/${cmd}"
  chmod +x "${BIN_DST}/${cmd}"
done

echo "安装完成:"
echo "  插件目录: ${PLUGIN_DST}"
echo "  命令目录: ${BIN_DST}"

if [[ ":${PATH}:" != *":${BIN_DST}:"* ]]; then
  echo ""
  echo "提示：${BIN_DST} 尚未在 PATH 中，请将下面这行加入 ~/.zshrc 或 ~/.bashrc："
  echo '  export PATH="$HOME/.local/bin:$PATH"'
fi

echo ""
echo "运行自检:"
"${BIN_DST}/codex-plan" --help | head -n 2
"${BIN_DST}/codex-worker" --help | head -n 2
"${BIN_DST}/codex-review" --help | head -n 2
echo ""
echo "提示：请新开一个 Antigravity 对话以加载最新全局协作规则。"
