#!/usr/bin/env bash
# 每次 shell 命令完成后运行。
# 用途:统计连续失败次数,到阈值时通过 agentMessage 让 agent 停手。
#
# 这是 harness 里的 windup 防护——避免 agent 在失败路径上无限重试。

set -uo pipefail

input=$(cat)
exit_code=$(echo "$input" | jq -r '.exit_code // 0')

counter_file=".cursor/.shell-fail-count"

# 阈值:优先从 harness.yaml 读,否则默认 3
threshold=3
if [ -f "harness.yaml" ] && command -v yq >/dev/null 2>&1; then
    configured=$(yq '.hooks.consecutive_fail_threshold // 3' harness.yaml 2>/dev/null)
    if [ -n "$configured" ] && [ "$configured" != "null" ]; then
        threshold="$configured"
    fi
fi

# 初始化计数文件
mkdir -p .cursor
if [ ! -f "$counter_file" ]; then
    echo "0" > "$counter_file"
fi

current=$(cat "$counter_file" 2>/dev/null || echo "0")
# 防御:非数字则重置
case "$current" in
    ''|*[!0-9]*) current=0 ;;
esac

if [ "$exit_code" = "0" ]; then
    # 成功,清零
    echo "0" > "$counter_file"
    echo '{}'
    exit 0
fi

# 失败,累加
current=$((current + 1))
echo "$current" > "$counter_file"

if [ "$current" -ge "$threshold" ]; then
    # 到阈值,强烈建议 agent 停手
    jq -n --arg n "$current" --arg t "$threshold" '{
        agentMessage: ("[harness 熔断] shell 命令连续失败 " + $n + " 次(阈值 " + $t + ")。\n\n停止重试。不要用相同思路再试一次——三次失败的共同点比任何一次失败都更说明问题。\n\n建议行动:\n- 调用 /checkpoint 做严肃的方向评估\n- 或向用户汇报当前卡点,请求介入\n- 不要修改 verify 脚本或 harness 配置来绕过问题")
    }'
    # 计数器清零,避免后面每次失败都刷同样的消息
    echo "0" > "$counter_file"
else
    echo '{}'
fi
