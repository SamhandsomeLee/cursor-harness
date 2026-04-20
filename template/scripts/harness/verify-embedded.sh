#!/usr/bin/env bash
# 嵌入式 C 栈验证脚本(STM32、其他 ARM MCU、裸机 / RTOS 项目通用)。
# 优先从 harness.yaml 的 verify.c-embedded.* 读具体命令。

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

harness_init

# ----------------------------------------
# 编译 —— 嵌入式项目里编译本身就是最硬的验证
# ----------------------------------------
build_cmd=$(yaml_get '.verify.c-embedded.build')
if [ -n "$build_cmd" ]; then
    run_check "embedded build" bash -c "$build_cmd"
else
    # 默认尝试几种常见构建系统
    if [ -f "CMakeLists.txt" ] && [ -d "build" ]; then
        run_check "cmake build" cmake --build build --parallel
    elif [ -f "Makefile" ]; then
        run_check "make" make
    else
        echo "[harness] build: SKIPPED (未找到构建系统,请在 harness.yaml 里声明 verify.c-embedded.build)"
        echo
    fi
fi

# ----------------------------------------
# 静态分析
# ----------------------------------------
analyze_cmd=$(yaml_get '.verify.c-embedded.analyze')
if [ -n "$analyze_cmd" ]; then
    run_check "static analysis (from harness.yaml)" bash -c "$analyze_cmd"
else
    run_optional "cppcheck" "cppcheck" \
        cppcheck --enable=warning,style --error-exitcode=1 --quiet src/
fi

# ----------------------------------------
# 格式检查
# ----------------------------------------
fmt_cmd=$(yaml_get '.verify.c-embedded.format_check')
if [ -n "$fmt_cmd" ]; then
    run_check "format check (from harness.yaml)" bash -c "$fmt_cmd"
else
    if command -v clang-format >/dev/null 2>&1 && [ -f ".clang-format" ]; then
        # 只检查,不修改
        run_check "clang-format check" bash -c '
            find src -type f \( -name "*.c" -o -name "*.h" \) 2>/dev/null |
            xargs -I{} clang-format --dry-run --Werror {} 2>&1
        '
    else
        echo "[harness] format: SKIPPED (clang-format 或 .clang-format 未找到)"
        echo
    fi
fi

# ----------------------------------------
# 镜像大小检查(防止不小心超过 flash 容量)
# ----------------------------------------
size_limit=$(yaml_get '.verify.c-embedded.size_limit_bytes')
size_cmd=$(yaml_get '.verify.c-embedded.size_check')

if [ -n "$size_cmd" ]; then
    run_check "firmware size (from harness.yaml)" bash -c "$size_cmd"
elif [ -n "$size_limit" ]; then
    # 默认检查 build/firmware.elf
    elf_path="build/firmware.elf"
    # 允许 harness.yaml 覆盖路径
    configured_elf=$(yaml_get '.verify.c-embedded.elf_path')
    [ -n "$configured_elf" ] && elf_path="$configured_elf"

    if [ -f "$elf_path" ] && command -v arm-none-eabi-size >/dev/null 2>&1; then
        run_check "firmware 大小 ≤ $size_limit 字节" bash -c "
            size=\$(arm-none-eabi-size '$elf_path' | tail -1 | awk '{print \$1+\$2}')
            echo \"Flash 占用: \$size 字节 (上限 $size_limit)\"
            [ \$size -lt $size_limit ]
        "
    else
        echo "[harness] size check: SKIPPED (未找到 $elf_path 或 arm-none-eabi-size)"
        echo
    fi
fi

# ----------------------------------------
# 测试(可选,嵌入式项目通常有 host-side unit test)
# ----------------------------------------
test_cmd=$(yaml_get '.verify.c-embedded.test')
if [ -n "$test_cmd" ]; then
    run_check "embedded tests (from harness.yaml)" bash -c "$test_cmd"
fi

harness_finalize
