# /complete-task

当前任务完成后调用,做状态流转和收尾。

## 前置检查

### 检查 1: 存在活动任务

读 _meta.yaml 的 active_task。如果为空:

> 当前没有活动任务。没什么要完成的。

### 检查 2: 验证门禁

- 文件 `.cursor/.last-verify-ok` 存在?
- 该文件的修改时间晚于最近的代码改动?

任一失败 → 不允许完成:

> ❌ 验证未通过,不允许完成任务。
> 请先运行对应的 verify 脚本:
>   - Python 代码: bash scripts/harness/verify-py.sh
>   - 嵌入式代码: bash scripts/harness/verify-embedded.sh
>   - (或 harness.yaml 里声明的其他脚本)
> 验证通过后再运行 /complete-task。

### 检查 3: Scope 校验

运行 `bash scripts/harness/scope-check.sh`。

失败 → 不允许完成,输出脚本返回的具体违规文件列表:

> ❌ Scope 违规:以下文件被修改但不在 plan 的 Scope 中:
> - <file 1>
> - <file 2>
>
> 处理方式:
> - 撤回: git checkout -- <file>
> - 或更新 plan 的 Scope 小节(要说明为什么要动)

## 完成标准逐条核对

读任务文件的"完成标准"小节。对每一条:

- **可机械验证的**(测试、类型检查、lint 等):检查对应的 verify
  输出里是否覆盖了这一条。
- **主观的/人工的**:输出该条,要求用户确认或提供证据。

如有任一项无法确认:

> ⚠️  以下完成标准无法自动确认:
> - [ ] <criterion 1>
> - [ ] <criterion 2>
>
> 选择:
> - "confirm": 你确认这些标准已达成,强制完成
> - "cancel": 先补齐这些再回来

等用户回复。

## 状态流转

所有检查通过后:

1. **任务文件:**
   - frontmatter: `status: "done"`,`completed: "<ISO>"`
   - 把"完成标准" checklist 全部打钩
   - 末尾追加一个"完成记录"小节,简述本次实现(可以由 agent 自动
     生成 2-3 句话)

2. **_meta.yaml:**
   - 对应任务 status 改为 "done",completed 时间填上
   - active_task 设为 null

3. **INDEX.md:**
   - 对应任务行标记从 `[~]` 改为 `[x]`
   - "当前焦点"改回 "**无活动任务。**"
   - "进度概览"的已完成 +1,进行中 -1

4. **归档:**
   - Plan 文件:`mv .cursor/plans/current.md.target
     .cursor/plans/archive/task-<id>-v1.md`
   - 任务文件保留在原位(方便后续查阅)。有些团队喜欢移到
     archive/,本 harness 默认保留。

5. **清除验证标记:**
   `rm -f .cursor/.last-verify-ok`
   
   (确保下个任务的验证从头来。)

## 下游解锁汇报

扫描 _meta.yaml,找出所有"因为本任务完成而解锁的"任务:
- 它们的 depends_on 包含当前完成的任务
- 它们的 depends_on 中所有任务现在都是 done

输出:

> ✅ 任务 <id> 已完成。
>
> 因此解锁的下游任务(depends 已全部满足):
> - <task_id_1>: <title_1>
> - <task_id_2>: <title_2>
>
> 仍未解锁的下游任务(还有其他依赖):
> - <task_id_3>: <title_3> (还依赖: <list>)
>
> 下一步:/start-task <id> 启动下一个任务,或 cat .cursor/tasks/INDEX.md
> 看整体进度。

## 纪律

- **验证门禁不允许 bypass**。如果你觉得某个任务不需要跑 verify
  脚本(比如纯文档改动),应该在任务文件的完成标准里明确写
  "本任务无需运行 verify 脚本",然后手动 `touch .cursor/.last-verify-ok`
  绕过。这是一个 explicit 的动作,不是 agent 可以擅自决定的。
- **Scope 违规时不要建议"更新 scope 让它合法"**。违规可能意味着
  plan 本身需要修正,应该让用户判断。
- **完成记录要如实**。不要写"完美实现了所有需求"这种套话,要写
  具体做了什么、有哪些决策、有哪些用户应该注意的地方。
