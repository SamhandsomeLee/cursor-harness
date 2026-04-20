# Cursor Harness

一套在 Cursor 中约束 AI agent 执行的控制系统,面向细粒度任务、全程监督的工作模式。

## 这是什么

Cursor 默认把 agent 的控制职责交给使用者(靠人看 diff、点 approval、手动切模型)。当任务规模变大、或你想把一份完整的设计文档拆成许多小任务一个个推进时,这种默认策略会开始力不从心——长会话漂移、越权修改、说完成没验证、出错不会自救。

本 harness 通过 **rules(约束注入)+ commands(工作流模板)+ subagents(独立验证)+ hooks(硬约束)** 四种机制组合,把那些默认交给人的控制职责显式化、机制化。核心能力:

- **任务图层**:把设计文档拆成一组可独立验证的小任务,一个个做,每个都有明确边界和完成标准
- **硬约束层**:关键越权(force push、危险 rm、范围外修改)在 hook 层真正阻断,不是靠 prompt 哄模型
- **独立验证层**:readonly verifier subagent 独立审视 diff,防止"说完成没验证"的共模误差
- **状态外化层**:任务图、plan、设计约束都以文件形式持久化,agent 不靠"记住"保持一致,每轮由 hook 自动注入

## 适用场景

**适合**:
- 有一份详细设计文档,想一步步推进而不是让 agent 一次写完
- 细粒度任务(每个 1-4 小时),需要全程监督
- 跨项目复用同一套工作纪律(新项目填一份 `harness.yaml` 就能用)
- 不想让 agent 随意改动工作区但又想用 Composer 2 这类便宜模型

**不适合**:
- 纯探索性编码(harness 的纪律反而是负担)
- 一次性小脚本(架势太重)
- 团队里对流程纪律没有共识(单人用效果最好)

## 快速开始

1. 把 `template/` 里的所有内容复制到你的项目根目录
2. 按 `docs/GUIDE.md` 里"初始化"那一节填写 `harness.yaml`
3. 给 hook 脚本加可执行权限:`chmod +x .cursor/hooks/*.sh scripts/harness/*.sh`
4. 安装依赖:`jq`、`yq`(macOS: `brew install jq yq`)
5. 在 Cursor 里重启一次,确认 hooks 被加载
6. 写好 `docs/design.md`,运行 `/breakdown` 生成任务图草稿
7. 审阅 `.cursor/tasks/DRAFT.md`,运行 `/breakdown-confirm` 固化
8. `/start-task 001` 开始做第一个任务

详见 `docs/GUIDE.md`。

## 三份文档

- `docs/GUIDE.md` — **使用文档**。安装、配置、日常工作流、故障排查。先读这份。
- `docs/ARCHITECTURE.md` — **设计文档**。为什么 harness 长这个样子,每个组件在控制论框架里的角色。想改 harness 之前读这份。
- `docs/WORKFLOW.md` — **完整示例**。从 design.md 到第一个任务完成的全流程演练。

## 目录说明

```
cursor-harness/
├── README.md               (当前文件)
├── docs/                   文档
├── template/               复制到项目的内容
│   ├── .cursor/
│   ├── scripts/harness/
│   ├── harness.yaml.example
│   └── .gitignore.harness
└── examples/               不同技术栈的 harness.yaml 示例
    ├── stm32-project/
    └── python-project/
```

## 前置依赖

- **Cursor**:2.4 或更高(需要 subagent、skills、完整 hook 事件支持)
- **操作系统**:macOS / Linux(hook 脚本是 bash,Windows 需额外移植)
- **外部工具**:`jq`、`yq`、`git`
- **模型访问**:Cursor 内部的 Composer 2 + Claude 系列(用于阶段化模型切换)

## 核心约定

**当你看到 `.cursor/tasks/*.md` 或 `.cursor/plans/*.md` 这些文件时**:它们是 harness 管理的状态文件,不要直接手工编辑(除非 GUIDE 里明确说可以)。要修改,走对应的 command。硬改可能导致状态不一致。

**当你看到 `harness.yaml` 时**:这是你项目对 harness 的声明,可以随意编辑。改完会影响 hook 行为。

**当你看到 `.cursor/hooks/*.sh` 或 `scripts/harness/*.sh` 时**:这些是 harness 的逻辑。你可以修改,但建议先读 ARCHITECTURE.md 理解每个脚本的角色。

## 版本与许可

- 版本:0.1(初始骨架)
- 许可:此压缩包由用户自用,内部使用不受限

## 致谢

设计参考 Claude Code 源码结构(书: *Harness Engineering — Claude Code 设计指南*)和 Anthropic ECC 项目的跨工具适配哲学。具体实现为 Cursor 独有机制优化。
