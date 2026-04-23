# /git-commit

在**本仓库**执行一次或多次 `git` 提交，**必须**遵守 `.cursor/skill/git-workflow/SKILL.md` 中的约定（**中文**主题与正文、Conventional 英文 `type`、说明动机等）。本 command 是提交场景的专用检查单；与 skill 冲突时以 skill 为准。

## 执行前

- **必读段落**：skill 中「本仓库强制约定：提交与 PR 使用中文」「提交信息（Conventional Commits + 中文主题）」两节。  
- 若仓库根目录已存在 **`.gitmessage`** 且已 `git config commit.template .gitmessage`，优先按模板撰写。

## 消息格式（不得偏离）

**第一行（主题行）**：

```text
<类型>(<范围>): <中文主题，祈使语气，约 50 字内>
```

- **类型**：使用英文小写，如 `feat`、`fix`、`docs`、`refactor`、`test`、`chore`、`perf`、`ci` 等（见 skill 类型表）。  
- **范围**：可选，用英文或项目惯用短名（如 `mdb`、`hal`），无则写 `fix:` / `chore:` 等不带括号形式亦可。  
- **冒号后**：**必须是通顺中文**，可夹英文专名（OAuth2、CRC、UART 等）。**禁止**整行主题为纯英文句子。

**正文（可选、推荐）**：说明**为什么**改、取舍；避免只贴 diff 摘要。非平凡变更应写。

**页脚（可选）**：`关闭 #<issue>`、BREAKING CHANGE 等，见 skill 示例。

### 正例与反例（与 skill 一致）

- **可接受**：`feat(mdb): 增加日志模块入口与 FreeRTOS 任务桩`  
- **不可接受作终态说明**：`WIP`、`fix: update`、纯英文主题如 `fix(api): handle null response`、含混的「更新了东西」。

## 提交前检查（按顺序）

1. **`git status`**：列出将纳入提交的路径；**排除**被 `.gitignore` 的构建产物、本不应入库的二进制/密钥。  
2. **范围理性**：若当前改动可拆成多个独立故事（如「修 bug」与「无关格式化」），建议**多次 `commit`**，每次一条清晰主题。  
3. **暂存**：`git add` 对应当前这一条提交要包含的文件；避免 `git add .` 把无关文件一起带走（除非经确认全属同一逻辑变更）。  
4. **编写说明**：在编辑器中 `git commit`（无 `-m`）写完整多行消息；或在确认主题与正文无需多行时 `git commit -m "第一行" -m "正文…"`。  
5. **自检**：默读第一行是否 **type + 中文主题**、正文是否说清了动机。

## 由 Agent 执行时的输出要求

- **先**根据 `git status` / `git diff --stat` 归纳变更意图，**再**起草符合上文的**完整**提交说明；不得用占位符如「TBD」代替中文主题。  
- 向用户展示建议的**完整** commit message（含可选正文/页脚），用户确认后或代理直接执行时，再执行 `git add` 与 `git commit`。  
- 若发现敏感信息或误纳入忽略文件，**先**要求移出暂存区或从索引剔除，**不要**先提交。  
- 提交流程完成后可提示：下一步推送、与 `main` 同步或开 PR 时，使用 **`.cursor/commands/git-workflow.md`** 的 `sync` / `pr-prep` 阶段。

## 不在本 command 内强行规定的项

- 是否 `--signoff`、GPG 签名、预提交 hook：以项目配置与团队为准。  
- 与远端同步、rebase、强推：见 **`.cursor/commands/git-workflow.md`**，勿在本命令中代替完整 Git 工作流。
