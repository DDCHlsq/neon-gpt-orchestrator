# neon-gpt-orchestrator

一套面向 **Google Antigravity（Gemini 4 Neon）× OpenAI Codex（GPT-6.2 Astra / Sol）** 的**「管做分离」多模型协同 Skill**。

当手头没有 Claude、只有 Gemini 4 Neon 和 GPT（Codex）时，本 Skill 将 **Gemini 4 Neon** 的管理/产品/审美/沟通优势与 **GPT（Codex）** 的严谨工程执行/事实核查/代码审查优势彻底解耦，通过官方 `codex app-server --stdio` 协议实现零黑魔法、可追溯、可并发、可动态切换模型的协作闭环。

---

## 核心设计

1. **彻底的「管做分离（Manager / Executor）」**
   - **Gemini 4 Neon（Manager / 产品与设计总监 / 验收官 / 翻译官）**：负责需求挖掘与反问、产出无歧义 Spec、定稿文案、视觉规范/低成本原型、验收标准、产品与视觉体验验收、以及向人降维汇报。默认不写生产代码（仅保留「极小微改动直通车」与「1~2 轮调不好看时的审美兜底接管」两道出口）。
   - **GPT / Codex（Universal Executor / 事实官 / 审计门神）**：负责代码库基线摸底、全栈代码实现（前端 + 后端 + 重构 + 排错 + 测试）、浏览器/联网操作、以及新鲜会话独立 Code Review。
2. **Stage 0 建设性反问门控（反谄媚 + 追求卓越）**
   - 遇到高后效歧义、笔误/事实误解、Breaking Change、技术硬伤或存在明显更优最佳实践时，**先查实事实**，再以 4 段式结构追问/反问（指出点 → 讲清后果 → 给更优解 → 交还拍板权）。
3. **全局 GPT Worker 与思考强度热切换（仅当前对话生效）**
   - 默认：**Worker = `6.2 Astra Standard`**、**思考强度 = `xhigh`**（无论 Astra 还是 Sol 均默认 `xhigh`）；
   - 支持开头或中途随时切换（如 `6.2 Astra Fast`、`6.2 Sol Fast`、`6.2 Sol UltraFast` + `low`/`medium`/`high`/`xhigh`），摸底、施工、续跑、审查统一跟随当前配置，新对话自动回落默认值防降智。
4. **纯官方 `codex app-server --stdio` 协议（零黑魔法、零常驻进程）**
   - 短命子进程随用随起、用完即关，天然支持并发（多路并行写代码自动 `--worktree` 隔离）；
   - 原生写入 `source=vscode` 并调用 `thread/name/set` 自动打上中括号前缀：**`[AGY·查]` / `[AGY·写]` / `[AGY·审]`**，在 Codex Desktop 侧边栏原生可辨识（注：受 Codex Desktop 上游缓存机制限制，运行中新产生的外部会话需重开 App 刷新列表）；
   - 通过 `codex-bridge list --only-agy` 与 `show`，即便换新 AGY 对话或压缩上下文也能完整找回历史 `thread_id` 并无缝 `resume`。
5. **三层安全审批漏斗**
   - `work`/`resume` 默认 `workspaceWrite` + `networkAccess: true`（文件写权限严格锁在工作区内，允许联网装包/查文档/联调）+ `approvalPolicy: on-request` + `approvalsReviewer: auto_review`；
   - 极少数 `auto_review` 也拦截升级的请求会通过 `CODEX_APPROVAL_REQUIRED` 实时交给 AGY 审理（安全常规项由 AGY 直接 `accept`，高危红线转问人类拍板）。

---

## 前置要求

- **Google Antigravity（AGY）**（使用 Gemini 4 Neon 等模型）
- **Codex CLI**（建议 `>= 0.172.0`，支持 `codex app-server --stdio`）并已完成 `codex login`
- **Python 3**（仅使用标准库，零第三方依赖）

---

## 一键安装

推荐直接装进 Antigravity 全局 Skills 目录（`~/.gemini/config/skills/`）。本 Skill 采用**严格仅手动激活**策略——哪怕你在普通对话里提到了 GPT、Codex 或代码审查，也绝不会自动加载介入；只有当你显式输入 **`/<skill-name>`**（或直接点名启用本 Skill）时才会激活。

### 方式 1：Clone 后一键软链安装（推荐，后续 `git pull` 即刻更新）

```bash
git clone https://github.com/DDCHlsq/neon-gpt-orchestrator.git ~/AgentProjects/neon-gpt-orchestrator
cd ~/AgentProjects/neon-gpt-orchestrator
./install.sh
```

想用更短的斜杠命令名（例如 `/codex`）：

```bash
./install.sh --name codex
```

### 方式 2：直接 Clone 到全局 Skills 目录（极简一行）

```bash
git clone https://github.com/DDCHlsq/neon-gpt-orchestrator.git ~/.gemini/config/skills/neon-gpt-orchestrator
```

### 安装选项与卸载

```bash
./install.sh --copy                          # 复制文件而非软链
./install.sh --target ./.agents/skills       # 仅安装到当前项目
./install.sh --uninstall                     # 卸载默认安装
./install.sh --name codex --uninstall        # 卸载自定义短名安装
```

*(可选：如果你希望所有对话常驻自动遵循这套协作总则，可参考 [GEMINI.optional.md](./references/GEMINI.optional.md) 合并进 `~/.gemini/config/GEMINI.md`。)*

---

## 日常使用方式

### 1. 在 Antigravity 对话中激活
在任意项目的聊天输入框中输入：

```text
/neon-gpt-orchestrator 帮我设计并实现用户设置页，先摸清现有代码结构
```

或同时指定本次对话的全局 Worker 与思考强度：

```text
/neon-gpt-orchestrator 这次用 6.2 Sol Fast，思考强度 high，帮我排查登录超时的问题
```

对话中途也可以随时切换：

```text
把全局 GPT Worker 切成 6.2 Astra Standard，思考强度 xhigh
```

### 2. `codex-bridge` 命令行速查

```bash
# 只读摸底 / 双路盲测（自动命名 [AGY·查] ...）
./scripts/codex-bridge ask --worker astra-standard --effort xhigh --dir . --title "摸底鉴权模块" --prompt-file task.md

# 工作区施工（自动命名 [AGY·写] ...；多路并行加 --worktree；前端可附 --image 原型图）
./scripts/codex-bridge work --worker astra-standard --effort xhigh --dir . --title "实现设置页" --prompt-file spec.md [--worktree] [--image mockup.png]

# 续跑已有线程
./scripts/codex-bridge resume --thread-id <UUID> --prompt-file followup.md

# 新鲜会话独立审查（自动命名 [AGY·审] ...）
./scripts/codex-bridge review --dir . --title "设置页审查" --uncommitted --prompt-file review.md

# 跨对话/压缩后找回全部 [AGY] 历史线程并读取内容
./scripts/codex-bridge list --dir . --only-agy --limit 20
./scripts/codex-bridge show --thread-id <UUID>
./scripts/codex-bridge archive --thread-id <UUID>
```

---

## 目录结构

```text
neon-gpt-orchestrator/
├── README.md                      # 说明文档与一键安装指南
├── install.sh                     # 一键安装 / 卸载脚本（支持软链与自定义斜杠短名）
├── SKILL.md                       # Antigravity Skill 主体（Meta 路由、反问门控与协议规范）
├── scripts/
│   └── codex-bridge               # 官方 codex app-server --stdio JSON-RPC v2 统一桥接脚本
└── references/
    ├── templates.md               # 反问 / 派活单 / 双路盲测 / 审查模板
    └── GEMINI.optional.md         # 可选的常驻规则模板（手动 `/` 触发模式无需使用）
```
