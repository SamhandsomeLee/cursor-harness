#!/usr/bin/env bash
# 每次 agent 编辑文件后运行。
# 用途:
#   1. 记录 agent 改了什么(便于复盘)
#   2. 按文件类型自动触发格式化
#   3. 若编辑到 Scope 外文件,静默记录(不阻断,由 stop-gate 和 scope-check 兜底)
#
# 注意:afterFileEdit 是通知型 hook,无法阻断已经发生的修改。
#      真正的阻断在 stop-gate(任务结束时)和 scope-check(验证阶段)。

set -uo pipefail

input=$(cat)
file_path=$(echo "$input" | jq -r '.file_path // empty')

# 空路径直接退
if [ -z "$file_path" ]; then
    exit 0
fi

# ----------------------------------------
# 1. 写编辑日志(便于你查 agent 改过什么)
# ----------------------------------------
log_file=".cursor/edit.log"
mkdir -p ".cursor"
timestamp=$(date '+%Y-%m-%d %H:%M:%S')
echo "[$timestamp] $file_path" >> "$log_file"

# ----------------------------------------
# 2. 自动格式化(按类型)
# ----------------------------------------
# 所有格式化动作都在静默模式,不回显给 agent——
# 格式化是 harness 代管的,不是 agent 的职责。

case "$file_path" in
    *.py)
        if command -v ruff >/dev/null 2>&1; then
            ruff format "$file_path" >/dev/null 2>&1 || true
        elif command -v black >/dev/null 2>&1; then
            black --quiet "$file_path" >/dev/null 2>&1 || true
        fi
        ;;
    *.ts|*.tsx|*.js|*.jsx|*.json|*.md)
        if command -v prettier >/dev/null 2>&1; then
            prettier --write "$file_path" >/dev/null 2>&1 || true
        elif command -v npx >/dev/null 2>&1; then
            # 某些项目 prettier 只装在 node_modules 里
            npx --no-install prettier --write "$file_path" >/dev/null 2>&1 || true
        fi
        ;;
    *.c|*.h|*.cpp|*.hpp|*.cc|*.hh)
        if command -v clang-format >/dev/null 2>&1; then
            clang-format -i "$file_path" >/dev/null 2>&1 || true
        fi
        ;;
    *.go)
        if command -v gofmt >/dev/null 2>&1; then
            gofmt -w "$file_path" >/dev/null 2>&1 || true
        fi
        ;;
    *.rs)
        if command -v rustfmt >/dev/null 2>&1; then
            rustfmt "$file_path" >/dev/null 2>&1 || true
        fi
        ;;
esac

# ----------------------------------------
# 3. Scope 外编辑的软记录
# ----------------------------------------
# 如果编辑到的文件不在当前 plan 的 Scope 里,记一笔到 scope-violations.log
# stop-gate 会读这个日志并决定是否阻断结束。

plan_file=".cursor/plans/current.md"
if [ -f "$plan_file" ]; then
    # 从 plan 的 "## Scope" 段提取文件列表
    scope_list=$(awk '
        /^## Scope/,/^## / {
            if ($0 ~ /^- /) {
                sub(/^- /, "")
                gsub(/^[[:space:]]+|[[:space:]]+$/, "")
                print
            }
        }
    ' "$plan_file")

    # 如果 Scope 非空,检查本次编辑的文件是否在列表里
    if [ -n "$scope_list" ]; then
        if ! echo "$scope_list" | grep -Fxq "$file_path"; then
            # 不在 Scope,记录
            violations_log=".cursor/scope-violations.log"
            echo "[$timestamp] $file_path" >> "$violations_log"
        fi
    fi
fi

# afterFileEdit 是通知型 hook,没有返回值要求,直接退出
exit 0
