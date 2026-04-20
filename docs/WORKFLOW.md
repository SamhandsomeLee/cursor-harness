# 完整工作流示例

这份文档带你走一遍完整流程,从"有一份设计文档"到"第一个任务完
成"。用虚构的小项目举例,但每一步都对应 harness 里真实的命令和
文件状态。

假设你正在做一个 **Python 后端项目**,要新增用户认证功能。已经安装
了 harness(按 GUIDE.md 第 1 章),填好了 `harness.yaml`,下面开始。

---

## 场景设定

目录结构:

```
my-api/
├── docs/
│   └── design.md          ← 你刚写完,描述整个认证系统
├── src/
│   ├── main.py
│   └── models/
├── tests/
├── harness.yaml           ← 已填好
├── .cursor/               ← harness 已安装
└── scripts/harness/
```

`docs/design.md` 的内容大致:

```markdown
# 用户认证系统设计

## 目标
给 API 加上用户认证。用 JWT,支持登录、刷新、登出。

## 架构
- Auth schema: users 表存 id、email、password_hash、created_at
- Password: bcrypt 散列
- JWT: RS256 签名,access token 15 分钟,refresh token 30 天
- Middleware: 每个受保护 endpoint 先过 auth middleware

## 安全约束
- 不要在 token 里存邮箱等 PII
- Refresh token 存 DB,可单独撤销
- 所有敏感操作写审计日志

## 不做
- OAuth / SSO(后续再说)
- 双因素(后续再说)
```

---

## 第 0 天:初始化任务图

### 步骤 1 — 运行 /breakdown

打开 Cursor 的 agent chat。

**切到 Claude Opus**(任务拆分是高杠杆决策)。

输入:

```
/breakdown
```

agent 会:
- 读 `docs/design.md`
- 扫一眼 `src/` 看现状
- 产出 `.cursor/tasks/DRAFT.md`

大约 1-2 分钟后,你看到:

```
任务图草稿已生成,共 8 个任务,2 个 milestone。
请审阅 .cursor/tasks/DRAFT.md。
审阅时重点看:
- 任务粒度是否合适
- 依赖关系是否准确
- "不确定的边界"小节是否需要你拍板
确认满意后运行 /breakdown-confirm 固化。
```

### 步骤 2 — 审阅 DRAFT.md

打开 `.cursor/tasks/DRAFT.md`,大致内容:

```markdown
# 任务图草稿 — 来自 docs/design.md

生成时间: 2026-04-17T10:30:00Z
设计文档哈希: a3f2b1c4d5e6...
任务总数: 8

---

## Milestone 1 — 认证基础

- id: "001"
  title: "users 表 schema 和迁移"
  est_hours: 2
  depends_on: []
  design_ref: "docs/design.md#架构"
  rationale: "所有其他任务依赖 schema 存在"
  completion_criteria:
    - "Alembic 迁移脚本能上能下"
    - "users 表包含 id, email, password_hash, created_at"
    - "email 有唯一约束"

- id: "002"
  title: "password hashing 模块"
  est_hours: 2
  depends_on: ["001"]
  design_ref: "docs/design.md#架构"
  rationale: "独立模块,有清晰的输入输出"
  completion_criteria:
    - "hash_password(pw) 和 verify_password(pw, hash)"
    - "使用 bcrypt,cost factor 12"
    - "单元测试覆盖空密码、长密码、非法输入"

- id: "003"
  title: "JWT 签发与校验"
  est_hours: 3
  depends_on: []
  depends_type: "technical"
  ...

(省略)

## 不确定的边界(需要用户决策)

- docs/design.md 提到"审计日志",是作为 milestone 1 做还是放 backlog?
- Refresh token 撤销机制的细节设计文档没说清,先按"DB 中存 jti,
  登出时软删除"做,还是先讨论再开工?
```

你审阅后发现:

1. 任务 001 写成"schema 和迁移"没问题
2. 任务 003(JWT)其实不依赖 001,可以和 001、002 并行(但目前 draft
   写对了,`depends_on: []`)
3. "不确定的边界"里,审计日志你决定放 backlog(不在当前 milestone),
   refresh token 撤销按 draft 提议的做

你在 DRAFT.md 里把"不确定的边界"那两条划掉(或删掉),因为你已
经决定了。保存。

### 步骤 3 — 固化

```
/breakdown-confirm
```

agent 创建任务文件,并输出:

```
任务图已固化。
- 任务总数: 8
- Milestone 数: 2
- 文件位置: .cursor/tasks/
下一步: 打开 INDEX.md 看整体,运行 /start-task 001 启动第一个任务。
```

现在 `.cursor/tasks/` 下是:

```
.cursor/tasks/
├── INDEX.md
├── _meta.yaml
├── milestone-1-auth-foundation/
│   ├── 001-users-schema.md
│   ├── 002-password-hashing.md
│   ├── 003-jwt-signing.md
│   └── ...
├── milestone-2-auth-api/
│   └── ...
└── archive/
    └── DRAFT-2026-04-17T10-30-00.md
```

### 步骤 4 — 提交

```bash
git add docs/design.md .cursor/tasks/ harness.yaml
git commit -m "chore: init harness + task graph for auth system"
```

**这次提交很重要**——它建立了 design.md 和任务图的初始一致点。以后
任何 design.md 改动都能被漂移检测发现。

---

## 第 1 天:做第一个任务

### 步骤 1 — 看状态

打开 `.cursor/tasks/INDEX.md`。扫一眼进度概览和任务列表。

### 步骤 2 — 启动 001

在 Cursor 里(新 chat 或继续),**仍然用 Claude Sonnet 或 Opus**
(因为 /start-task 要展开 plan,也是 planning 阶段)。

输入:

```
/start-task 001
```

agent 做四项检查:

1. **活动任务唯一性**:没有其他进行中的,✓
2. **任务存在**:001 存在,✓
3. **状态**:todo,✓
4. **依赖软检查**:depends_on 为空,✓
5. **设计文档漂移**:哈希一致,✓

全通过,进入 plan 展开。

agent 调研代码库,找到 `src/models/__init__.py`、现有的 Alembic 配
置等,然后产出 plan:

```markdown
# Plan — 任务 001: users 表 schema 和迁移

**任务文件**: `.cursor/tasks/milestone-1-auth-foundation/001-users-schema.md`
**创建时间**: 2026-04-17T14:00:00Z
**预估工时**: 2 小时

## 目标

新增 users 表的 SQLAlchemy 模型和 Alembic 迁移,让后续任务能基于此
开展。本任务结束时,数据库里应该能创建 users 表,并通过迁移回滚。

## 非目标

- 不实现 password hashing(任务 002)
- 不实现登录接口(任务 005)
- 不添加用户创建 API(任务 004)

## Scope(可修改的文件)

- src/models/user.py (新建)
- src/models/__init__.py (在 __all__ 里加 User)
- alembic/versions/<timestamp>_create_users_table.py (新建,
  由 alembic revision --autogenerate 生成)
- tests/models/test_user.py (新建)

## Invariants

- 现有模型(如果有)的 schema 不受影响
- Alembic 迁移链无断裂(能 upgrade 也能 downgrade)
- email 字段有唯一索引

## 方法

1. 在 `src/models/user.py` 定义 `User(Base)` 类:
   - id: Integer, primary key
   - email: String(255), unique, not null, indexed
   - password_hash: String(255), not null
   - created_at: DateTime, default=utcnow

2. 在 `src/models/__init__.py` 导入 User 并加入 __all__

3. 运行 `uv run alembic revision --autogenerate -m "create users table"`
   检查生成的迁移文件,确认 upgrade() 和 downgrade() 都对

4. 在 `tests/models/test_user.py` 添加:
   - test_user_creation(): 能成功创建
   - test_email_uniqueness(): 重复 email 抛 IntegrityError
   - test_required_fields(): email 或 password_hash 为空时拒绝

## 风险

- 如果项目有现有迁移但本地 DB 没 migrate,autogenerate 可能会生成
  意外的 diff。先确认 `alembic current` 是 head
- email 唯一索引的实际约束名要和 autogenerate 生成的匹配,否则以
  后修改字段会麻烦

## 验证

- 跑 `bash scripts/harness/verify-py.sh`
- 跑 `bash scripts/harness/scope-check.sh`
- 人工:`uv run alembic upgrade head` → `uv run alembic downgrade -1`
  → `uv run alembic upgrade head`,确认可逆
```

并且:

- 任务文件 status 改为 `in-progress`
- _meta.yaml 的 active_task 改为 "001"
- INDEX.md 相关行从 `[ ]` 改为 `[~]`
- `.cursor/plans/current.md` 指向新生成的 plan

agent 输出:

```
任务 001 已启动。
Plan 已生成:.cursor/plans/current.md
请审阅 plan,特别是 Scope 和 Invariants 两节。
确认无误后,切到实现模型(通常 Composer 2),运行 /implement。
```

### 步骤 3 — 审阅 plan

你打开 `.cursor/plans/current.md` 读一遍。几处想改:

- 方法步骤 3 里"确认 alembic current 是 head"这件事太底层,放到
  "风险"里就够,不需要单独一步
- tests 里加一条 test_created_at_default(测试默认值工作)

你直接在 plan 文件里改。**不需要重启任务**。改完保存。

### 步骤 4 — 实现

**切到 Composer 2**(便宜模型,做实现)。

输入:

```
/implement
```

Composer 2 开始做事。期间:

- `before-prompt.sh` 每一轮都把当前任务和 plan 注入上下文——所以
  Composer 2 永远"看着" plan 工作
- 它新建 `src/models/user.py`,调用一次 shell `uv run alembic revision
  --autogenerate -m "create users table"`
- `after-edit.sh` 在每次文件编辑后跑了 `ruff format`,并把文件路径
  记到 `.cursor/edit.log`
- 它没有试图改 `scripts/harness/` 里的任何文件(因为 rules 明确禁
  止,也因为 `before-shell.sh` 会拦)

中间有一次 alembic 自动生成的迁移文件里有一个多余的 op,Composer 2
想手动编辑那个文件。这个文件在 plan 的 Scope 里,所以能改。它改
了,报告给你:

```
alembic autogenerate 生成的迁移包含了一个意外的 op(处理某个无关的
模型),我手动删除了那段,保留了 users 表的创建/删除。请确认:
<diff 粘贴>
```

你确认,让它继续。

完成后它运行 verify:

```
/verify
```

（或 `/implement` 命令内部会自己跑 verify，取决于你的实际 prompt。）

`scripts/harness/verify-py.sh` 输出:

```
[harness] mypy 类型检查: PASS
[harness] ruff lint: PASS
[harness] ruff 格式检查: PASS
[harness] pytest: PASS
[harness] 所有检查通过
```

`scripts/harness/scope-check.sh`:

```
[harness] 对照 plan: .cursor/plans/current.md
[harness] 范围 OK (4 个文件均在 Scope 内)
```

`.cursor/.last-verify-ok` marker 被写入。

Composer 2 报告:

```
实现完成,验证通过。
- 改了文件:
  - src/models/user.py (新建)
  - src/models/__init__.py
  - alembic/versions/20260417_abc123_create_users_table.py (新建)
  - tests/models/test_user.py (新建)
- 关键决策:
  - bcrypt cost factor 留给任务 002 决定,这里的 password_hash
    只是 String(255) 容器
  - created_at 用 server_default=func.now(),不是 Python 的 datetime.utcnow()
- 请审阅 diff。无误后运行 /review 做最后审查,或直接 /complete-task。
```

### 步骤 5 — 独立 Review

**开一个新 Cursor chat**(或手动切到 Claude Sonnet,详见
`commands/review.md` 的 fallback 方案)。

输入:

```
/review
```

verifier 独立审查,产出报告:

```
## 独立审查报告

**任务:** 001 — users 表 schema 和迁移
**审查时间:** 2026-04-17T15:30:00Z

### 1. Scope 符合度

PASS

改动的 4 个文件均在 plan 声明的 Scope 内。

### 2. Invariants 逐条

- **现有模型 schema 不受影响**: PASS
  检查 src/models/ 其他文件,未被修改。
- **Alembic 迁移链无断裂**: 无法从静态分析确认。
  迁移文件语法正确,但 upgrade 和 downgrade 的往返测试
  应该人工跑一遍。
- **email 字段有唯一索引**: PASS
  迁移文件中 `op.create_index('ix_users_email', 'users', ['email'], unique=True)`。

### 3. 完成度

- [x] Alembic 迁移脚本能上能下: 语法正确,人工验证推荐
- [x] users 表包含 id, email, password_hash, created_at: 确认
- [x] email 有唯一约束: 确认

### 4. 发现的问题

**中等(建议修复):**

- `src/models/user.py` 的 `__repr__` 方法返回 f"<User {self.email}>",
  会在日志里泄漏 email(PII)。design.md 明确说 "不要在 token 里
  存邮箱等 PII",虽然这不是 token,但同一原则适用——日志也是潜在
  泄漏点。建议改为 `<User id={self.id}>`。

**轻微(可留到后续):**

- `tests/models/test_user.py` 的 test 之间没有显式 cleanup,依赖
  pytest fixture 的回滚。现在能过是因为项目用了 transactional
  fixture,但如果改了 fixture 配置可能会坏。

### 结论

**需先修复这些问题** — 中等问题(PII 泄漏风险)应该在 /complete-task
之前修掉。
```

### 步骤 6 — 修复 review 发现的问题

切回 Composer 2:

```
修复 review 的中等问题——User.__repr__ 改为不返回 email,避免 PII
日志泄漏。
```

Composer 2 改 `src/models/user.py`,再跑 verify,通过。

### 步骤 7 — 完成任务

```
/complete-task
```

agent 检查:

- 验证门禁:`.last-verify-ok` 存在且新于最近改动,✓
- Scope 校验通过,✓
- 完成标准逐条核对:全部可机械验证的都过了,✓

状态流转:

- `src/models/...` 的那个任务文件 status → "done"
- INDEX.md 从 `[~]` 改为 `[x]`,进度概览更新
- Plan 归档到 `.cursor/plans/archive/task-001-v1.md`
- `.cursor/.last-verify-ok` 被清除

agent 报告:

```
✅ 任务 001 已完成。

因此解锁的下游任务:
- 002: password hashing 模块

仍未解锁的下游任务:
- 004: 用户创建 endpoint (还依赖: 002, 005)
- ...

下一步:/start-task 002 继续,或 cat .cursor/tasks/INDEX.md 看整体。
```

### 步骤 8 — commit

```bash
git add -A
git commit -m "feat: users table schema and migration (task 001)"
```

---

## 一个常见场景:设计文档改了

第 3 天,你在做任务 005(登录 endpoint)时意识到 design.md 里
refresh token 的存储策略有漏洞。你想改设计。

### 选项 A:先暂停任务,改设计,再同步任务图

```
/pause-task
```

任务 005 回到 todo 状态,active_task 清空。

你编辑 docs/design.md,改了"Refresh Token 存储"那一节。

```
/sync-tasks
```

(先切回 Claude Sonnet/Opus 做分析)

agent 对比 design.md 的 git diff,产出 `.cursor/tasks/SYNC-DRAFT.md`:

```markdown
# 任务图同步提案

旧 hash: a3f2b1c4...
新 hash: d8e7f6b5...

## 任务定义变更

### 任务 005 — 登录 endpoint

**变更原因:** design.md "Refresh Token 存储" 从"随机 jti"改为
"用户哈希 + 随机盐"

**提议变更:**
- 方法步骤 3 "生成 jti" 改为 "生成 hash(user_id + salt)"
- Scope 新增 src/auth/refresh_store.py

### 任务 006 — 刷新 token 流程

...
```

你审阅,确认,手动应用变更(本 harness v0.1 的 /sync-confirm 是手
动流程,编辑任务文件+更新 _meta.yaml 的 design_doc_hash)。

```
/start-task 005
```

继续。

### 选项 B:直接改任务图和设计

如果你判断"设计的改动很局部,不值得走完整 sync 流程",可以:

1. 直接编辑任务文件(005 和 006 的 plan)
2. 同步修改 docs/design.md
3. 更新 _meta.yaml 的 design_doc_hash 手动计算:
   `sha256sum docs/design.md | cut -d' ' -f1`
4. 继续 `/start-task` 时漂移检测会通过(因为哈希一致)

两种选项没有对错,当下判断选哪个。

---

## 一个常见场景:agent 陷入循环

任务 003(JWT 签发)做到一半,Composer 2 反复在 `cryptography` 库的
RSA key 生成上出错。你看到三次尝试都失败了,shell-counter.sh 的熔
断警告已经触发,agent 提示"考虑调用 /checkpoint"。

### 步骤 1 — /checkpoint

```
/checkpoint
```

Composer 2 停下,输出 checkpoint 报告:

```
## Checkpoint

**任务:** 003 — JWT 签发与校验

### 现状分析

1. **目标:** 实现 JWT 签发和校验,用 RS256
2. **已完成:** 
   - 安装依赖 (pyjwt, cryptography)
   - 新建 src/auth/jwt_module.py 的骨架
3. **卡点:** `cryptography.hazmat.primitives.asymmetric.rsa` 的
   key 生成 API 调用报错 "... 'RSAPublicKey' object has no attribute ..."
4. **最近三次尝试:**
   - 尝试 1: 用 `generate_private_key()` 然后 `.public_key()` → TypeError
   - 尝试 2: 加了 `public_format` 参数 → ValueError
   - 尝试 3: 回到尝试 1 的方式但改了 serialize 调用 → 同样 TypeError
5. **共同点:** 三次都是试图在内存中生成 key pair 并立即使用。没有
   考虑"从配置/环境读取预生成 key"这个路径。

### 三个方向

**A. 继续路径,修正 API 调用**
- 查 cryptography 0.43 的 API 文档
- 风险: 已经试了三次,可能 API 理解有根本性错误

**B. 换方法:用预生成的 key 文件**
- 改 plan:key 生成挪到 ops 脚本,代码只读取
- 这其实更接近生产实践(key 不应该在代码里动态生成)

**C. 问题在 plan 本身**
- plan 的方法步骤 2 "在启动时生成 key pair" 是错的
- 应该:开发时手动 openssl 生成,代码读环境变量里的路径

### 推荐

我推荐 **C**。原因:即使修好 cryptography 的 API 调用(方向 A),生
产上动态生成 RSA key 也是反模式——每次重启就换 key,所有已签发的 token
就失效。plan 的方法步骤 2 需要修正。

等待用户决定。
```

### 步骤 2 — 决定

你同意方向 C。让 agent 修改 plan:

```
同意方向 C。修改 .cursor/plans/current.md 的方法步骤 2 为"从环境变量
JWT_PRIVATE_KEY_PATH 读取预生成的 RSA 私钥文件",然后继续实现。
```

Composer 2 修改 plan,继续。之后几轮就顺利通过了。

---

## 总结

这个流程的价值不在"每一步都要走",而在**每一步都有可介入的点**:

- `/breakdown` 和 `/breakdown-confirm` 让你拍板任务图
- `/start-task` 里的四重检查让你看见依赖、漂移、状态问题
- plan 生成后你可以直接编辑
- `/implement` 期间 hooks 提供硬约束
- `/review` 用独立观测器破除共模
- `/complete-task` 有门禁防止"说完成没验证"
- `/checkpoint` 在卡住时强制停下反思
- `/sync-tasks` 处理设计文档漂移
- `/pause-task` 和 `/abandon-task` 让任务状态机不变成摆设

任何时刻你都可以脱离流程(直接编辑文件、手动跑脚本、跨会话切
换),但 harness 在每个流程节点替你守着"不要偏"、"不要忘"、"不
要作弊"。
