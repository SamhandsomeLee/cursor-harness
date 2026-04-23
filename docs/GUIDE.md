# 使用指南

这份文档覆盖 harness 的完整使用流程:从零初始化、日常工作流、
跨项目复用、常见故障排查。

如果你还没读过 `README.md`,先读它了解整体定位。
如果你想了解 harness 背后的设计哲学,读 `docs/ARCHITECTURE.md`。
如果你想看一个端到端示例,读 `docs/WORKFLOW.md`。

---

## 1. 安装(首次使用)

### 1.1 前置依赖

- **Cursor**:2.4 或更高版本(需要 subagent、完整 hook 事件、skills)
- **操作系统**:macOS 或 Linux(hook 脚本是 bash)
- **命令行工具**:
  - `git`(必备)
  - `jq`(hook 脚本解析 JSON)
  - `yq`(hook 脚本解析 YAML)
  - `bash` 4.0+
- **模型访问**:Cursor 内部的 Composer 2 + Claude 系列

macOS 安装依赖:
```bash
brew install jq yq
```

Ubuntu/Debian:
```bash
sudo apt install jq
# yq 要从 GitHub 下最新二进制,apt 的 yq 是另一个包(不兼容)
sudo wget -qO /usr/local/bin/yq \
    https://github.com/mikefarah/yq/releases/latest/download/yq_linux_amd64
sudo chmod +x /usr/local/bin/yq
```

### 1.2 复制 harness 到你的项目

假设你的项目在 `~/my-project/`:

```bash
cd ~/my-project

# 复制 .cursor/ 下所有东西
cp -r /path/to/cursor-harness/template/.cursor ./

# 复制 scripts/
cp -r /path/to/cursor-harness/template/scripts ./

# 复制主 harness.yaml 模板(改名,去掉 .example)
cp /path/to/cursor-harness/template/harness.yaml.example ./harness.yaml

# 把 .gitignore 补充内容追加到项目的 .gitignore
cat /path/to/cursor-harness/template/.gitignore.harness >> .gitignore
```

### 1.3 给脚本加执行权限

```bash
chmod +x .cursor/hooks/*.sh
chmod +x scripts/harness/*.sh
```

### 1.4 填 harness.yaml

打开 `harness.yaml`,按你的项目实际情况修改:

- `project_type` 和 `risk_tier`(仅描述用)
- `stacks` 列表
- `verify.<stack>` 下的具体命令(用你项目的实际包管理器和工具链)
- `protected_paths` 列表(保留 harness 自身那几条,再加你项目特定的)
- `model_policy`(按需调整)

参考 `examples/stm32-project/harness.yaml` 或
`examples/python-project/harness.yaml` 看其他栈的写法。

### 1.5 重启 Cursor

关掉 Cursor 再打开。这一步是让 Cursor 重新加载 `.cursor/hooks.json`。

### 1.6 验证安装

在 Cursor 中打开项目,输入 `/` 应该能看到自定义 commands
(`/breakdown`、`/start-task`、等)。

手动跑一次 verify 脚本验证环境:
```bash
bash scripts/harness/verify-py.sh   # 或对应你栈的脚本
```

应该能正常运行(即使项目里还没代码,也应该输出"SKIPPED"而不是报错)。

---

## 2. 项目初始化(有了 harness 之后,开始新项目)

### 2.1 写设计文档

在 `docs/design.md` 写你的项目设计。不管是你自己写、还是和 Claude
在别的 chat 里对谈产出,最终要有一份 Markdown 文档描述整个项目。

**这份文档的质量决定任务图的质量**。花时间写好它。至少应包含:
- 项目目标
- 核心模块划分
- 各模块职责
- 关键约束(性能、兼容性、安全、设计决策)
- 用户场景 / 主流程

不必一次写完美。初版可以粗一些,之后通过 `/sync-tasks` 支持
设计演化。

### 2.2 生成任务图草稿

**切到 Claude Opus 或 Sonnet。** 这一步的决策质量决定整个项目。

在 Cursor chat 里:
```
/breakdown
```

agent 会读 design.md,产出 `.cursor/tasks/DRAFT.md`。**不会**
创建任何真实任务文件。

### 2.3 审阅 DRAFT.md

**认真读一遍**。重点看:

- **粒度是否合适**:一个任务应该 1-4 小时能做完。过大标 `SPLIT`,
  过小可以 `MERGE with <id>`。
- **依赖关系**:`depends_on` 是否准确。技术依赖(A 的产物给 B)
  和认知依赖(A 验证假设给 B)都要列。
- **不确定的边界**:DRAFT 里专门有一节列 agent 拿不准的地方。
  你来拍板。
- **milestone 分组**:看是否合理。不合理可以重组。
- **rationale**:每个任务为什么单独成一个任务,解释要站得住。

直接编辑 DRAFT.md。调整到你满意。

### 2.4 固化任务图

```
/breakdown-confirm
```

这一步不需要强模型,因为只是把 DRAFT 的结构化数据物化成真实文件。
Composer 2 或其他都行。

完成后你会得到:
```
.cursor/tasks/
├── INDEX.md                      (任务图总览)
├── _meta.yaml                    (机器可读元数据)
├── milestone-1-<slug>/
│   ├── 001-<slug>.md
│   ├── 002-<slug>.md
│   └── ...
├── milestone-2-<slug>/
│   └── ...
└── archive/
    └── DRAFT-<timestamp>.md      (原 DRAFT 的归档)
```

把这些 commit 到 git。

### 2.5 开始做第一个任务

```
/start-task 001
```

(详见下一节)

---

## 3. 日常工作流

### 3.1 一个任务的完整生命周期

```
1. /start-task <id>   (切到 Sonnet/Opus 做 plan 展开)
   ↓
   审阅 .cursor/plans/current.md
   ↓
2. /implement          (切到 Composer 2 执行)
   ↓
3. /verify             (自动跑,也可手动触发)
   ↓ (通过)
4. /review             (切到 Sonnet,独立审查)
   ↓ (ship)
5. /complete-task      (状态流转)
   ↓
   提示下一个可启动任务
```

### 3.2 模型切换时机

harness 不会替你切 Cursor 内部的模型。每个阶段提示你切到什么,
你手动在 Cursor 的模型选择器里换。

| 阶段 | 命令 | 建议模型 | 为什么 |
|---|---|---|---|
| 拆任务 | `/breakdown` | Claude Opus | 决策杠杆最大 |
| 同步任务 | `/sync-tasks` | Claude Sonnet/Opus | 同上 |
| 启动任务(展 plan) | `/start-task` | Claude Sonnet | plan 决定质量 |
| 实现 | `/implement` | Composer 2 | 执行阶段 token 大头,省钱 |
| 验证 | `/verify` | 任意 | 脚本化,不依赖模型 |
| 代码评审 | `/code-review` | Claude Sonnet(且**和 implement 不同**) | 独立观测器(代码质量维度) |
| 评审 | `/review` | Claude Sonnet(且**和 implement 不同**) | 独立观测器(任务完成度维度) |
| 完成 | `/complete-task` | 任意 | 机械操作 |
| 熔断反思 | `/checkpoint` | Claude Sonnet | 需要跳出当前思维 |

**关键纪律**:`/review` 和 `/code-review` 用的模型必须和 `/implement`
不同,否则失去独立观测器的意义。如果都用 Composer 2,相当于没有
review。

**两种评审的分工**:
- `/review` → verifier subagent:**任务完成度守门员**,在 `/complete-task`
  之前做,问"按 plan 做完了吗"
- `/code-review` → reviewer subagent:**综合代码评审**,可随时触发,问
  "代码本身写得怎么样"(质量 / 风险 / 设计三维)
- 两者互补不替代。典型序列:`/verify → /code-review(可选) → /review → /complete-task`

### 3.3 任务状态的管理

任务可能处于五种状态之一:

- `todo`: 待做
- `in-progress`: 进行中(全局只能有一个)
- `done`: 完成
- `abandoned`: 放弃
- `blocked`: 阻塞(手动设置,表示发现了外部依赖)

状态流转只能通过 command,不要手动改 `_meta.yaml` 或任务文件的
`status` 字段——否则 harness 的各种检查会失效。

### 3.4 在任务中被打断

比如你做到一半被叫开会,或发现要先做另一个任务:

```
/pause-task
```

这会把当前任务退回 `todo` 状态,保留 plan,清空 active_task。
之后可以:
- `/start-task <other-id>` 做别的任务
- 或稍后 `/start-task <same-id>` 恢复

### 3.5 设计文档变更

两种流程都支持,按当下情况选:

**流程 A:先改设计,再同步任务**
```
/pause-task              (如果当前有任务)
# 编辑 docs/design.md
/sync-tasks              (切到 Sonnet/Opus)
# 审阅 .cursor/tasks/SYNC-DRAFT.md,编辑调整
# (目前 /sync-confirm 未实现,手动按 SYNC-DRAFT 更新任务文件
#  并更新 _meta.yaml 的 design_doc_hash)
/start-task <id>         (继续原任务或其他)
```

**流程 B:直接改任务文件**
如果设计变更很局部,你可以:
1. 手动修改对应任务的 `.md` 文件
2. 手动更新 `docs/design.md` 相关章节
3. 更新 `_meta.yaml` 的 `design_doc_hash`(跑 `sha256sum docs/design.md`)
4. 继续做

流程 A 更稳,流程 B 更快。高风险改动用 A,小范围调整用 B。

---

## 4. 跨项目复用

### 4.1 新项目初始化清单

假设你有一个新项目 `~/another-project/`:

```bash
cd ~/another-project

# 方式一:从 cursor-harness 根目录复制(如果你保留了一份)
cp -r /path/to/cursor-harness/template/.cursor ./
cp -r /path/to/cursor-harness/template/scripts ./
cp /path/to/cursor-harness/template/harness.yaml.example ./harness.yaml
cat /path/to/cursor-harness/template/.gitignore.harness >> .gitignore
chmod +x .cursor/hooks/*.sh scripts/harness/*.sh

# 方式二:从你已有的项目复制(更新鲜,包含你的改动)
cp -r ~/my-existing-project/.cursor ./
cp -r ~/my-existing-project/scripts ./
cp ~/my-existing-project/harness.yaml ./harness.yaml
# 清理上一个项目的状态文件
rm -rf .cursor/tasks/milestone-* .cursor/plans/task-*.md
echo "" > .cursor/tasks/INDEX.md   # 或复制空模板
# 然后按项目类型调整 harness.yaml
```

**唯一需要改的文件是 `harness.yaml`**。其他文件(rules、commands、
hooks、agents、verify 脚本)跨项目一字不改。

### 4.2 新技术栈怎么加

假设你新项目用了一个现有 verify 脚本不支持的栈(比如 Rust):

1. 在 `harness.yaml` 的 `stacks` 列表加 `rust`
2. 在 `scripts/harness/` 下新建 `verify-rust.sh`,模板参考 `verify-py.sh`:
   - `source "$SCRIPT_DIR/lib/common.sh"` 载入共享函数
   - `harness_init` 初始化
   - `run_check "cargo build" cargo build --release`
   - `run_optional "clippy" "cargo clippy" cargo clippy -- -D warnings`
   - `run_check "cargo test" cargo test`
   - `harness_finalize`
3. 加到 `harness.yaml` 的 `verify.rust` 节(可选,用于覆盖默认命令)
4. `chmod +x scripts/harness/verify-rust.sh`

完成。后续流程不变。

### 4.3 调整 harness 本身

harness 在用的过程中你会发现一些地方不顺手——比如某条 rule 太
严或太松,某个 command 的步骤不合适。

**修改原则**:
- 改 rule 和 command 的内容:直接编辑对应文件
- 改 hook 的行为:编辑 `.cursor/hooks/*.sh`
- 改默认 verify 逻辑:编辑 `scripts/harness/verify-*.sh` 和 `lib/common.sh`

**建议**:把你改过的 harness 也 commit 到项目 git,或维护一份
"你自己的 harness 模板"用来开新项目。这就是跨项目沉淀你的工程
习惯的方式。

---

## 5. 故障排查

### 5.1 hook 好像没跑

检查清单:

1. `.cursor/hooks.json` 存在且格式正确?
2. hook 脚本有执行权限?
   ```bash
   ls -l .cursor/hooks/*.sh   # 应该看到 rwx
   ```
3. 重启过 Cursor?(hook 配置改了必须重启)
4. 手动跑一下 hook 脚本看有没有错:
   ```bash
   echo '{}' | .cursor/hooks/before-prompt.sh
   # 应该输出一个合法的 JSON
   ```
5. Cursor 的开发者面板里看有没有 hook 相关的报错

### 5.2 `yq` 或 `jq` 未找到

hook 脚本强依赖这两个工具。在某些系统上 `yq` 有两个不同的实现
(mikefarah 的 Go 版本 vs python-yq),**必须用 mikefarah 的 Go 版本**,
因为语法不同。

验证:
```bash
yq --version    # 应该显示类似 "v4.x.x" 的版本(Go 版本)
                # 如果显示 "yq 3.x" 是 python 版本,需要替换
```

### 5.3 scope-check 总是误报

常见原因:

- **plan 的 Scope 没写全**:补上缺的文件
- **Scope 写了但格式不对**:必须是 `- path/to/file.ext`,一行一个,
  在 `## Scope` 标题之后,下一个 `## ` 之前
- **路径格式不一致**:plan 里写 `src/auth.py`,git 看到的是
  `./src/auth.py`。用 git 的路径(相对项目根,不带 `./`)

### 5.4 stop-gate 拒绝结束

读它给的 reason,通常三类:

- **scope-violations.log 非空**:agent 改了 Scope 外的文件。
  要么撤回那些改动,要么更新 plan 的 Scope,然后 `rm .cursor/scope-violations.log` 清空日志
- **scope-check 不过**:同上
- **没有 .last-verify-ok**:先跑 verify 脚本
- **最近代码修改晚于 verify 标记**:重新跑 verify

### 5.5 /start-task 一直报"已有活动任务"

说明上一个任务没正确关闭。选项:

- 如果确实在做上一个任务,先 `/complete-task` 或 `/pause-task`
- 如果状态错乱(比如断电):手动编辑 `.cursor/tasks/_meta.yaml`
  把 `active_task: "<id>"` 改为 `active_task: null`,同时把对应
  任务的 `status` 改回 `todo` 或 `done`。这是"修复模式"的手动干预,
  平常不需要

### 5.6 agent 不遵守 rule

rule 是软约束,**Cursor 的模型不一定遵守 alwaysApply**(这是 Cursor
的已知限制,不是你 rule 写的问题)。

对付办法:

- **关键纪律用 hook 硬化**:能用 hook 阻断的别用 rule 劝说
- **内容要具体、可观察**:写"不要改验证脚本"比"要谨慎"有效
- **重要规则放前几条**:文件开头的规则 agent 更容易看到
- **报告违规时贴 rule 原文**:让 agent 知道违反了什么

### 5.7 成本比预期高

检查清单:

- `/plan` 和 `/breakdown` 是不是用了 Opus 且每次都重新做?
  → 尽量一次到位,改 plan 直接改文件,不要反复重跑 `/plan`
- `/implement` 是不是用了 Claude 系列?
  → 切到 Composer 2
- 长会话没有 compact?
  → Cursor 满了会自动 compact,但你也可以主动 `/summarize`(Cursor 内置)
- 任务粒度是不是太大?
  → 拆小。单任务超过 4 小时工作量,上下文积累就会失控

---

## 6. 极简速查表

```
/breakdown             设计 → 任务草稿       (Opus/Sonnet)
/breakdown-confirm     固化任务图            (任意)
/start-task <id>       启动一个任务          (Sonnet)
/implement             执行实现              (Composer 2)
/verify                跑验证脚本            (任意)
/code-review           综合代码评审(可选)    (Sonnet, != implement 模型)
/review                任务完成度审查        (Sonnet, != implement 模型)
/complete-task         完成并状态流转        (任意)
/pause-task            暂停当前任务
/abandon-task          放弃当前任务          (要填原因)
/sync-tasks            设计变更后同步        (Opus/Sonnet)
/checkpoint            卡住时的反思
```

```bash
# 常用手动命令

# 看整体进度
cat .cursor/tasks/INDEX.md

# 看当前任务
yq '.active_task' .cursor/tasks/_meta.yaml
cat .cursor/plans/current.md

# 看 agent 最近改了什么
tail -30 .cursor/edit.log

# 清理熔断计数(一般不需要,计数会自动管)
rm -f .cursor/.shell-fail-count

# 手动清除验证标记(强制重新验证)
rm -f .cursor/.last-verify-ok

# 手动跑 verify
bash scripts/harness/verify-py.sh
bash scripts/harness/scope-check.sh
```
