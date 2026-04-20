# /verify

主动触发验证流程。通常在 /implement 完成时自动调用,但也可以手动
运行(例如你中途想检查一下进度)。

## 步骤

1. **识别受影响的 stack。** 扫描 git status,看改动的文件是哪些
   类型:
   - `.py` → Python stack
   - `.ts/.tsx/.js/.jsx` → TS stack
   - `.c/.h/.cpp/.hpp/.s` → 嵌入式 C stack
   - `.go` → Go stack
   - 其他 → 根据 harness.yaml 的配置

2. **根据 harness.yaml 的 `verify` 节调用对应脚本。** 
   例如:
   - Python stack → `bash scripts/harness/verify-py.sh`
   - 嵌入式 stack → `bash scripts/harness/verify-embedded.sh`
   
   如果一个任务改动跨多个 stack,全部跑。

3. **然后必跑:`bash scripts/harness/scope-check.sh`**

4. **报告验证结果:**
   - 每个脚本粘贴**尾部输出**(包括 PASS/FAIL 行)
   - 不要只说"通过",要贴实际输出
   - 不要"总结"脚本输出,要原样贴
   
   格式:
   
   ```
   ## verify-py.sh 输出(尾部):
   ========================================
   [harness] 所有检查通过
   exit 0
   
   ## scope-check.sh 输出(尾部):
   [harness] 范围 OK
   exit 0
   ```

5. **如果任一脚本失败:**
   - 不要声明验证通过
   - 分析失败原因(类型错误/测试失败/scope 违规)
   - 提出修复方案,等用户确认
   - **不要修改脚本本身来绕过失败**

6. **如果全部通过:**
   - 验证脚本会自己创建 `.cursor/.last-verify-ok` marker
   - 提示用户:"验证全部通过。如果任务完成,可以运行 /complete-task。"

## 纪律

- **永远贴真实输出。** "看起来通过了" 不行。
- **永远不改脚本让它过。** 如果你觉得脚本有 bug,告诉用户,让
  用户决定要不要改。
- **scope-check 不可跳过。** 即使你觉得改动范围都在 plan 内,
  也要跑这个脚本——plan 里声明的 Scope 可能和你记忆里的不一样。
