#!/usr/bin/env bash
# 独立的 Scope 检查脚本。
# 对照 .cursor/plans/current.md 的 Scope 小节,检查 git 工作区实际
# 改动的文件是否都在 Scope 内。
#
# 这个脚本是 harness 里最便宜、最有效的"独立观测器"之一——
# 不靠 agent 自述,用 git 的地面真相做判据。

set -uo pipefail

plan_file=".cursor/plans/current.md"

# ----------------------------------------
# 没 plan 文件就不检查,不算失败
# ----------------------------------------
if [ ! -f "$plan_file" ]; then
    echo "[harness] 未找到 .cursor/plans/current.md,跳过范围检查"
    echo "(如果这是 ad-hoc 工作,可以忽略;如果有活动任务,说明 plan 没写好)"
    exit 0
fi

echo "[harness] 对照 plan: $plan_file"

# ----------------------------------------
# 从 plan 的 ## Scope 小节提取文件列表
# ----------------------------------------
# 匹配格式:每个文件一行,以 "- " 开头,直到遇到下一个 "## "
expected=$(awk '
    /^## Scope/ { in_scope = 1; next }
    in_scope && /^## / { in_scope = 0 }
    in_scope && /^- / {
        sub(/^- /, "")
        # 去前后空格和反引号
        gsub(/^[[:space:]]+|[[:space:]]+$/, "")
        gsub(/`/, "")
        if (length($0) > 0) print
    }
' "$plan_file" | sort -u)

if [ -z "$expected" ]; then
    echo "[harness] plan 文件没有 Scope 小节或为空,跳过检查"
    echo "(这通常意味着 plan 写得不完整。考虑在 plan 里加一个 Scope 列表。)"
    exit 0
fi

# ----------------------------------------
# 获取实际被修改/新建的文件(git 视角)
# ----------------------------------------
actual=$(git status --porcelain=v1 2>/dev/null | awk '{
    # porcelain 格式:"XY path" 或 "XY old_path -> new_path"(重命名)
    # 我们要路径字段
    if (NF >= 2) {
        # 如果是 rename,取 -> 后面的
        if ($0 ~ / -> /) {
            n = split($0, parts, " -> ")
            print parts[n]
        } else {
            # 去掉前两列状态字符,剩下是路径
            $1 = ""
            sub(/^[[:space:]]+/, "")
            print
        }
    }
}' | sort -u)

if [ -z "$actual" ]; then
    echo "[harness] 工作区无改动,范围 OK"
    exit 0
fi

# ----------------------------------------
# 差集:实际改过但不在 Scope 里的
# ----------------------------------------
# 用 comm 算差集
unexpected=$(comm -23 <(echo "$actual") <(echo "$expected"))

# ----------------------------------------
# 过滤:harness 自身产生的文件不算违规
# ----------------------------------------
filtered_unexpected=""
while IFS= read -r file; do
    [ -z "$file" ] && continue
    # 过滤掉:
    # - .cursor/edit.log, .cursor/scope-violations.log, .cursor/.shell-fail-count, .cursor/.last-verify-ok
    # - .cursor/plans/current.md (软链/快照)
    # - .cursor/tasks/_meta.yaml 和 INDEX.md(command 会改)
    case "$file" in
        .cursor/edit.log | \
        .cursor/scope-violations.log | \
        .cursor/.shell-fail-count | \
        .cursor/.last-verify-ok | \
        .cursor/plans/current.md | \
        .cursor/plans/archive/* | \
        .cursor/tasks/_meta.yaml | \
        .cursor/tasks/INDEX.md | \
        .cursor/tasks/archive/*)
            continue
            ;;
    esac
    filtered_unexpected+="$file"$'\n'
done <<< "$unexpected"

# 去掉末尾的空行
filtered_unexpected=$(echo "$filtered_unexpected" | sed '/^$/d')

if [ -n "$filtered_unexpected" ]; then
    echo ""
    echo "[harness] Scope 违规 —— 以下文件被修改但不在 plan 的 Scope 中:"
    echo "$filtered_unexpected" | sed 's/^/  - /'
    echo ""
    echo "[harness] 处理方式:"
    echo "  1. 撤回这些改动:  git checkout -- <file>  (对已跟踪文件)"
    echo "                  rm <file>                (对新建文件)"
    echo "  2. 或更新 plan 的 Scope 小节,并在 plan 里说明为什么要动它"
    echo ""
    exit 1
fi

echo "[harness] 范围 OK (${expected} 个文件均在 Scope 内)"
exit 0
