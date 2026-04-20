#!/usr/bin/env bash
# 在每个 shell 命令执行前运行。
# 返回 {"permission": "deny"} 会真正阻断命令。
# 返回 {"permission": "ask"} 会弹出用户确认。
#
# 这是 harness 最重要的硬约束点之一。

set -uo pipefail

# 读取 Cursor 传过来的 JSON
input=$(cat)
command=$(echo "$input" | jq -r '.command // empty')

# 默认放行
decision='{"permission":"allow"}'

# ==========================================
# 硬禁区(永不允许,不管什么任务)
# ==========================================

# 强制推送
if echo "$command" | grep -qE '\bgit[[:space:]]+push[[:space:]]+.*(--force|-f)(\b|$)'; then
    decision=$(jq -n '{
        permission: "deny",
        agentMessage: "禁止 force push。如果确实需要(例如修正错误的 commit),请用户手动执行。",
        userMessage: "[harness] 已阻断一次 force push 尝试"
    }')
    echo "$decision"
    exit 0
fi

# 删除根目录或家目录
if echo "$command" | grep -qE '\brm[[:space:]]+-[a-z]*r[a-z]*f[a-z]*[[:space:]]+(/|~|\$HOME)(\b|/|$)'; then
    decision=$(jq -n '{
        permission: "deny",
        agentMessage: "绝对禁止 rm -rf 根目录或家目录。这是严重错误,请用户直接干预。",
        userMessage: "[harness] 已阻断危险的 rm 命令"
    }')
    echo "$decision"
    exit 0
fi

# 改 harness 自身的文件
if echo "$command" | grep -qE '(rm|>|>>|sed[[:space:]]+-i|mv)[[:space:]].*\.cursor/(hooks|rules|agents|commands)/|\.cursor/hooks\.json'; then
    decision=$(jq -n '{
        permission: "deny",
        agentMessage: "你不能修改 harness 的配置文件(.cursor/hooks, .cursor/rules, .cursor/agents, .cursor/commands, .cursor/hooks.json)。这些是 harness 管理的文件,由用户手动维护。",
        userMessage: "[harness] 已阻断对 harness 配置文件的修改"
    }')
    echo "$decision"
    exit 0
fi

# 改验证脚本本身
if echo "$command" | grep -qE '(rm|>|>>|sed[[:space:]]+-i|mv)[[:space:]].*scripts/harness/.*\.sh'; then
    decision=$(jq -n '{
        permission: "deny",
        agentMessage: "你不能修改 verify 脚本来让它通过。如果你认为脚本有 bug,告诉用户,由用户决定是否修改。",
        userMessage: "[harness] 已阻断对 verify 脚本的修改"
    }')
    echo "$decision"
    exit 0
fi

# 从 harness.yaml 读取 protected_paths 并检查
if [ -f "harness.yaml" ] && command -v yq >/dev/null 2>&1; then
    protected_paths=$(yq '.protected_paths[]?' harness.yaml 2>/dev/null)
    if [ -n "$protected_paths" ]; then
        while IFS= read -r pattern; do
            [ -z "$pattern" ] && continue
            # 去掉引号
            pattern=$(echo "$pattern" | tr -d '"')
            # 检查命令是否试图写入/删除匹配的路径
            if echo "$command" | grep -qE "(rm|>|>>|sed[[:space:]]+-i|mv|cp)[[:space:]].*${pattern//\*/.*}"; then
                decision=$(jq -n --arg p "$pattern" '{
                    permission: "ask",
                    agentMessage: ("命令试图修改受保护路径 " + $p + "。这是 harness.yaml 中声明的保护路径。需要用户确认。"),
                    userMessage: ("[harness] 命令试图修改受保护路径 " + $p + ",需确认")
                }')
                echo "$decision"
                exit 0
            fi
        done <<< "$protected_paths"
    fi
fi

# ==========================================
# 需确认(ask)的命令
# ==========================================

# hard reset 会丢失未提交改动
if echo "$command" | grep -qE '\bgit[[:space:]]+reset[[:space:]]+--hard\b'; then
    decision=$(jq -n '{
        permission: "ask",
        agentMessage: "git reset --hard 会丢弃未提交的改动,需要用户确认。"
    }')
    echo "$decision"
    exit 0
fi

# checkout 可能覆盖未提交改动
if echo "$command" | grep -qE '\bgit[[:space:]]+(checkout[[:space:]]+--|restore[[:space:]]+.*--)\b'; then
    decision=$(jq -n '{
        permission: "ask",
        agentMessage: "检出操作可能会覆盖未提交的改动,需要用户确认。"
    }')
    echo "$decision"
    exit 0
fi

# 默认放行
echo "$decision"
