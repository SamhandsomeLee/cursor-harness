# /verify

主动触发验证流程。通常在 /implement 完成时自动调用,但也可以手动
运行(例如你中途想检查一下进度)。

## 步骤

### 0. 环境自检（必须先做；否则 SKIPPED 会把"真失败"伪装成 exit 0）

按 `.cursor/rules/10-verify-integrity.mdc` 第 6 条，shell 必须是
**Git Bash**，不能是 WSL。先打印并贴给用户：

```bash
command -v bash                  # 期望 /usr/bin/bash（Git Bash 视角）
command -v yq && yq --version    # 期望 yq v4.x
```

再按当前任务涉及的 stack 列出关键工具，每一项都要求 `command -v`
非空；任何一项缺失都**立即停止**后续验证，向用户汇报，让用户先
补齐环境再重跑。

- **c-embedded**：`make`、`arm-none-eabi-gcc`、`arm-none-eabi-size`
- **python**：`python` 或 `uv`、`pytest`（或 harness.yaml 里声明的等价命令）
- **typescript**：`node`、`npm` / `pnpm` / `yarn`

如当前 shell 是 `C:\Windows\System32\bash.exe`（WSL），**不要**
继续——向用户汇报："verify 未执行，当前 shell 是 WSL，harness
脚本请改在 Git Bash 中执行。"

### 1. 识别受影响的 stack

扫描 `git status`，看改动的文件是哪些类型：

- `.py` → Python stack
- `.ts/.tsx/.js/.jsx` → TS stack
- `.c/.h/.cpp/.hpp/.s` → 嵌入式 C stack
- `.go` → Go stack
- 其他 → 根据 `harness.yaml` 的配置

### 2. 按 `harness.yaml` 的 `verify` 节调用对应脚本，**输出必须落盘**

一律用 `tee` 把合并后的 stdout+stderr 落到 `.cursor/.last-verify.log`；
**不要**只在终端里看一眼就凭记忆汇报。若一个任务改动跨多个 stack，
全部跑，每跑一次 **覆盖写** 该日志：

```bash
bash scripts/harness/verify-embedded.sh 2>&1 | tee .cursor/.last-verify.log
echo "__verify_exit__=${PIPESTATUS[0]}" >> .cursor/.last-verify.log
```

python 栈等同替换脚本路径。

### 3. 然后必跑 `scope-check.sh`，同样落盘

```bash
bash scripts/harness/scope-check.sh 2>&1 | tee .cursor/.last-scope-check.log
echo "__scope_exit__=${PIPESTATUS[0]}" >> .cursor/.last-scope-check.log
```

### 4. 报告验证结果：贴**日志文件**末尾，不是凭记忆写

报告格式（都要来自 `cat .cursor/.last-*.log | tail -N`，不要"抄写"、
不要"总结"、不要"补齐成更通顺的版本"）：

```text
## verify-<stack>.sh 尾部（来自 .cursor/.last-verify.log）
<原样粘贴最后 ~30 行>
__verify_exit__=<0 或非 0>

## scope-check.sh 尾部（来自 .cursor/.last-scope-check.log）
<原样粘贴最后 ~30 行>
__scope_exit__=<0 或非 0>
```

同时统计并明说：

- `[verify]` 里 `PASS`、`FAIL`、`SKIPPED` 各几项
- 若 `SKIPPED ≥ 2` 或该 stack 的**最硬一项**（c-embedded 的
  `embedded build`、python 的 `pytest` 等）是 SKIPPED，**即使
  `__verify_exit__=0`**，也在汇报里明确写：

  > `[warn] 验证实际未跑：以下关键步被 SKIPPED —— <list>；
  > 在修复这些之前不得声明"验证通过"`。

### 5. 任一脚本失败

- **不要声明验证通过**。
- 分析失败原因（类型错误 / 测试失败 / scope 违规），给出可执行的
  修复建议，**等用户确认**再动手。
- **禁止**改 `scripts/harness/*.sh` 以让它通过（`00-core.mdc` §完成
  的定义；`before-shell.sh` 会硬阻断对验证脚本的写入）。
- **禁止** scope-check 失败时扩 Scope 糊弄通过（见
  `10-verify-integrity.mdc` 第 4 条的反模式清单）。

### 6. 全部通过

- `verify-*.sh` 自己会创建 `.cursor/.last-verify-ok`。
- 只有 `__verify_exit__=0`、`__scope_exit__=0`、且第 4 步的
  `SKIPPED` 告警也不触发时，才能告诉用户："验证全部通过。如果任务
  完成，可以运行 /complete-task。"
- 只要其中任何一项不满足，明说不满足哪一条，不得仅凭 marker 文件
  就宣告可以进入 /complete-task。

## 纪律

- **永远贴真实落盘输出。** "看起来通过了"不行；"根据我的理解应该
  是 ..."也不行——只贴 `cat .cursor/.last-*.log` 的原文。
- **永远不改脚本让它过。** 如果你觉得脚本有 bug，告诉用户，让用户
  决定要不要改。
- **scope-check 不可跳过。** 即使你觉得改动范围都在 plan 内，也要
  跑这个脚本——plan 里声明的 Scope 可能和你记忆里的不一样。
- **SKIPPED ≠ PASS。** 工具缺失产生的 SKIPPED 必须上报，不能伪装
  成"验证通过"。
