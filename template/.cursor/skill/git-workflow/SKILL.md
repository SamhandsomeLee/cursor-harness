---
name: git-workflow-cn
description: >-
  中文 Git 工作流指南：分支策略、合并与变基、冲突处理、PR 与发版、Conventional Commits。
  在本仓库处理分支、提交信息、合并/变基、冲突、标签与协作流程时使用。
  本仓库要求：提交说明与 PR 标题/说明默认使用中文（类型关键字可保留 feat/fix 等英文以便工具解析）。
---

# Git 工作流（中文）

## 本仓库强制约定：提交与 PR 使用中文

- **提交说明（commit message）**：**必须使用中文**撰写主题与正文。说明「为什么」比罗列「改了什么」更重要。
- **Pull Request**：标题与描述**默认使用中文**（可与英文技术名词混排，如 OAuth2、CRC16）。
- **类型前缀**：建议保留 Conventional Commits 的英文 **type**（如 `feat`、`fix`），便于钩子与变更日志工具识别；**冒号后为中文主题**。

示例：

```text
feat(auth): 接入 OAuth2 登录

外部身份服务在高峰时段偶发 503，本提交增加最多 3 次指数退避重试。

关闭 #123
```

不推荐：

```text
fix(api): handle null response   # 主题应避免纯英文（本仓库）
更新了东西                      # 主题模糊
WIP                             # 禁止作为最终提交说明
```

---

## 何时启用本 skill

- 为新模块或新协作方式约定 Git 流程
- 选择分支模型（GitHub Flow / 主干开发 / GitFlow）
- 撰写**中文**提交说明与 PR 描述
- 处理合并冲突、发版与标签
- 新成员熟悉本仓库协作习惯

---

## 分支策略

### GitHub Flow（多数团队推荐）

适合持续交付、中小团队。

```text
main（受保护，随时可发布）
  ├── feature/用户认证      → PR → 合并进 main
  ├── feature/支付流程      → PR → 合并进 main
  └── fix/登录异常          → PR → 合并进 main
```

**规则简述：**

- `main` 始终保持可部署
- 从 `main` 拉短生命周期功能分支
- 就绪后开 PR，评审与 CI 通过后合并
- 合并后尽快部署（按团队节奏）

### 主干开发（Trunk-Based）

适合强 CI/CD、特性开关成熟的高频交付团队。

**规则简述：**

- 尽量短分支（例如 1～2 天内合并），或直接合入主干
- 未完成能力用特性开关隔离
- 合并前 CI 必须通过

### GitFlow（发版周期明确、流程较重）

适合固定发版窗口、多环境协调。

```text
main（仅生产发布）
  └── develop（集成）
        ├── feature/...
        ├── release/1.0.0   → 合并到 main 与 develop
        └── hotfix/...      → 合并到 main 与 develop
```

### 如何选择

| 策略       | 团队规模 | 发版节奏   | 典型场景           |
|------------|----------|------------|--------------------|
| GitHub Flow | 不限   | 持续       | SaaS、Web、产品迭代 |
| 主干开发   | 有经验、自动化强 | 每日多次 | 高频交付 + 特性开关 |
| GitFlow    | 较大     | 按计划发版 | 企业、合规、多环境  |

---

## 提交信息（Conventional Commits + 中文主题）

### 格式

```text
<类型>(<范围>): <中文主题>

[可选正文]

[可选页脚]
```

### 常用类型

| 类型     | 用途     | 示例（中文主题） |
|----------|----------|------------------|
| feat     | 新功能   | feat(auth): 接入企业 SSO |
| fix      | 缺陷修复 | fix(api): 修复订单并发下的竞态 |
| docs     | 文档     | docs(readme): 补充编译与烧录步骤 |
| style    | 格式调整 | style: 统一某文件缩进（无逻辑变更） |
| refactor | 重构     | refactor(db): 抽出连接池初始化 |
| test     | 测试     | test(proto): 增加 CRC 边界用例 |
| chore    | 杂项维护 | chore(deps): 升级构建依赖 |
| perf     | 性能     | perf(query): 为用户表增加索引 |
| ci       | CI/CD    | ci: 在流水线中启用缓存 |
| revert   | 回滚     | revert: 回滚「feat(auth): 接入 OAuth2 登录」 |

### 提交模板（可选）

在仓库根目录放置 `.gitmessage`（节选）：

```text
# <类型>(<范围>): <中文主题，祈使句，建议不超过约 50 字>
# 正文：说明动机与权衡，避免只复制 diff
# 页脚：BREAKING CHANGE、关闭 #issue 等
```

启用：

```bash
git config commit.template .gitmessage
```

---

## 合并与变基

### merge（保留分叉历史）

```bash
git checkout main
git merge feature/user-auth
```

**适合：** 合入 `main`、需要保留真实历史、多人基于该分支继续开发。

### rebase（线性历史）

```bash
git checkout feature/user-auth
git rebase main
```

**适合：** 在**仅自己使用**或团队约定允许的分支上，把提交挪到最新 `main` 之上；更新 PR 前整理历史。

**更新功能分支：**

```bash
git checkout feature/user-auth
git fetch origin
git rebase origin/main
# 解决冲突后
git push --force-with-lease origin feature/user-auth
```

### 不要随意 rebase 的情况

- 他人已基于该分支开发
- 已合并进主干的公共分支
- 受保护分支（如 `main` / `develop`）

---

## Pull Request 工作流

### PR 标题（中文 + 类型前缀示例）

```text
feat(auth): 为企业用户增加 SSO 支持
fix(api): 修复订单处理中的竞态条件
docs(api): 补充 v2 接口 OpenAPI 说明
```

### PR 描述建议结构

```markdown
## 背景与目标

## 实现要点

## 如何验证

- [ ] 单元测试
- [ ] 集成/联调
- [ ] 手动验证步骤（硬件/串口等按项目填写）

## 风险与回滚

## 检查清单

- [ ] 符合项目风格与静态检查
- [ ] 自检通过
- [ ] 复杂逻辑有注释或文档
- [ ] 无新增无意义告警
- [ ] 关联 issue：关闭 #123
```

### 评审关注点（摘要）

- 是否解决问题、边界是否覆盖
- 可读性、可维护性、测试与安全
- 变更粒度是否合适（建议单次 PR 尽量聚焦）

---

## 冲突处理

### 预判合并（不自动提交）

```bash
git checkout main
git merge feature/user-auth --no-commit --no-ff
```

### 解决后

```bash
git add <文件>
git commit
```

**常用策略：** 小步合并、频繁同步 `main`、避免长期大分支、合并窗口内及时沟通。

---

## 分支命名（示例）

```text
feature/user-authentication
fix/login-redirect-loop
hotfix/critical-security-patch
release/1.2.0
experiment/new-caching-strategy
```

### 清理（Linux/macOS 示例）

```bash
git branch --merged main | grep -v "^\*\|main" | xargs -n 1 git branch -d
git fetch -p
```

Windows PowerShell 可改用 `git branch --merged main` 人工筛选后 `git branch -d`。

### 贮藏（stash）

```bash
git stash push -m "WIP: 用户认证"
git stash list
git stash pop
```

---

## 发版与语义化版本

`MAJOR.MINOR.PATCH`：不兼容变更 / 新功能兼容 / 兼容修复。

### 附注标签示例

```bash
git tag -a v1.2.0 -m "发布 v1.2.0

特性：
- 用户认证
- 密码重置

修复：
- 登录重定向

破坏性变更：无"

git push origin v1.2.0
```

### 从提交生成变更列表（示例）

```bash
git log v1.1.0..v1.2.0 --oneline --no-merges
```

---

## 推荐 Git 配置（摘录）

```bash
git config --global init.defaultBranch main
git config --global pull.rebase true
git config --global diff.algorithm histogram
git config --global color.ui auto
```

---

## 常见工作流速查

| 任务       | 命令 |
|------------|------|
| 新建分支   | `git checkout -b feature/name` |
| 切换分支   | `git checkout branch-name` |
| 合并       | `git merge branch-name` |
| 变基       | `git rebase main` |
| 查看历史   | `git log --oneline --graph` |
| 撤销上次提交（保留改动） | `git reset --soft HEAD~1` |
| 已推送的撤销 | `git revert HEAD` 再推送 |

---

## 反模式（避免）

- 直接在 `main` 上堆积无评审提交
- 将密钥、`.env` 等敏感文件提交入库
- 巨型 PR 难以评审
- 主题含混的提交说明（尤其在本仓库应避免非中文主题）
- 对公共 `main` 使用强推覆盖历史
- 长期不合并的巨型功能分支

---

## 说明

本 skill 由通用 Git 工作流实践整理，并**强化本仓库「提交与 PR 使用中文」的约定**。若与团队后续书面规范冲突，以团队规范为准。
