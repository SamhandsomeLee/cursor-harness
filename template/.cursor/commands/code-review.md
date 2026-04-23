# /code-review

对当前的代码改动做一次**综合代码评审**。委派给 `reviewer` subagent,
它有独立上下文、只读权限、可配不同模型。

**这不是任务完成门禁。** 任务完成门禁是 `/review`(调用 verifier)。
`/code-review` 是**可随时触发**的工程质量反馈通道,评审的是"代码本身
写得怎么样",而不是"任务按 plan 做完了吗"。两者互补,不互相替代。

## 什么时候用

- 写完一段阶段性代码(不一定是任务完成节点),想听听独立意见
- `/implement` 过程中,某个模块成型后,想在继续之前先评审
- 提交 PR 或交付之前的终检
- 接手别人的改动,想快速看出潜在问题

## 使用前提

- 当前工作区有未提交改动(`git diff HEAD` 非空)**或**用户显式指定
  了 commit range / 文件列表
- 不要求 verify 已通过(和 `/review` 不同,`/code-review` 不依赖验证
  状态)

## 步骤

1. **确认评审范围。** 按下列优先级:
   - 用户在调用时显式指定:
     - commit range,如 `/code-review HEAD~3..HEAD`
     - 文件列表,如 `/code-review src/auth.py src/session.py`
     - 分支,如 `/code-review origin/main..HEAD`
   - 未指定时:默认范围为 `git diff HEAD`(包含 staged + unstaged)
   
   把范围原样告诉 reviewer,不做"帮用户选"的猜测。

2. **收集上下文信号。** reviewer 需要知道:
   - 评审范围(上一步)
   - 当前是否有活动任务(读 `_meta.yaml` 的 `active_task`);如果有,
     把任务 ID 和 plan 路径一并告诉 reviewer,它可以参考但**不必**
     用 plan 做符合性检查
   - 项目风格约定(让 reviewer 知道去读 `harness.yaml`、`.cursor/rules/`、
     已有代码的风格)

3. **委派给 reviewer subagent。** 
   - 在 Cursor 中调用 `reviewer` subagent(`.cursor/agents/reviewer.md`)
   - 给它的输入:评审范围、当前任务(若有)、plan 路径(若有)
   - reviewer 会独立读 diff 与上下文,按"代码质量 / 风险与健壮性 /
     设计与演化"三维产出分级报告
   
   如果你的 Cursor 版本不支持 subagent 自动委派,手动切到与 `/implement`
   **不同**的较强模型(Claude Sonnet 或 Opus),粘贴 `reviewer.md` 的
   内容作为 prompt,并附上上一步收集的范围与上下文。

4. **等 reviewer 产出报告。** 报告格式见 `reviewer.md`。

5. **不要代替 reviewer 回应,也不要帮它辩护或反驳。** reviewer 是独立
   观察者,它的报告直接呈给用户。主 agent 的任务是**把报告原样转达**,
   然后等用户决定:
   - 逐条决定接受 / 拒绝 / 推迟
   - 如果要改,按常规流程改(注意不要越出当前 plan 的 Scope;如果
     reviewer 的建议跨越了 Scope,需要先更新 plan 或用 `/checkpoint`)

## 解读结果

reviewer 的结论会落在三档之一:

- **可合并**:无严重问题。用户自行决定是否接受中等/轻微建议。
- **建议修复后合并**:有"严重"级问题。**这不强制阻塞**(和 `/review`
  的 ship/not-ship 不同),但用户通常应当处理后再 `/complete-task`。
- **设计需重议**:发现的是设计层问题。建议 `/checkpoint` 或回到
  plan 重新评估,不要硬着头皮继续。

## 为什么 reviewer 必须独立且用不同模型

和 verifier 同理:`/implement` 期间的模型已为这批代码投入大量 token,
倾向于认为"它做得不错"——这是共模误差。独立 reviewer(不同模型、
不同上下文、只读权限)没有这个 bias,能发现:

- 仅凭"看起来合理"通过但实际有隐患的代码
- 违反项目既有风格/约定但作者未察觉的写法
- 过度抽象或过度具体化,方向上有偏差的设计
- commented-out 代码、debug 残留、秘密泄漏到日志等低级但致命的疏漏

**关键:用和 `/implement` 相同的模型跑 reviewer,等于没跑 reviewer。**

## 与 /review 的关系

| 问题 | 命令 | subagent |
|---|---|---|
| 按 plan 做完了吗? | `/review` | verifier |
| 代码本身写得怎么样? | `/code-review` | reviewer |

典型序列(非强制):

```
/implement
    ↓
/verify          (verify 脚本通过)
    ↓
/code-review     (可选;想要工程质量反馈时跑)
    ↓
(按 reviewer 意见修复 → /verify → 再次 /code-review)
    ↓
/review          (verifier 做完成度守门)
    ↓
/complete-task
```

你可以跳过 `/code-review`(它不是门禁),也可以反复跑(每次改动后再听
一轮意见)。

## 如果 Cursor 的 subagent 机制不完善

fallback 方案(与 `/review` 一致):

1. 打开一个新的 Cursor chat(新窗口或新标签)
2. 切到 Claude Sonnet 或 Opus(与 `/implement` 用的模型不同)
3. 粘贴:
   ```
   你现在扮演 reviewer 角色。请读取 .cursor/agents/reviewer.md 的
   完整指示,按其要求工作。
   
   评审范围: <这里写 commit range 或 "当前工作区 git diff HEAD">
   当前活动任务(仅作上下文,不用做 plan 符合性检查):
     任务: <id>(或 "无")
     Plan: .cursor/plans/current.md (若有)
   
   你只读,不要修改任何文件。按 reviewer.md 规定的格式输出报告。
   ```
4. 把它的输出返回原 chat,作为评审结果
