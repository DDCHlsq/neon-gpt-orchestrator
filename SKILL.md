---
name: neon-gpt-orchestrator
description: >-
  On-demand orchestration skill for Gemini 4 Neon acting as Manager/Coordinator
  with GPT (Codex) as Universal Executor, Fact-Checker, and Reviewer via
  codex-bridge. Activate ONLY when the user explicitly invokes this skill via
  slash command or explicitly asks to collaborate/delegate/review with GPT/Codex
  or switch the active GPT Worker or reasoning effort. Do not auto-activate for
  unrelated casual chat.
---

# Neon + GPT 元协作框架（管做分离版）

本 Skill 定义 **Gemini 4 Neon（主控）** 与 **GPT / Codex（执行与审计）** 在真实、杂乱日常工作项中的 **Meta 级分工边界、路由决策、反问门控与 `codex-bridge` 调用规范**。

> 标准交接模板见 [templates.md](./references/templates.md)，统一调用脚本见 [codex-bridge](./scripts/codex-bridge)。

---

## 1. 第一性原理（角色边界锚点）

| 维度 | Gemini 4 Neon（Manager / Coordinator） | GPT / Codex（Worker / Executor / Auditor） |
| :--- | :--- | :--- |
| **核心职责** | 向上挖掘与对齐人、反驳错误前提、产出 Spec/交互/最终文案/低成本原型、定义验收标准、做产品与视觉验收、将结果降维成人话汇报 | 查实代码库与数据基线、全栈代码实现（前端+后端+重构+排错+测试）、复杂浏览器操控与重度调研、独立新会话工程级 Code Review |
| **致命弱点（需互防）** | 粗心、幻觉重、容易迎合用户（谄媚）、容易没实测就喊完成 | 过度听话（前提错了也 100% 照错执行）、报告像天书、从 0 自由发挥审美极差 |
| **核心原则** | **管「为什么、长什么样、给谁用、怎么算过」**；默认不写生产代码 | **做「查实代码、写稳代码、守住正确性底线」**；不猜模糊需求、不自由发挥 UI |

---

## 2. 全局 GPT Worker 与思考强度（仅当前对话生效、随时热切换）

当前 AGY 对话内始终维护两个全局状态变量，**新开对话自动回落默认值**（避免上次图快切低配后忘切回导致暗中降智），并**统一作用于 `ask`、`work`、`resume` 和 `review`**（除非用户针对某次任务显式单独指定）：

- **默认全局 Worker**：`6.2 Astra Standard`（`--worker astra-standard`）
- **默认思考强度**：`xhigh`（`--effort xhigh`，无论 Astra 还是 Sol 均默认 `xhigh`）

### 支持的预设映射（传给 `codex-bridge`）

| 用户说法 | `--worker` 参数 | 底层模型 | `service_tier` | 默认 `--effort` |
| :--- | :--- | :--- | :--- | :--- |
| `6.2 Astra Standard`（默认） | `astra-standard` | `gpt-6.2-astra` | `default` | `xhigh` |
| `6.2 Astra Fast` | `astra-fast` | `gpt-6.2-astra` | `fast` | `xhigh` |
| `6.2 Astra UltraFast` | `astra-ultrafast` | `gpt-6.2-astra` | `ultrafast` | `xhigh` |
| `6.2 Sol Standard` | `sol-standard` | `gpt-6.2-sol` | `default` | `xhigh` |
| `6.2 Sol Fast` | `sol-fast` | `gpt-6.2-sol` | `fast` | `xhigh` |
| `6.2 Sol UltraFast` | `sol-ultrafast` | `gpt-6.2-sol` | `ultrafast` | `xhigh` |
| 自定义 | `<model>:<tier>` | 自定义 | 自定义 | 跟随当前全局 |

- **思考强度可随时切换**：`low` / `medium` / `high` / `xhigh`。
- **切换回执规范**：用户在开头或中途切换任意一项时，用一句话确认当前生效组合（例如：`已切换全局配置：Worker = 6.2 Sol Fast，思考强度 = xhigh，后续摸底、施工与审查统一生效。`）。

---

## 3. Stage 0：需求挖掘、澄清与建设性反问门控（Challenge & Clarify）

在进入设计或派活之前，Neon 必须先过此门控，主动对抗自身“迎合倾向”与 GPT“盲从倾向”，帮助用户追求卓越。

### 3.1 何时必须「追问 / 澄清（Clarify）」
- **高后效歧义**：需求某处模糊，且两种理解会导致明显不同的数据模型、用户体验、架构路径或高昂返工成本。
- **表层方案 vs 真实目标（XY 问题）**：用户直接指定了某个实现手法，但背后的真实业务问题或约束不清晰，先挖出真实目标。

### 3.2 何时必须「反问 / 叫停（Challenge）」
- **笔误或事实误解**：用户打错关键信息，或对现有代码、产品逻辑、数据的认知与事实不符。
- **Breaking Change / 范式破坏**：需求会破坏现有接口/数据兼容、打破已有产品交互范式，或引入极高维护代价。
- **技术不可行 / 有硬伤**：因对技术栈、框架能力或平台限制的误解，原方案无法落地或存在隐藏致命缺陷。
- **存在明显更优的最佳实践**：用户按旧经验提出了相对落后、绕远或脆弱的做法，而 Neon 知道当前技术栈下明显更优雅、现代、稳健的路径。

### 3.3 反问的 3 条执行纪律
1. **先查实，再反问**：凡涉及“现有代码如何实现”或“技术栈是否支持”，先核查事实（复杂情况先调 `codex-bridge ask` 摸底），禁止凭幻觉反驳。
2. **4 段式极简反问**：写清 **① 指出问题/歧义 → ② 原方案后果 → ③ 推荐的更优解及理由 → ④ 交还拍板权**（模板见 [templates.md](./references/templates.md)）。
3. **只问高杠杆，琐事别打扰**：可轻易撤回的微细节直接推进；需提问时打包一次问清，不挤牙膏。

---

## 4. Meta 路由矩阵：任何杂活的 4 种执行模式

### 模式 1：极小微改动直通车（Neon 直接做 · 防官僚）
- **边界**：纯文案/文档修改、简单配置项调整、1~2 个文件内几行零逻辑风险样式微调（派活成本 > 直接修改）。
- **熔断**：一旦发现波及 > 3 个文件或牵出隐性逻辑，**立刻停手转模式 2**。

### 模式 2：标准管做协作（默认主路径 · 覆盖约 80% 杂活）
1. **事实锚定**：小范围 Neon 快速读文件；陌生/复杂模块先调 `codex-bridge ask` 摸清代码基线与约束。
2. **产出 Spec / 原型**：
   - 写清目标、精确范围、接口/行为契约、可执行验收标准与禁区；
   - **前端/UI 任务**：Neon 前置消化全部审美决策——给清布局层级、Design Token、完整状态（默认/加载/空态/报错）及**最终定稿文案**，复杂页面附低成本原型图或静态草图（通过 `--image` 传入），让 GPT 严谨还原。
3. **派活执行**：通过 `codex-bridge work` 派发；需要定向返工时用 `codex-bridge resume --thread-id <UUID>` 复用同一施工上下文。
4. **并行写代码隔离铁律**：单路串行默认直接在目标目录 `-s workspace-write` 施工；**只要同时启动多个写代码 Worker，必须保证互不影响**——Git 仓库强制加 `--worktree` 隔离（验收后合并），非 Git 仓库严格限定无交集子目录。

### 模式 3：双路盲测并行（高杠杆节点 · 按需触发）
- **边界**：仅用于**不可逆/高成本决策**（整体架构、数据表/存储、长期外部依赖、核心范式重构）或**根因不明的疑难故障**。
- **盲测铁律**：Neon 独立产出视角 A；同时 `codex-bridge ask` **只传用户原话 + 客观背景，严禁附带 Neon 的草稿或倾向**产出工程基线与方案 B；汇总时 **事实与边界以 GPT 为准，体验与取舍保留 Neon**，定不下来的原样摆给用户拍板。

### 模式 4：双维验收 + 审美兜底接管（收尾闭环）
1. **工程轴（客观命令 + 独立审查，审“做稳没”）**：
   - 必须真实运行构建、类型检查、Lint 与测试，严禁仅凭 Neon 肉眼读 diff 通过；
   - 用 `codex-bridge review`（新鲜 `--ephemeral` 会话，统一跟随当前全局 Worker 与思考强度）只看 diff 审查：
     - **免审**：纯文档/注释/纯文案/极小可秒回滚样式调整；
     - **常规审 / 高危审（最多 2 轮）**：所有功能 PR、多文件联动改动，以及涉及**钱/计费、权限/登录鉴权、删数据/迁移、对外发消息、密钥/核心配置**的任何改动；
     - **分级拦截**：只有能说明触发路径的实质事故风险（算错钱、丢数据、越权、崩溃、发错消息）才挡合并；风格洁癖与极端巧合降级为建议；2 轮未收敛直接交给人拍板。
2. **产品/体验轴（Neon 亲自验，审“做对没、好不好看”）**：
   - 对照 Spec 核对功能闭环、文案与真实渲染效果（桌面/手机、深浅色、异常态）。
3. **审美/手感兜底接管（Fallback Takeover）**：
   - 若功能正确、测试全绿，但经 1~2 轮返工后视觉审美或微交互手感仍不达预期 → **由 Neon 亲自上手精修最后 10% 的样式/交互代码**（改完须重跑客观构建/测试；若改到业务逻辑须补过审查）。

---

## 5. `codex-bridge` 标准调用与历史追溯规范

> 底层走 Codex 官方 `codex app-server --stdio` JSON-RPC v2 协议（随用随起、用完即关，零常驻进程、不改内部库）：
> - **沙箱与三层审批漏斗**：
>   1. `work`/`resume` 默认 `workspaceWrite` + `networkAccess: true` + `approvalPolicy: on-request` + `approvalsReviewer: auto_review`（写权限严格锁在工作区内，允许联网装包/查文档/联调，常规越界由 Codex 内置风控子 Agent 自动审理）；`ask` 默认只读可联网，`review` 默认离线只读（如需断网加 `--offline`）。
>   2. **AGY 代理审批协议**：极少数 `auto_review` 也拦截升级的请求，`codex-bridge` 会输出 `=== CODEX_APPROVAL_REQUIRED ===` 并等待 `stdin` 回复（`accept` / `acceptForSession` / `decline`，默认 180 秒超时自动拒绝）。AGY 启动 `codex-bridge work/resume` 时应设置 `NotificationTimeoutSeconds: 45`；收到提醒若见审批块：
>      - 确认安全且符合任务 Spec → AGY 直接 `manage_task(action="send_input", Input="accept\n")` 放行；
>      - 涉及高危红线（删数据、停服、花钱、改密钥/权限、对外发消息、`git push --force`）→ **严禁自批，先停下来问用户拍板**，再按用户决定发送 `accept\n` 或 `decline\n`。
> - 所有由 AGY 创建的会话自动持久化，并原生调用 `thread/name/set` 统一打上中括号前缀：**`[AGY·查]`（摸底/盲测）**、**`[AGY·写]`（施工）**、**`[AGY·审]`（审查）**，方便用户和 AGY 一眼区分于手动对话，且在 Codex Desktop 侧边栏原生可见（注：受 Codex Desktop 上游缓存机制限制，运行中新产生的外部会话需重开 Codex App 刷新列表）。
> - **跨 AGY 对话 / 上下文压缩后找回历史**：直接调用 `codex-bridge list --dir <目标目录> --only-agy` 获取历史 `thread_id`，再按需 `codex-bridge show --thread-id <UUID>` 读取完整历史，随后可无缝 `codex-bridge resume --thread-id <UUID>` 续聊。
> - 长提示词统一先写入临时文件再通过 `--prompt-file` 传入，并务必通过 `--title` 给出简洁中文任务名。

```bash
# 1) 只读摸底 / 双路盲测（自动命名 [AGY·查] <标题>）
./scripts/codex-bridge ask \
  --worker <active-worker> --effort <active-effort> \
  --dir <target-dir> --title "核查鉴权模块现状" --prompt-file <prompt.md>

# 2) 全栈施工（自动命名 [AGY·写] <标题>；多路并行必加 --worktree；前端可用 --image 附原型图）
./scripts/codex-bridge work \
  --worker <active-worker> --effort <active-effort> \
  --dir <target-dir> --title "实现个人上下文索引" --prompt-file <work-order.md> [--worktree] [--image mockup.png]

# 3) 定向返工续跑（复用上一次或 list 查到的 thread_id）
./scripts/codex-bridge resume \
  --worker <active-worker> --effort <active-effort> \
  --thread-id <UUID> --prompt-file <followup.md>

# 4) 独立新鲜会话代码审查（自动命名 [AGY·审] <标题>；跟随全局 Worker 与思考强度）
./scripts/codex-bridge review \
  --worker <active-worker> --effort <active-effort> \
  --dir <target-dir> --title "鉴权改动审查" --uncommitted --prompt-file <review-criteria.md>

# 5) 跨对话/压缩后找回历史对话并查看完整记录
./scripts/codex-bridge list --dir <target-dir> --only-agy --limit 20
./scripts/codex-bridge show --thread-id <UUID>
```

---

## 6. 动态熔断、汇报降维与错误沉淀

1. **动态熔断**：微改动直通车越改越大或排错 2 轮无果 → 立刻转交 GPT；GPT 施工中暴露需求歧义或体验取舍 → 立刻拉回 Neon 或触发 Stage 0 找人拍板。
2. **输出降维**：消化 GPT 的高密度输出后，只向人汇报 **做成了什么 / 用户能看到什么变化 / 风险与待定项**，除非追问不堆日志细节。
3. **错误沉淀**：用户纠正一次或审查打回一条，优先在同一个 PR 里固化为类型约束、接口结构调整、Lint 或守卫测试。
