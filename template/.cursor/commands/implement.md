# /implement

在 plan 约束下执行实现阶段。

## 使用前提

- 已有活动任务(_meta.yaml 的 active_task 非空)
- 已有 plan 文件(.cursor/plans/current.md 存在)
- **切到实现模型(通常 Composer 2 或等价便宜模型)。** 此阶段
  token 消耗大,但每一步决策空间有限,便宜模型足够。

## 步骤

1. **确认 plan 已加载。** hook 会自动注入 plan 到上下文。确认
   你能看到 plan 里的 Scope、Invariants、方法三节。如果看不到,
   告诉用户并停下。

2. **按 plan 的"方法"小节顺序执行。** 每完成一步:
   - 简短汇报这一步做了什么(1-2 句)
   - 如果有疑问或发现 plan 有偏差,停下来汇报,不要擅自偏离
   
3. **纪律(在整个实现过程中持续成立):**
   
   - **只动 Scope 里的文件。** 如果发现必须动 Scope 外的文件,停下。
     汇报:"需要动 <file>,原因 <...>。请更新 plan 的 Scope 并确认,
     或提供另一种不动它的方案。"
   - **保持 Invariants 成立。** 每实现一个较大的步骤,脑内 check
     一下 invariants 是否被破坏。
   - **连续两次同一错误就停。** 不要尝试第三次。切到 /checkpoint
     或汇报。
   - **不要"顺手优化"路径上的代码。** 哪怕看着很糟。
   - **不要修改测试文件让测试通过**(除非用户明确要求调整测试 semantic)。

4. **实现完成后,运行验证。** 根据改动的文件类型,运行对应的
   verify 脚本:
   - 改了 Python 代码:`bash scripts/harness/verify-py.sh`
   - 改了嵌入式 C 代码:`bash scripts/harness/verify-embedded.sh`
   - 改了多个栈:都跑
   
   然后必跑:`bash scripts/harness/scope-check.sh`

5. **如果验证失败,按错误类型处理:**
   - **类型错误/lint 错误:** 直接修,通常是表面问题
   - **测试失败:** 仔细读失败信息。不是"改测试直到通过",是
     调查为什么失败。可能是:
     - 实现有 bug(修实现)
     - 测试期望有 bug(和用户确认后再修测试)
     - plan 有偏差(切到 /checkpoint)
   - **scope 违规:** 必然是你改了不该改的文件。撤回那些改动,
     或请求更新 plan 的 Scope。

6. **验证通过后,报告完成:**
   
   > 实现完成,验证通过。
   > - 改了文件:<list from git status>
   > - 关键决策:<list>
   > - 用户应特别留意:<anything notable>
   > 
   > 脚本输出尾部:
   > <paste last 10-20 lines of verify output>
   > 
   > 请审阅 diff。无误后运行 /review 做最后审查,或直接 /complete-task。

7. **不要自动进入 /review 或 /complete-task。** 让用户决定下一步。

## 应对长任务

如果任务比较大,中途要切会话或下班:

1. 把当前进度写到 plan 文件的末尾(追加一个"进度"小节)
2. 保留 Scope 外未完成的改动(用 git stash 或 WIP commit)
3. 下次会话开始时,hook 会自动注入 plan 和任务,你接着做就行

## 应对 plan 过时

如果实现到一半发现 plan 本身有问题(比如某个方法步骤根本不可行):

1. **停下来。** 不要"凭直觉修正方向"。
2. 向用户汇报:"Plan 的第 N 步发现问题:<问题>。建议:<建议方案>。"
3. 用户决定是改 plan 继续,还是切到 /checkpoint 深入讨论。

**不要擅自偏离 plan。** plan 是 harness 的控制面,偏离它等于
绕过控制。
