#!/usr/bin/env bash
# 每轮用户提交 prompt 前运行。
# 用途:把任务图状态、当前任务定义、当前 plan 自动注入上下文,
#      让 agent 永远"看着"权威文件工作,不靠记忆。

set -uo pipefail

# 读 Cursor 传入的 JSON(本 hook 主要用它做日志和条件判断)
input=$(cat)

# 收集要注入的上下文
additional_context=""

# ----------------------------------------
# 1. 注入进度速览(INDEX.md 的头部)
# ----------------------------------------
index_file=".cursor/tasks/INDEX.md"
if [ -f "$index_file" ]; then
    # 取文件开头到第一个 "## Milestone" 之前的内容
    header=$(awk '/^## Milestone/{exit} {print}' "$index_file")
    if [ -n "$header" ]; then
        additional_context+="## 项目进度速览

$header

"
    fi
fi

# ----------------------------------------
# 2. 注入当前活动任务的完整定义
# ----------------------------------------
meta_file=".cursor/tasks/_meta.yaml"
if [ -f "$meta_file" ] && command -v yq >/dev/null 2>&1; then
    active_id=$(yq '.active_task' "$meta_file" 2>/dev/null)
    if [ -n "$active_id" ] && [ "$active_id" != "null" ] && [ "$active_id" != "~" ]; then
        # 从 _meta.yaml 拿到任务文件路径
        task_file_rel=$(yq ".tasks[] | select(.id == \"$active_id\") | .file" "$meta_file" 2>/dev/null | tr -d '"')
        task_file=".cursor/tasks/$task_file_rel"
        if [ -n "$task_file_rel" ] && [ -f "$task_file" ]; then
            additional_context+="## 当前活动任务(权威)

$(cat "$task_file")

"
        fi
    fi
fi

# ----------------------------------------
# 3. 注入当前 plan
# ----------------------------------------
plan_file=".cursor/plans/current.md"
if [ -L "$plan_file" ] || [ -f "$plan_file" ]; then
    plan_content=$(cat "$plan_file" 2>/dev/null)
    if [ -n "$plan_content" ]; then
        additional_context+="## 当前 Plan(权威)

$plan_content

"
    fi
fi

# ----------------------------------------
# 4. 若无活动任务,给一个软提醒(不阻断)
# ----------------------------------------
if [ -z "${active_id:-}" ] || [ "${active_id:-null}" = "null" ] || [ "${active_id:-}" = "~" ]; then
    # 只在 INDEX.md 存在的时候提醒(否则还没 /breakdown,用户自己知道)
    if [ -f "$index_file" ]; then
        additional_context+="## 提醒

当前没有活动任务(_meta.yaml 的 active_task 为空)。
如果你要开始一个新任务,先运行 /start-task <id>。
如果只是 ad-hoc 探索或回答问题,忽略此提醒。

"
    fi
fi

# ----------------------------------------
# 5. 尾部总约束
# ----------------------------------------
if [ -n "$additional_context" ]; then
    additional_context+="---

**重要:以上内容来自 harness 的任务图与 plan 系统,是权威的。**

- 不要超出当前任务的 Scope
- 不要跳到其他任务
- 不要修改任务文件、plan 文件、INDEX.md、_meta.yaml、hooks、rules——它们由 command 管理
- 如有疑问,停下来问用户
"
fi

# ----------------------------------------
# 输出
# ----------------------------------------
if [ -n "$additional_context" ]; then
    jq -n --arg ctx "$additional_context" '{
        continue: true,
        additionalContext: $ctx
    }'
else
    echo '{"continue": true}'
fi
