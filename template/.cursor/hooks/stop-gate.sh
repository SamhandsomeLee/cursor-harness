#!/usr/bin/env bash
# agent 准备停止时运行。
# 返回 {"decision": "block", "reason": "..."} 可以阻止 agent 结束,
# 让它必须完成必要的收尾步骤。
#
# 这是 harness 里"验证层"最硬的那一块——没通过验证不允许结束。

set -uo pipefail

input=$(cat)
status=$(echo "$input" | jq -r '.status // empty')

# ----------------------------------------
# 只在 "completed" 时做校验
# aborted / error 都放过(用户主动中断,不该被再拦)
# ----------------------------------------
if [ "$status" != "completed" ]; then
    echo '{}'
    exit 0
fi

# ----------------------------------------
# 若没有活动任务,放过(说明是 ad-hoc 会话)
# ----------------------------------------
meta_file=".cursor/tasks/_meta.yaml"
active_id=""
if [ -f "$meta_file" ] && command -v yq >/dev/null 2>&1; then
    active_id=$(yq '.active_task' "$meta_file" 2>/dev/null | tr -d '"')
fi

if [ -z "$active_id" ] || [ "$active_id" = "null" ] || [ "$active_id" = "~" ]; then
    echo '{}'
    exit 0
fi

# ----------------------------------------
# 若工作区无改动,放过(没代码改动,不必强制 verify)
# ----------------------------------------
has_changes=0
if ! git diff --quiet 2>/dev/null; then
    has_changes=1
fi
if ! git diff --cached --quiet 2>/dev/null; then
    has_changes=1
fi
if [ -n "$(git ls-files --others --exclude-standard 2>/dev/null)" ]; then
    has_changes=1
fi

if [ "$has_changes" -eq 0 ]; then
    echo '{}'
    exit 0
fi

# ----------------------------------------
# 检查 scope-violations.log(after-edit 记录的)
# ----------------------------------------
violations_log=".cursor/scope-violations.log"
if [ -f "$violations_log" ] && [ -s "$violations_log" ]; then
    violations=$(cat "$violations_log")
    jq -n --arg v "$violations" '{
        decision: "block",
        reason: ("任务期间对 Scope 外文件的编辑被记录:\n" + $v + "\n\n要么撤回这些改动(git checkout -- <file>),要么更新 .cursor/plans/current.md 的 Scope 小节并说明为什么要动它。处理完后清空 .cursor/scope-violations.log,再尝试结束。")
    }'
    exit 0
fi

# ----------------------------------------
# 检查 scope-check 是否通过
# ----------------------------------------
scope_check=".cursor/../scripts/harness/scope-check.sh"
# 兼容两种路径
[ ! -f "scripts/harness/scope-check.sh" ] || scope_check="scripts/harness/scope-check.sh"
if [ -f "$scope_check" ]; then
    if ! bash "$scope_check" >/dev/null 2>&1; then
        # 再跑一次拿输出
        scope_output=$(bash "$scope_check" 2>&1 || true)
        jq -n --arg o "$scope_output" '{
            decision: "block",
            reason: ("Scope 校验未通过,不允许结束任务。输出:\n" + $o)
        }'
        exit 0
    fi
fi

# ----------------------------------------
# 检查验证 marker
# ----------------------------------------
marker=".cursor/.last-verify-ok"
if [ ! -f "$marker" ]; then
    jq -n '{
        decision: "block",
        reason: "本次任务没有运行验证脚本(未找到 .cursor/.last-verify-ok 标记)。请根据改动的文件类型运行 scripts/harness/verify-*.sh,通过后再结束。\n如果你认为本任务确实不需要 verify(例如纯文档改动),请手动执行:touch .cursor/.last-verify-ok,并在任务的完成标准里留下原因说明。"
    }'
    exit 0
fi

# ----------------------------------------
# marker 的时间戳必须晚于最近的代码改动
# ----------------------------------------
# 找出最近被修改的源文件,和 marker 对比
# 只查项目中常见源码扩展名,避开 node_modules / .venv 等
recent_edit=$(find . -type f \
    \( -name "*.py" -o -name "*.ts" -o -name "*.tsx" -o -name "*.js" -o -name "*.jsx" \
       -o -name "*.c" -o -name "*.h" -o -name "*.cpp" -o -name "*.hpp" \
       -o -name "*.go" -o -name "*.rs" -o -name "*.java" \) \
    -not -path "./node_modules/*" \
    -not -path "./.venv/*" \
    -not -path "./venv/*" \
    -not -path "./build/*" \
    -not -path "./dist/*" \
    -not -path "./.git/*" \
    -newer "$marker" 2>/dev/null | head -5)

if [ -n "$recent_edit" ]; then
    jq -n --arg files "$recent_edit" '{
        decision: "block",
        reason: ("验证标记(.cursor/.last-verify-ok)存在,但以下代码文件在最后一次验证之后被修改了:\n" + $files + "\n\n请重新运行 verify 脚本。")
    }'
    exit 0
fi

# ----------------------------------------
# 所有检查通过,提醒用户正式完成任务
# ----------------------------------------
# 活动任务非空 + 验证已过 → 强烈建议用户运行 /complete-task
# 但不硬阻断(用户可能就是要中断休息,明天再 /complete-task)
# 这里给一个 agentMessage 的提示即可,不 block
jq -n --arg id "$active_id" '{
    decision: "approve",
    reason: ("验证已通过,活动任务 " + $id + " 还未运行 /complete-task。如果确实要结束此任务,运行 /complete-task 以更新状态图。")
}'
