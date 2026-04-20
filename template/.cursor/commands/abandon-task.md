# /abandon-task

废弃当前任务,移到 archive,并记录放弃原因。

用于"这个任务不该做了"——比如设计方向变了、需求被取消、或者发现
原方案根本走不通需要完全重新规划。

## 前置检查

读 _meta.yaml 的 active_task。如果为空,询问用户:

> 当前没有活动任务。你是想 abandon 一个非活动的 todo 任务吗?
> 如果是,请告诉我任务 ID。

如果用户指定了非活动任务的 ID,也按以下流程处理该任务。

## 要求放弃原因

**不接受空原因。** 询问用户:

> 为什么放弃任务 <id>?请简述(1-3 句话)。这会被记录在 archive,
> 未来 review 时会用到。

等用户输入。如果用户拒绝或给敷衍的答复(比如 "不做了"),再问一次:

> 请具体一点。"不做了"不够。是因为:
> - 设计方向变了?
> - 发现不可行?
> - 和其他任务合并?
> - 优先级下降,挪到 backlog?
> - 其他?

## 步骤

1. **任务文件:**
   - frontmatter: `status: "abandoned"`,`abandoned: "<ISO>"`,
     `abandon_reason: "<用户提供的原因>"`
   - 末尾追加"放弃记录"小节,包含原因和时间

2. **_meta.yaml:**
   - 对应任务 status 改为 "abandoned"
   - active_task 设为 null(如果是活动任务)

3. **INDEX.md:**
   - 对应任务行标记从 `[ ]` 或 `[~]` 改为 `[!]`(使用 blocked 图标
     表示 abandoned,或添加后缀 `(abandoned)`)
   - 一些团队喜欢把 abandoned 的任务从 INDEX.md 中移除;本 harness
     默认保留但标注,保持考古价值
   - 更新进度概览

4. **处理下游依赖:**
   
   扫描 blocks 列表。对每个下游任务,在其任务文件的"关联的设计约束"
   小节末尾追加:
   
   > **⚠️ 依赖 <abandoned_id> 已被放弃**(<ISO>): <原因>。
   > 这可能影响本任务的前提条件,开始前请重新评估。

5. **归档任务文件:**
   `mv .cursor/tasks/<milestone>/<file>
    .cursor/tasks/archive/<milestone>/<file>`
   
   目录不存在则创建。

6. **归档 plan(如果有):**
   `mv .cursor/plans/task-<id>-v1.md .cursor/plans/archive/`

7. **清除软链:**
   如果当前 current.md 指向此任务的 plan,删除它。

8. **汇报:**

> 任务 <id> 已放弃,已归档到 .cursor/tasks/archive/。
>
> 放弃原因:<原因>
>
> 受影响的下游任务(已标注):
> - <blocked_id_1>
> - <blocked_id_2>
>
> 建议:
> - 运行 /sync-tasks 让 harness 提示是否需要重新规划
> - 或手动 review 受影响的任务,决定是否也要 abandon 或调整

## 纪律

- **不许 abandon 后什么都不说**。abandon 是一个有历史意义的决定,
  要留痕。
- **下游任务必须被标注**。否则下次有人来做 <blocked_id_1>,不会
  知道它的前提已经变了。
- **不要悄悄删除任务文件**。archive 保留,永远不删。
