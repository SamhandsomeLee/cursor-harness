#!/usr/bin/env bash
# scripts/harness/lib/common.sh
# 所有 verify-*.sh 共用的函数。用法:source 这个文件。

# 使用前调用一次,设置严格模式但不在首个失败处退出
# (我们要跑完所有检查再汇总)
harness_init() {
    set -uo pipefail
    FAILED=0
    SEP="========================================"
}

# 跑一个检查。用法:run_check "检查名" 命令 参数...
run_check() {
    local name="$1"; shift
    echo "$SEP"
    echo "[harness] $name"
    echo "$SEP"
    if "$@"; then
        echo "[harness] $name: PASS"
    else
        echo "[harness] $name: FAIL"
        FAILED=1
    fi
    echo
}

# 跑一个可选检查:工具不存在就跳过,不算失败
run_optional() {
    local tool="$1"
    local name="$2"; shift 2
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "[harness] $name: SKIPPED (tool '$tool' not found)"
        echo
        return 0
    fi
    run_check "$name" "$@"
}

# 最后调用,汇总退出码、管理 marker 文件
harness_finalize() {
    echo "$SEP"
    if [ "$FAILED" -eq 0 ]; then
        echo "[harness] 所有检查通过"
        # 打通过标记,供 stop-gate 使用
        mkdir -p .cursor
        touch .cursor/.last-verify-ok
        exit 0
    else
        echo "[harness] 一项或多项检查失败"
        # 清除标记,防止未通过的状态被混淆
        rm -f .cursor/.last-verify-ok
        exit 1
    fi
}

# 从 harness.yaml 读一个字段。用法:yaml_get '.verify.python.lint'
# 返回字段值或空字符串。
yaml_get() {
    local path="$1"
    if [ -f "harness.yaml" ] && command -v yq >/dev/null 2>&1; then
        local val
        val=$(yq "$path // \"\"" harness.yaml 2>/dev/null | tr -d '"')
        if [ "$val" != "null" ]; then
            echo "$val"
        fi
    fi
}
