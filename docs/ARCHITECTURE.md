# 架构与设计哲学

这份文档解释 harness **为什么长成现在这个样子**——每个组件对应的控制论
角色、为什么某些决策是被迫的、为什么某些地方看似冗余其实必要。

读者对象:想修改 harness、迁移到其他 IDE、或为它增加新能力的人。
**如果你只是使用者,读 `GUIDE.md` 就够了。**

---

## 1. 根本命题

一句话:

> **模型是不稳定的 plant(被控对象),不是 controller(控制器)。
> Harness 的职责是围绕"模型会错"这个事实设计。**

这条命题从 *Claude Code 设计指南* 直接继承,也是整个 harness 所有决
策的出发点。任何时候你觉得某个组件"看起来多此一举",回到这一条——
如果去掉它会把控制职责隐式地交回给模型,那它就不多余。

这条命题有一个立刻的推论:**不要把 harness 设计成"让模型更听话"的
prompt 工程**。Prompt 能影响模型,但影响力取决于模型的配合度。真
正的硬约束必须放在模型之外——hooks、独立脚本、文件系统边界、subagent
隔离。

---

## 2. 控制论映射

把 harness 放回控制系统框架里,每个组件对应一个明确角色:

| 组件 | 控制论角色 | 说明 |
|---|---|---|
| docs/design.md | 参考输入(高层) | 项目整体要达成的状态 |
| .cursor/tasks/ | 参考输入(中层) | 把高层参考分解成阶段性子目标 |
| .cursor/plans/current.md | 参考输入(低层) | 本轮具体要做的事 |
| harness.yaml | 被控对象参数 | 项目特有的 plant 描述 |
| Composer 2 / Claude(主 agent) | 被控对象 | 生成 tool_use,但结果不可信 |
| Rules | 软约束(prompt 层) | 让 plant 看见边界,但不强制 |
| Commands | 离散控制脉冲 | 用户触发,固定 prompt 模板 |
| Hooks | 真正的控制律 | 运行时硬约束,唯一可阻断的一层 |
| Verifier subagent | 独立观测器 | 破除共模误差 |
| scripts/harness/*.sh | 独立传感器 | 不靠 agent 自述,读 git/文件系统 |
| INDEX.md / _meta.yaml | 内部状态 | 系统对自己的认知 |
| .cursor/.last-verify-ok | 状态标记 | 防止"说完成没验证" |
| .cursor/scope-violations.log | 状态标记 | 记录越权事件,stop-gate 用 |
| .cursor/.shell-fail-count | 状态标记 | 防死循环 windup 保护 |

几个组件我要重点讲。

---

## 3. 为什么 hooks 是 harness 的脊梁

Cursor 的扩展点共五种:rules、commands、skills、subagents、hooks。**只
有 hooks 能真正阻断 agent 行为**,其他都是文本注入(rules/commands/
skills)或独立执行单元(subagents),它们可以建议、可以劝说、可以补充
信息,但都管不住一个不听话的模型。

**hooks 是唯一跑你的代码、能返回 allow/deny/ask 决策、能修改 agent
行为的机制。** 这决定了几件事:

**第一:所有"硬约束"必须进 hooks,不能只进 rules。** 比如"不许 force
push"——rules 里写了模型可能看,可能不看。但 `before-shell.sh` 里
拦的就是拦的,模型没得选。

**第二:hooks 的脚本要快、要健壮。** 每次 shell 执行、每次文件编辑、
每次用户提交 prompt 都会调。如果脚本慢,整个 Cursor 的交互会卡。
如果脚本崩溃,Cursor 可能直接放行(这是 fail-open 行为,见 Cursor
文档),反而比没 hook 更糟——你以为有保护其实没有。

**第三:hooks 之间不该互相依赖。** 每个 hook 读自己要读的文件、做自
己的判断、自己输出。不要一个 hook 写个共享状态让另一个 hook 读,
那样顺序依赖会变得脆弱。本 harness 里的几个文件标记
(`.last-verify-ok`、`.shell-fail-count`、`scope-violations.log`)是例外,
但它们都是**单向通信**:A 写,B 读,不互相读写。

---

## 4. 为什么 Rules 仍然有价值(即便弱)

既然 hooks 是硬约束,rules 是软的,那为什么还要写那么多 rules?

两个原因。

**第一:模型"看见"是"做对"的前提。** 即便 hooks 能阻断,模型如果不
知道"不该这么做",它仍然会尝试,触发 hook 阻断,然后陷入"重试→
阻断→重试"的循环。rules 让它提前知道边界,减少无用尝试,降低熔断
触发频率。

**第二:不是所有约束都能硬化。** "不要顺手优化代码"这种约束无法精
确阻断——你总不能阻止所有代码编辑吧。但写进 rules,大部分模型会遵
守大部分时候。**软约束在大数定律下有效,硬约束在尾部风险下有效,
两者互补。**

Rules 分层的设计(`00-core` 是 alwaysApply,其他按 glob 或任务类型
激活)对应控制论里的 **gain scheduling**——不同工况切不同控制律。但切
换逻辑必须是确定的(由文件路径决定),不能交给模型自己判断,否则
就是把控制职责让渡给 plant。

---

## 5. 任务图层:项目级的参考输入

书里讲的 harness 主要是单会话层——query loop、compact、recovery。
本 harness 在此基础上加了一层:**任务图层**(`.cursor/tasks/`)。

原因是:你描述的工作模式不是"一次给 agent 一个模糊需求",而是
"先有完整设计文档,慢慢拆进实现"。这需要跨会话的参考输入。

任务图层在控制论上对应 **层级控制**:

```
docs/design.md        (最高层:项目目标)
       ↓
.cursor/tasks/*.md    (中层:阶段性目标)
       ↓
.cursor/plans/*.md    (低层:本轮目标)
       ↓
  agent 执行
```

每一层的时间尺度和抽象度递减。它们**互为真相**,有一致性要求:

- plan 不能偏离其任务文件(由 hook 注入保证,由 scope-check 校验)
- 任务文件不能偏离 design.md(由 design_doc_hash 漂移检测保证)

**漂移检测是"软提醒"而非"硬同步"**——因为谁是真相需要人类判断。
设计文档改了,可能意味着:(a) 任务图过时要更新,(b) 这是试验性想
法还没定,(c) 设计只改了不影响当前任务的部分。这三种情况应对不
同,只有人能分辨。

---

## 6. 独立观测器:Verifier 和 scope-check

harness 里有两个独立观测器,对应控制论里"破除共模误差"的原则:

**scope-check.sh**:读 git 的地面真相,对照 plan 的 Scope 声明。它不
问 agent,不看日志,不信任何 agent 自述——只用 git status 和 plan
文件。这是最便宜、最有效的独立观测器之一。

**verifier subagent**:完成实现的模型和做 review 的模型应当不同。不
是因为某个模型更聪明,是因为**一个模型如果亲手做了一件事,它有动
机相信自己做对了**。换不同的模型做 review,能发现另一个模型背书
过的问题。

共模误差的提法并不神秘。它说的是:两个相关的测量如果来自同一原
因,它们的误差会一起偏。要破除就必须有独立来源。让同一个模型自
己审查自己的代码,就是典型的共模。

---

## 7. 为什么 plans 和 tasks 分两层

可能的简化:把任务直接展开为可执行步骤,省掉 plan 这层。**为什么
不这么做?**

因为任务文件是**跨会话稳定的**——它对应设计文档里一块内容,通常几
天到几周寿命。plan 是**单次会话的战术**——具体改哪个函数、调用顺序
什么、先测哪个。两者生命周期不同,职责不同。

合并会带来问题:

**问题 1**:任务文件会膨胀。每次 /start-task 时 agent 需要的是具体
作战计划,不是任务描述;如果两者合一,每次会重写任务文件,历史
丢失。

**问题 2**:中断恢复变难。agent 做任务做一半要换会话(或下班),plan
保留在 `.cursor/plans/` 里,任务定义不变。如果合一,就分不清"任
务本身"和"这次做的版本"。

**问题 3**:review 粒度不对。verifier 应该对照任务(你声称达成的目
标)看结果,不是对照 plan(你说你怎么做)。两者合一,verifier 没
法从独立视角看。

所以 plans 和 tasks 分两层,不是为了好看,是为了对应两种不同尺度
的参考输入。

---

## 8. 为什么 manifest(harness.yaml)要集中

本可以把每项配置分散:verify 命令写在 verify 脚本里,保护路径写在
hook 里,模型策略写在 command 里。**为什么都集中到一个 yaml?**

因为 manifest 是 harness 的**接口契约**。把项目特定的所有信息集中,
等于给 harness 一个"项目声明"的入口。这样做的好处:

**好处 1**:新项目接入只改一个文件。不需要改脚本代码。

**好处 2**:harness core 和项目完全解耦。你可以升级 harness(拉新
版本 core),你的 manifest 不动——只要 schema 兼容。

**好处 3**:review 方便。读 manifest 就能知道这个项目的约束全貌,
不用翻 hook 脚本。

这对应软件工程里的 **依赖倒置**:core 定义抽象接口,项目满足接口,
不是 core 适配具体项目。

---

## 9. 几个故意没做的事

有些东西看起来该有但本 harness 没做,是故意的:

**没做自动 compact**。Cursor 自己的压缩机制已经够用,我们不在 hook
里再搞一层。自动 compact 写错了代价很大,不值得。

**没做自动模型切换**。当前版本手动切,在 command 里提示用户。自动
切需要访问 Cursor 内部 API 或独立 Claude API Key,会把架构复杂度拉
到下一个台阶,收益对单人使用不明显。

**没做 token 预算熔断**。Cursor 没暴露 token 使用量给 hooks,强行在
shell 里算不准。等 Cursor 把 usage 放到 hook payload 里再做。

**没做 subagent 自动委派**。依赖 Cursor 对 subagent 的 description
匹配质量,目前不够稳。`/review` 命令里给了手动 fallback 方案(另
开一个 chat)。

这些都是"做了反而更糟"的事。未来 Cursor 能力提升时可以做,现在
不做。

---

## 10. 迁移到其他工具的提示

Claude Code、OpenCode 等工具有类似的扩展机制但接口不同:

| 机制 | Cursor | Claude Code |
|---|---|---|
| 规则 | `.cursor/rules/*.mdc` | `.claude/rules/*.md` |
| 命令 | `.cursor/commands/*.md` | `.claude/commands/*.md` |
| Skills | `.cursor/skills/*/SKILL.md` | `.claude/skills/*/SKILL.md` |
| Subagents | `.cursor/agents/*.md` | `.claude/agents/*.md` |
| Hooks | `.cursor/hooks.json` | `~/.claude/settings.json` 的 hooks 字段 |

迁移时核心判断:**每个扩展点的"是否能真正阻断"的语义是什么**。如
果目标工具的 hooks 也支持 allow/deny/ask,你的 hook 脚本逻辑几乎
不用改,只改 hook 注册方式。如果目标工具没有 hooks 概念(比如纯
vscode 插件环境),那你就必须接受"无法真阻断"的现实,把硬约束降
级为软约束。

参考 ECC 项目(`affaan-m/everything-claude-code`)的跨工具适配哲学:
它用 manifest + 安装器把通用部分拷到对应工具的对应位置。本 harness
的 `template/` 结构已经为这种迁移留了空间——未来可以加
`template.claude-code/` 等并行目录。

---

## 11. 怎么判断一次修改是好是坏

当你要给 harness 加新能力或改现有能力时,用这三个判据:

**判据 1:去掉它会让控制权回到谁手里?** 如果答案是"回到模型"或"隐
式地回到用户的自觉",这件事值得做。如果答案是"没区别",不值得
做。

**判据 2:它是硬约束、软约束,还是状态管理?** 硬约束必须进 hooks。
软约束进 rules。状态管理进文件标记。不要混——不要把硬约束写在 rule
里指望模型遵守,不要把软约束写在 hook 里硬阻断导致 false positive。

**判据 3:它会和哪些现有组件有交互?** 优先选择不引入新依赖的方案。
如果一个新 hook 需要读另一个 hook 写的文件,想清楚:A 在什么时候
写?B 能保证那时候文件已经存在吗?写失败怎么办?——hooks 之间的顺
序依赖是脆弱的最大来源。

---

## 12. 最后一条原则

Harness 不是一次做完的产品,是**一组随项目演化的约束**。第一版几
乎一定有漏洞——某些约束太严,某些太松。**用起来发现问题,改**。
改哪里?看"判据 2":如果是软约束太弱,就加 rule 或改 rule;如果
是硬约束被绕过,就加 hook;如果是状态丢失,就加文件标记。

这本身就是 harness 在你自己的工作流上的迭代——小步、每步可验证、
失败不扩散。

Claude Code 源码的那句话仍然适用:

> 错误路径就是主路径。

你的 harness 第一版的"错误"是正常的。第二版会比第一版好。但前
提是你把每次"harness 没挡住"的事件当作输入,而不是当作 harness
失败的证据。
