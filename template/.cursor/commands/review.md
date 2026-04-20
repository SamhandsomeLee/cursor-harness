# /review

在 /complete-task 之前做最后的独立审查。委派给 verifier subagent,
它有独立上下文、只读权限、可配不同模型。

## 使用前提

- 验证脚本已通过(.cursor/.last-verify-ok 存在)
- 当前还有活动任务(active_task 非空)

## 步骤

1. **确认前提。** 读 _meta.yaml 和 .last-verify-ok 的状态。
   如果没通过 verify 就 review,告诉用户先 /verify。

2. **委派给 verifier subagent。** 具体调用方式:
   - 在 Cursor 中调用 `verifier` subagent(`.cursor/agents/verifier.md`)
   - 给它的输入:当前任务 ID、plan 文件路径
   - verifier 会独立读任务文件、plan、git diff,做独立判断
   
   如果你的 Cursor 版本不支持 subagent 自动委派,可以手动切到
   较强的模型(Claude Sonnet 或 Opus,且不是 /implement 用的同一个
   模型),然后粘贴 verifier.md 的内容作为 prompt。

3. **等 verifier 产出审查报告。** 报告格式见 verifier.md。

4. **解读结果:**
   - **ship**: 可以放心 /complete-task
   - **需先修复这些问题**: 按问题列表处理,修完再 /verify 再 /review
   - **方法可能有偏差**: 回到 /checkpoint 或重新评估 plan

5. **不要自己回应 verifier 的报告。** verifier 是独立的观察者,
   让用户看到它的原始输出,由用户决定如何回应。

## 为什么 review 必须独立

回到 harness 的控制论原则:**关键回路必须有独立观测器**。/implement
期间的模型(通常 Composer 2)有动机让自己"看起来完成了"——它已经
为这个任务投入了很多 token,倾向于相信自己做对了。这是共模误差。

独立 verifier(不同模型、不同上下文、只读权限)没有这个 bias,
能发现:
- plan 里声明但代码里没实现的功能
- 看起来 pass 了但没覆盖关键路径的测试
- 被修改了但不在 Scope 里的文件
- 违反了声明的 Invariants 的实现方式

## 如果 Cursor 的 subagent 机制不完善

实际实践中,Cursor 的 subagent 自动委派可能还不够稳定。fallback
方案:

1. 打开一个新的 Cursor chat(新窗口或新标签)
2. 切到 Claude Sonnet
3. 粘贴:
   ```
   你现在扮演 verifier 角色。请读取以下文件并按 .cursor/agents/verifier.md
   的指示工作:
   - 当前任务: .cursor/tasks/<milestone>/<file>
   - Plan: .cursor/plans/current.md
   - 改动: git diff
   
   你只读,不要修改任何文件。
   ```
4. 把它的输出返回原 chat,作为 review 结果

这是绕开 Cursor subagent 不稳定性的手动方案,牺牲自动化,保留
"独立观测"的控制论价值。
