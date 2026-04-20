# /pause-task

暂停当前进行中的任务,清空活动任务状态,但保留 plan 文件以备恢复。

用于"这个任务先放放,换别的做"的场景——比如你发现需要先做另一个
任务,或者被打断去处理别的事。

## 前置检查

读 _meta.yaml 的 active_task。如果为空:

> 当前没有活动任务,没什么要暂停的。

## 步骤

1. **任务文件:**
   - frontmatter: `status: "todo"`(回到待办)
   - 保留 started 时间不变(表示"这个任务启动过")
   - 末尾追加一个"暂停记录"小节,包含:
     - 暂停时间
     - 当前进度说明(2-3 句话,用户可以事后补充)
     - 恢复时需要注意的事

2. **_meta.yaml:**
   - 对应任务 status 改回 "todo"
   - active_task 设为 null

3. **INDEX.md:**
   - 对应任务行标记从 `[~]` 改回 `[ ]`
   - "当前焦点"改回 "**无活动任务。**"
   - "进度概览"的进行中 -1,待做 +1

4. **Plan 文件处理:**
   - **保留** `.cursor/plans/task-<id>-v1.md` 不动
   - 删除软链 `.cursor/plans/current.md` 或指向一个空文件
   - 下次 /start-task <id> 时,如果检测到已有 task-<id>-v1.md,
     询问用户是恢复旧 plan 还是重新生成

5. **汇报:**

> 任务 <id> 已暂停。
> Plan 文件保留在 .cursor/plans/task-<id>-v1.md。
> 下次 /start-task <id> 时可以选择恢复此 plan 或重新生成。
> 现在可以 /start-task <其他 id> 启动别的任务。

## 纪律

- **暂停不是放弃**。如果真的要放弃,用 /abandon-task。区别在于
  abandon 会要求填写放弃原因,并把任务移到 archive。
- **暂停记录要写**,哪怕两句话。没有暂停记录,过几天回来你会
  不记得为什么停在这里。
