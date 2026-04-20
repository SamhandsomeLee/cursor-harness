# /breakdown-confirm

用户审阅 DRAFT.md 后,固化为真实任务文件。

## 前置检查

1. 确认 `.cursor/tasks/DRAFT.md` 存在。否则报错退出:
   "未找到 DRAFT.md。请先运行 /breakdown 生成草稿。"

2. 确认 `.cursor/tasks/INDEX.md` 不存在或是空的。如果已存在且
   有内容,报错:
   "INDEX.md 已存在且非空。如果你要重建任务图,先归档旧的:
    mv .cursor/tasks/INDEX.md .cursor/tasks/archive/INDEX-<date>.md
    mv .cursor/tasks/_meta.yaml .cursor/tasks/archive/_meta-<date>.yaml
    然后再运行本命令。"

## 步骤

1. **解析 DRAFT.md。** 读取所有 milestone 和任务定义。检查:
   - 每个任务都有 id、title、est_hours、depends_on
   - id 唯一
   - depends_on 里引用的 id 都存在
   - 没有循环依赖
   
   任一失败 → 报错并指出具体问题,不要继续。

2. **创建 milestone 目录。** 对每个 milestone:
   `.cursor/tasks/milestone-<n>-<slug>/`
   
   slug 从 milestone 名称生成(kebab-case,去掉特殊字符)。

3. **创建任务文件。** 对每个任务,在对应 milestone 目录下创建:
   `<id>-<slug>.md`
   
   文件内容按"任务文件模板"填充(见下)。

4. **生成 INDEX.md。** 按"INDEX.md 模板"生成(见下)。

5. **生成 _meta.yaml。** 按"_meta.yaml 模板"生成(见下)。

6. **计算并保存 design doc hash。**
   `sha256sum docs/design.md | cut -d' ' -f1` 写入 _meta.yaml 的
   design_doc_hash 字段。

7. **归档 DRAFT.md。**
   `mv .cursor/tasks/DRAFT.md .cursor/tasks/archive/DRAFT-<ISO-date>.md`

8. 汇报:
   "任务图已固化。
    - 任务总数: N
    - Milestone 数: M
    - 文件位置: .cursor/tasks/
    下一步: 打开 INDEX.md 看整体,运行 /start-task <id> 启动第一个任务。"

## 任务文件模板

```markdown
---
id: "<id>"
title: "<title>"
status: "todo"
milestone: "<milestone-slug>"
depends_on: <list from draft>
blocks: <list of task ids that depend on this>
est_hours: <number>
design_refs:
  - "<design_ref from draft>"
created: "<ISO timestamp>"
started: null
completed: null
---

# 任务 <id> — <title>

## 来源

<design_ref 指向的章节的简短说明,从设计文档里提取>

## 任务定义

<从设计文档和 draft 的 rationale 中综合,2-4 句话说清>

## 明确不做

<从设计文档和 draft 推断的范围边界,列出本任务不处理的事>
- <item 1>
- <item 2>

## 完成标准

<从 draft 的 completion_criteria 转成 checklist>
- [ ] <criterion 1>
- [ ] <criterion 2>

## 关联的设计约束

<从设计文档中与本任务相关的约束摘录>
- <constraint 1>
- <constraint 2>

## 执行提示

*由 /start-task 时填充。*
```

## INDEX.md 模板

```markdown
# 项目任务图

> 源设计文档: [docs/design.md](../../docs/design.md)  
> 最后同步: <ISO timestamp>  
> 活动任务: **无** (运行 /start-task <id> 启动)

## 进度概览

- 总任务: <N>
- 已完成: 0
- 进行中: 0
- 阻塞: 0
- 待做: <N>

## 当前焦点

**无活动任务。** 准备好后运行 /start-task <id>。

---

## Milestone 1 — <name>

- [ ] 001 — <title>
- [ ] 002 — <title> `depends: 001`
- [ ] 003 — <title> `depends: 002`

## Milestone 2 — <name>

- [ ] 004 — <title> `depends: 003`
...

---

## 未列入任务图的 backlog

<从 DRAFT.md 的"未列入任务图"小节复制过来>
```

## _meta.yaml 模板

```yaml
schema_version: 1
last_synced: "<ISO timestamp>"
design_doc_hash: "<sha256>"
active_task: null

tasks:
  - id: "001"
    title: "<title>"
    status: "todo"
    milestone: "milestone-1-<slug>"
    file: "milestone-1-<slug>/001-<slug>.md"
    depends_on: []
    blocks: ["002"]
    est_hours: 2
    started: null
    completed: null

  - id: "002"
    title: "<title>"
    status: "todo"
    milestone: "milestone-1-<slug>"
    file: "milestone-1-<slug>/002-<slug>.md"
    depends_on: ["001"]
    blocks: ["003"]
    est_hours: 1
    started: null
    completed: null

# ... (更多任务)
```

## 纪律

- **不要擅自修改 draft 里的任务定义**。如果你觉得 draft 有问题,
  在第 1 步解析失败时报告给用户,让用户改 DRAFT.md 再重试。不要
  "悄悄修正"。
- **blocks 字段要从 depends_on 反向推导**。任务 A 的 blocks 列表
  是"所有在 depends_on 里列了 A 的任务"。
- **一旦文件生成就不要再动**。这个命令是一次性的物化,后续修改
  任务通过编辑任务文件或 /sync-tasks。
