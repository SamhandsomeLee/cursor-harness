# /git-workflow [阶段]

按本仓库 **Git 工作流 skill** 执行：分支、中文提交、合并/变基、PR 与发版。执行前**必须先读**（或确认已读）规范全文：

- `.cursor/skill/git-workflow/SKILL.md`

本 command 只规定**调用顺序与检查点**；**提交说明/PR 文案语言、Conventional 类型、禁止对 `main` 强推等**一律以该 skill 为准。若与 skill 冲突，以 skill 为准。

## 参数

- **省略**：输出「每日协作速览」：从 `start` 到 `pr-prep` 的要点 + 指向上表与 skill 的速查表。
- **`start`**：开始新功能——从受保护主分支切出功能分支（命名见 skill「分支命名」）。
- **`commit`**：将当前改动按 skill「提交信息」做成一次或多次 **中文主题 + 英文 type 前缀** 的提交（禁止无意义 `WIP` 作为终态说明）。**专用于提交的详细检查单**见 **`.cursor/commands/git-commit.md`**（`/git-commit`）。
- **`sync`**：用远端更新当前分支与 `main` 的关系（`fetch` 后 `merge` 或 **团队约定下** 对**仅自己使用**的功能分支做 `rebase`）。
- **`pr-prep`**：开 PR 前整理历史（rebase/merge）、自检、**仅对功能分支** `push` 时使用 `--force-with-lease`（若曾 rebase）；不得对 `main` 强推。
- **`conflict`**：按 skill「冲突处理」：预判合并、解决、`add`、`commit`。
- **`merge-local`**：本地**预判**合并（`--no-commit --no-ff`）或正式合入，步骤见 skill。
- **`release`**：打附注标签、推送标签、从标签生成变更范围（`git log`），见 skill「发版与语义化版本」。
- **`cleanup`**：合入后删除已合并的本地功能分支；PowerShell 下按 skill 提示**人工筛选**后删除，避免盲目管道。
- **`stash`**：工作区需要切换分支时，按 skill 使用 `git stash` / `pop`。

## 流程 A：新功能从开出分支到可提 PR

**前提**：当前工作区干净或已用 `stash` 处理。远程名默认 `origin`，主分支名以仓库为准（skill 以 `main` 为例）。

1. **更新本地主分支**  
   `git fetch origin`  
   `git checkout main`（或本仓库主分支名）  
   `git pull`（或 `git merge origin/main`，与团队习惯一致）
2. **开分支**（示例）  
   `git checkout -b feature/<短横线名>`
3. 开发、小步 `commit`（见下「流程 B」）。
4. **与 main 同步**（见流程 C），解决冲突。
5. **推远端并开 PR**：PR 标题/描述**中文**，结构见 skill「PR 工作流」。

## 流程 B：提交（`commit` 阶段）

按 **`.cursor/commands/git-commit.md`**（`/git-commit`）执行：从 `status`、拆分到撰写 **中文 + type** 的说明与 `git add` / `git commit` 的完整要求均在该文件中，skill 的提交章节为规范来源。

## 流程 C：与主分支同步（`sync` / `pr-prep`）

- **合并策略**（历史保留分叉）：在功能分支上 `git merge origin/main`（或先 `checkout main` + `pull` 再回功能分支 `merge main`），解决冲突后提交。
- **变基策略**（线性历史，**仅限仅自己使用的分支**）：`git fetch origin` → `git rebase origin/main` → 解决冲突 → 继续 rebase。推送：`git push --force-with-lease origin <分支名>`。  
- **不要**对多人共用分支、已进主干的公共分支、或**受保护主分支**做 rebase/强推（skill 有明确禁止项）。

`pr-prep` 在同步之后补充：跑本地/CI 能跑的检查、对照 skill 的「PR 描述建议结构」自查。

## 流程 D：冲突（`conflict`）

1. 按 skill：可用 `git merge <分支> --no-commit --no-ff` 预判。
2. 逐文件解决 → `git add` → `git commit`（或 rebase 流程中的 `git rebase --continue`）。

## 流程 E：发版（`release`）

1. 确保 `main`（或发版分支）上版本与 tag 方案与团队一致。
2. 按 skill 使用 `git tag -a` 与 `git push origin <tag>`。
3. 用 `git log <旧tag>..<新tag> --oneline --no-merges` 等生成变更说明。

## 硬约束速记（与 skill 一致）

- 提交与 PR 默认**中文**；`feat`/`fix` 等 type 可保留英文以便工具识别。
- 不在 `main` 上堆未经评审的随意提交；不提交密钥与无关大文件。
- 公共/共享分支不随意 rebase 改写历史；强推**仅** `--force-with-lease` 且**仅**针对约定好的功能分支。
- 对「已推送且共享」的订正优先 `git revert`，而非改写历史（详见 skill 速查表）。

## 输出要求（由 Agent 执行本 command 时）

- 在给出具体 `git` 命令前，已引用或复述 skill 中与当前阶段相关的规则（尤其中文提交与 rebase/强推边界）。
- 若用户未指定阶段且省略参数，用简短列表说明 **A→B→C** 的推荐顺序，并指向 `SKILL.md` 全文与「常见工作流速查」表。
