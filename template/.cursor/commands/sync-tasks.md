# /sync-tasks

当 docs/design.md 改动后,重新同步任务图。

## 使用前提

**切到强推理模型(Claude Opus 或 Sonnet)。** 分析设计变更的影响
是一次关键决策,不省钱。

## 步骤

1. **哈希对比:**
   - 读 _meta.yaml 的 design_doc_hash
   - 计算当前 docs/design.md 的 sha256
   - 一致 → 输出 "无需同步",退出

2. **获取设计文档 diff:**
   尝试用 git 对比:
   ```bash
   # 找到上次任务图同步时的 design.md 版本
   last_synced_commit=$(git log --all --oneline -- docs/design.md | 
       # 根据 _meta.yaml 的 last_synced 时间筛选
       ...)
   git diff $last_synced_commit -- docs/design.md
   ```
   
   如果 git 历史不可用(比如 design.md 没提交过),告诉用户:
   
   > 无法从 git 历史获取上次同步时的 design.md 版本。
   > 请手动告诉我主要改了什么(章节、要点),或先 commit 当前版本
   > 并在下次修改前运行一次 /sync-tasks 建立基线。

3. **分析 diff 的影响。** 对每一处改动,判断它可能影响哪些任务:
   
   - 改动涉及某个章节 → 查 _meta.yaml 里所有 design_refs 指向该
     章节的任务
   - 新增内容 → 判断是否需要新任务
   - 删除内容 → 判断原对应任务是否要 abandon
   - 修改内容 → 判断对应任务的定义或完成标准是否需要更新
   
4. **产出同步提案。** 写入 `.cursor/tasks/SYNC-DRAFT.md`,格式:

```markdown
# 任务图同步提案

生成时间: <ISO timestamp>
旧 hash: <old 16 chars>
新 hash: <new 16 chars>
影响任务数: <N>

## 审阅指引

1. 通读所有提议的变更
2. 不同意的地方直接在文件里修改(删除或改动)
3. 完成后运行 /sync-confirm 应用

---

## 任务定义变更

### 任务 012 — <title>

**变更原因:** design.md §3.4 "缓存策略" 从 "LRU" 改为 "ARC"

**提议变更:**
- 任务定义:从 "实现 LRU 缓存" 改为 "实现 ARC 缓存"
- 完成标准:新增 "ARC 命中率测试"
- est_hours: 2 → 3

**影响:**
- Scope 基本不变
- 依赖关系不变

### 任务 014 — <title>

...

## 新任务建议

### 任务 048 (新)

**来源:** design.md §5.2 新增的"审计日志"章节

**建议定义:**
- title: "审计日志写入模块"
- depends_on: ["004"]
- est_hours: 3
- 放入 milestone-2-api 或新建 milestone-audit

## 建议 abandon 的任务

### 任务 023 — <title>

**原因:** design.md §4.1 的对应功能被整个移除

## 不确定的地方(需要用户拍板)

- design.md §6.3 的改动是否影响任务 031?不明确
- 新增的 "...." 是否作为独立任务还是并入 017?
```

5. **不要自动应用。** 提示用户:

> 同步提案已生成:.cursor/tasks/SYNC-DRAFT.md
> 请审阅,修改后运行 /sync-confirm 应用。
>
> 如果你想取消同步(继续用旧任务图),删除 SYNC-DRAFT.md 即可。

## 纪律

- **Sync 是高风险操作**。它可能连带修改很多文件。所以同 breakdown
  一样,必须走"提案→确认"两步流程,绝不自动应用。
- **优先保留原任务,不要轻易建议 abandon**。只有设计里某个功能被
  完全删除,才建议 abandon。功能被改动,应该是任务定义变更。
- **新任务要放进合理 milestone**。不要为一个新任务随便造一个新
  milestone;优先归入现有 milestone。

## 后续命令(由本包提供,需要单独实现)

- `/sync-confirm`:应用 SYNC-DRAFT.md 中的所有变更,更新任务文件、
  INDEX.md、_meta.yaml,并更新 design_doc_hash

*注:/sync-confirm 的完整流程与 /breakdown-confirm 类似,
本 harness 初始版本建议使用手动实现(用户自行基于提案编辑文件)。
未来可扩展为独立命令。*
