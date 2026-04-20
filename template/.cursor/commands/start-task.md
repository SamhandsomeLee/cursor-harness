# /start-task <id>

启动一个待办任务,做依赖检查和漂移检查,展开详细 plan。

## 参数

- `<id>`: 要启动的任务 ID(例如 `003`)。必须存在于 _meta.yaml。

## 前置检查(按顺序)

### 检查 1: 活动任务唯一性(硬阻断)

读 `.cursor/tasks/_meta.yaml` 的 `active_task` 字段。如果非空:

**硬阻止,不允许继续。** 输出:

> 当前还有进行中的任务 <active_id>。
> 同一时间只应有一个活动任务。
> 请先运行 /complete-task 完成它,或 /pause-task 暂停,然后再启动新任务。

### 检查 2: 任务存在性

读 _meta.yaml,查找指定 id。如果不存在:

> 任务 <id> 在任务图中不存在。
> 运行 cat .cursor/tasks/INDEX.md 查看可用任务。

### 检查 3: 任务状态

检查任务当前 status:

- `todo`: OK,继续
- `in-progress`: 不应发生(第 1 步会拦住),但防御性检查一下
- `done`: 报错 "任务 <id> 已完成,不可重新启动。若要重做,先
  /abandon-task,然后编辑任务文件将 status 改为 todo,再 /start-task。"
- `abandoned`: 报错 "任务 <id> 已被 abandon。若要恢复,手动编辑
  任务文件和 _meta.yaml 将 status 改为 todo,再 /start-task。"
- `blocked`: 报错并显示 blocker。

### 检查 4: 依赖软检查

读 depends_on 列表。对每个依赖任务,查 status:

- **全部 done** → 静默通过,继续。
- **有未完成的**(status 不是 done) → 输出警告:

> ⚠️  任务 <id> 依赖以下未完成任务:
> - <dep_id_1> (<dep_status_1>): <dep_title_1>
> - <dep_id_2> (<dep_status_2>): <dep_title_2>
>
> 启动此任务可能会陷入 blocker,或实现基于未验证的假设。
>
> 仍要启动请回复 "confirm start"。
> 取消请回复 "cancel"。

**等用户显式回复后才继续。** 不要默认推进。

### 检查 5: 设计文档漂移检查

计算 `docs/design.md` 的 sha256 哈希,与 _meta.yaml 里的
`design_doc_hash` 比较:

- **一致** → 静默通过。
- **不一致** → 输出警告:

> ⚠️  docs/design.md 自上次任务图同步后被修改过。
> 当前哈希: <current_hash_16_chars>
> 记录哈希: <recorded_hash_16_chars>
>
> 可能任务图已过时。选择:
> - "sync": 暂停启动,运行 /sync-tasks 更新任务图
> - "continue": 继续启动(如果你知道变动不影响此任务)
> - "cancel": 取消

**等用户显式回复后才继续。**

## Plan 展开阶段

所有检查通过后:

1. **读任务文件的完整内容。** 重点关注:
   - 任务定义
   - 明确不做
   - 完成标准
   - 关联的设计约束

2. **读设计文档中引用的章节。** design_refs 字段给出的锚点,打开
   docs/design.md 找到对应内容,通读。

3. **调研代码库。** 对任务相关的现有代码做快速扫描——哪些文件
   可能会改、哪些模式应当遵循、哪些依赖已经存在。不要过度调研
   (不是做整个项目的 code review),只看即将动手的那一块。

4. **生成详细 plan。** 写入 `.cursor/plans/task-<id>-v1.md`,结构:

```markdown
# Plan — 任务 <id>: <title>

**任务文件**: `.cursor/tasks/<file>`
**创建时间**: <ISO timestamp>
**预估工时**: <est_hours> 小时

## 目标

<从任务定义浓缩的一句话,说清楚这次改动会让什么变得不一样>

## 非目标

<从"明确不做"直接复制>

## Scope(可修改的文件)

- path/to/file1.ext
- path/to/file2.ext

<这是 scope-check.sh 的唯一真相来源。写得准。
如果实现过程中发现需要动这里没列的文件,停下来汇报,不要"就这一次"。>

## Invariants

<本次改动后必须仍然成立的系统性质>
- <invariant 1>
- <invariant 2>

## 方法

<编号列表,每一步小到可以独立验证。具体到函数名、文件位置>
1. 在 `path/to/file.ext` 新增函数 `functionName(...)`,签名为 ...
2. 修改 `path/to/other.ext` 里的 `existingFunction`,增加 ...
3. 在 `tests/...` 添加测试 ...

## 风险

<可能出错的地方 + 你会怎么查>
- <risk 1>: <mitigation>
- <risk 2>: <mitigation>

## 验证

<从任务文件的完成标准转成具体脚本命令>
- 跑 `bash scripts/harness/verify-<stack>.sh`
- 跑 `bash scripts/harness/scope-check.sh`
- 人工检查: <如果有>
```

5. **更新软链:**
   `ln -sf task-<id>-v1.md .cursor/plans/current.md`
   (如果系统不支持软链,就复制:`cp`)

6. **更新任务状态:**
   - 任务文件 frontmatter:`status: "in-progress"`,`started: "<ISO>"`
   - _meta.yaml:`active_task: "<id>"`,对应任务的 status 和 started
   - INDEX.md:
     - 对应任务行标记从 `[ ]` 改为 `[~]`
     - "当前焦点"块更新为当前任务
     - "进度概览"的进行中 +1、待做 -1

7. **汇报:**
   > 任务 <id> 已启动。
   > Plan 已生成:`.cursor/plans/current.md`
   > 请审阅 plan,特别是 Scope 和 Invariants 两节。
   > 确认无误后,切到实现模型(通常 Composer 2),运行 /implement。
   > 如果需要改 plan,直接编辑 .cursor/plans/current.md,不必重启任务。

8. **停下来。** 不要自动进入 /implement。用户需要审阅 plan。

## 纪律

- **每一次 warning 都必须等用户显式回复**。不要用"我假设用户会
  同意"这样的推断。harness 的价值一部分就来自这些 explicit 确认点。
- **Plan 里的 Scope 必须从任务文件和调研推导**。不要偷懒写"所有
  相关文件"这种空话。
- **Plan 不是任务文件的翻版**。任务文件讲"做什么",plan 讲"具体
  怎么做"——文件名、函数名、步骤顺序。
