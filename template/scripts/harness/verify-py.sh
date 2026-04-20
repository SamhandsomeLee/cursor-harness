#!/usr/bin/env bash
# Python 栈验证脚本。
# 优先从 harness.yaml 的 verify.python.* 读具体命令,
# 找不到时回退到合理默认值。

# 找到脚本所在目录,加载共享库
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

harness_init

# ----------------------------------------
# 类型检查
# ----------------------------------------
type_cmd=$(yaml_get '.verify.python.type_check')
if [ -n "$type_cmd" ]; then
    run_check "python type-check (from harness.yaml)" bash -c "$type_cmd"
else
    # 默认:优先 mypy
    run_optional "mypy" "mypy 类型检查" python -m mypy .
fi

# ----------------------------------------
# Lint
# ----------------------------------------
lint_cmd=$(yaml_get '.verify.python.lint')
if [ -n "$lint_cmd" ]; then
    run_check "python lint (from harness.yaml)" bash -c "$lint_cmd"
else
    if command -v ruff >/dev/null 2>&1; then
        run_check "ruff lint" ruff check .
    elif command -v flake8 >/dev/null 2>&1; then
        run_check "flake8 lint" flake8 .
    else
        echo "[harness] lint: SKIPPED (no linter found)"
        echo
    fi
fi

# ----------------------------------------
# 格式检查
# ----------------------------------------
fmt_cmd=$(yaml_get '.verify.python.format_check')
if [ -n "$fmt_cmd" ]; then
    run_check "python format (from harness.yaml)" bash -c "$fmt_cmd"
else
    if command -v ruff >/dev/null 2>&1; then
        run_check "ruff format check" ruff format --check .
    elif command -v black >/dev/null 2>&1; then
        run_check "black format check" black --check .
    else
        echo "[harness] format: SKIPPED (no formatter found)"
        echo
    fi
fi

# ----------------------------------------
# 测试
# ----------------------------------------
test_cmd=$(yaml_get '.verify.python.test')
if [ -n "$test_cmd" ]; then
    run_check "python tests (from harness.yaml)" bash -c "$test_cmd"
else
    run_optional "pytest" "pytest" python -m pytest -x --tb=short
fi

harness_finalize
