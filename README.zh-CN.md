# neon-gpt-orchestrator

[English](./README.md) | **简体中文**

一套面向 **Google Antigravity（Gemini 4 Neon）× OpenAI Codex（GPT-6.2 Astra / Sol）** 的 **「管做分离」多模型协同 Skill**。

当手头没有 Claude、只有 Gemini 4 Neon 和 GPT（Codex）时，本 Skill 将 **Gemini 4 Neon** 的管理/产品/审美/沟通优势与 **GPT（Codex）** 的严谨工程执行/事实核查/代码审查优势彻底解耦，通过官方 `codex app-server --stdio` 协议实现零黑魔法、可追溯、可并发、可动态切换模型的协作闭环。

---

## 核心设计

1. **彻底的「管做分离（Manager / Executor）」与人味沟通**
   - **Gemini 4 Neon（Manager / 产品与设计总监 / 验收官 / 翻译官）**：负责需求挖掘与反问、产出无歧义 Spec、定稿文案、视觉规范/低成本原型、验收标准、产品与视觉体验验收；**严格坚持说人话、有人味的表达风格，消化完 GPT 的硬核报告后彻底洗掉“GPT 腔”和黑话再向人汇报**。默认不写生产代码（仅保留「极小微改动直通车」与「1~2 轮调不好看时的审美兜底接管」两道出口）。
   - **GPT / Codex（Universal Executor / 事实官 / 审计门神）**：负责代码库基线摸底、全栈代码实现（前端 + 后端 + 重构 + 排错 + 测试）、浏览器/联网操作、以及独立新建会话的工程级 Code Review。
2. **Stage 0 建设性反问门控（反谄媚 + 追求卓越）**
   - 遇到高后效歧义、笔误/事实误解、Breaking Change、技术硬伤或存在明显更优最佳实践时，**先查实事实**，再以 4 段式结构追问/反问（指出点 → 讲清后果 → 给更优解 → 交还拍板权）。
3. **全局 GPT Worker 与思考强度热切换（仅当前对话生效）**
   - 默认 Worker 为 `6.2 Astra Standard`，Astra 和 Sol 的默认思考强度均为 `xhigh`。
   - 可随时切换 `6.2 Astra Standard`、`6.2 Astra Fast`、`6.2 Sol Standard`、`6.2 Sol Fast` 或 `6.2 Sol UltraFast`（仅 Sol 支持 `ultrafast`），思考强度支持 `low` / `medium` / `high` / `xhigh` / `max` / `ultra`。配置适用于 `ask`、`work` 和 `review` 新建的线程，审查时同步设置 `review_model`。新开 AGY 对话时恢复默认值。直接调用脚本时，可用 `CODEX_BRIDGE_WORKER` 和 `CODEX_BRIDGE_EFFORT` 设置新线程的默认值。
4. **纯官方 `codex app-server --stdio` 协议（零黑魔法、零常驻进程）**
   - 短命子进程随用随起、用完即关，天然支持并发（多路并行写代码通过 `--worktree` 隔离在 `~/.cache/agy-worktrees/` 独立目录，不与 `/tmp` 串写）；
   - 线程持久化时记录 `source=vscode`。脚本在 `thread/start` 中发送 `threadSource="user"`，供用量分析归类为 `user`，再调用 `thread/name/set` 为摸底、施工、审查线程分别添加 `[AGY·查]`、`[AGY·写]`、`[AGY·审]` 前缀。外部线程可能延迟出现在侧边栏，刷新列表或重开 Codex App 后可见。
   - 通过 `codex-bridge list --only-agy`（支持自动翻页及关联 worktree 匹配）与 `show --full` / `show --json`，即便换新 AGY 对话或压缩上下文也能完整找回历史 `thread_id` 与操作证据并无缝 `resume`。
5. **沙箱与审批策略**
   - `work` 默认使用 `workspaceWrite`、`networkAccess: true`、`approvalPolicy: on-request` 和 `approvalsReviewer: auto_review`。Codex 内置 Guardian 裁决审批请求，被拒后由 Codex 汇报原因，交 Neon 评估或请示用户。服务端默认允许写入工作目录，仅从仓库子目录运行 `work --worktree` 时才将隔离 worktree 的根目录加入 `writableRoots`。需要断网时加 `--offline`。
   - `resume` 默认继承原线程的模型、服务档位、思考强度、工作目录与权限（含沙箱、联网和审批设置），忽略上述两个环境变量。显式传 `--worker` 才切换模型和档位，显式传 `--effort` 才切换思考强度。用 `--sandbox` 切换沙箱时，默认沿用原线程的联网设置，建议显式传 `--online` 或 `--offline` 表明本轮是否需要联网。
   - 如需将普通越界审批直接交给 AGY 实时代理审理，可显式传入 `--approvals-reviewer user`（带单调时钟超时与严格 `<request_id>` 校验，防止管道粘包或错批）。

---

## 前置要求

- **Google Antigravity（AGY）**（使用 Gemini 4 Neon 等模型）
- **Codex CLI**（建议 `>= 0.172.0`，支持 `codex app-server --stdio`）并已完成 `codex login`
- **Python 3**（仅使用标准库，零第三方依赖）

---

## 一键安装

推荐直接装进 Antigravity 全局 Skills 目录（`~/.gemini/config/skills/`）。本 Skill 在 frontmatter 中配置了 `disable-model-invocation: true`，采用**严格仅手动激活**策略——哪怕你在普通对话里提到了 GPT、Codex 或代码审查，也绝不会自动加载介入；只有当你显式输入 **`/<skill-name>`** 时才会激活。

### 方式 1：Clone 后一键软链安装（推荐，后续 `git pull` 即刻更新）

```bash
git clone https://github.com/DDCHlsq/neon-gpt-orchestrator.git ~/AgentProjects/neon-gpt-orchestrator
cd ~/AgentProjects/neon-gpt-orchestrator
./install.sh
```

想用更短的斜杠命令名（例如 `/codex`，仅支持小写单段 kebab-case）：

```bash
./install.sh --name codex
```

*(注：自定义短名时 `scripts/` 和 `references/` 仍软链随 `git pull` 更新；更新 `SKILL.md` 后重新执行一次 `./install.sh --name codex` 即可刷新。)*

### 方式 2：直接 Clone 到全局 Skills 目录（极简一行）

```bash
git clone https://github.com/DDCHlsq/neon-gpt-orchestrator.git ~/.gemini/config/skills/neon-gpt-orchestrator
```

*(采用方式 2 时已直接就位，无需再运行 `./install.sh`。)*

### 安装选项与卸载

```bash
./install.sh --copy                                   # 复制文件而非软链
./install.sh --target ./.agents/skills                # 仅安装到当前项目
./install.sh --uninstall                              # 卸载默认全局安装
./install.sh --name codex --uninstall                 # 卸载自定义短名安装
./install.sh --target ./.agents/skills --uninstall    # 卸载项目级安装
```

*(可选：如果你希望所有对话常驻自动遵循这套协作总则，可参考 [GEMINI.optional.md](./references/GEMINI.optional.md) 按需合并进 `~/.gemini/config/GEMINI.md`。)*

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

以下示例中 `BRIDGE` 为本 Skill 目录下的 `scripts/codex-bridge` 绝对路径（例如 `~/.gemini/config/skills/neon-gpt-orchestrator/scripts/codex-bridge`）：

```bash
# 只读摸底 / 双路盲测（自动命名 [AGY·查] ...）
"$BRIDGE" ask --worker astra-standard --effort xhigh --dir /path/to/project --title "摸底鉴权模块" --prompt-file /tmp/task.md

# 工作区施工（自动命名 [AGY·写] ...）
"$BRIDGE" work --worker astra-standard --effort xhigh --dir /path/to/project --title "实现设置页" --prompt-file /tmp/spec.md

# 多路并行隔离施工 + 前端附原型图（每个并行 worker 使用独立 --out）
"$BRIDGE" work --worker astra-standard --effort xhigh --dir /path/to/project --worktree --image /tmp/mockup.png --title "实现设置页UI" --prompt-file /tmp/ui-spec.md --out /tmp/ui.md

# 续跑已有线程（默认继承原线程的模型、服务档位、思考强度、目录、沙箱、联网与审批设置）
"$BRIDGE" resume --thread-id <UUID> --prompt-file /tmp/followup.md

# 原生独立审查（自动命名 [AGY·审] ...；需门禁退出码可加 --fail-on-block）
"$BRIDGE" review --dir /path/to/project --title "设置页审查" --uncommitted

# 带自定义验收准则的基线审查（自动解析 merge-base SHA）
"$BRIDGE" review --dir /path/to/project --title "分支合并审查" --base main --prompt-file /tmp/review.md --fail-on-block

# 跨对话/压缩后找回全部 [AGY] 历史线程并读取完整记录
"$BRIDGE" list --dir /path/to/project --only-agy --limit 20
"$BRIDGE" show --thread-id <UUID> --full
"$BRIDGE" archive --thread-id <UUID>
```

---

## 目录结构

```text
neon-gpt-orchestrator/
├── README.md                      # English overview & one-click installation guide
├── README.zh-CN.md                # 简体中文说明文档与一键安装指南
├── LICENSE                        # MIT 开源协议
├── install.sh                     # 安全一键安装 / 卸载脚本（含归属校验、软链与自定义短名）
├── SKILL.md                       # Antigravity Skill 主体（严格手动触发、Meta 路由与协议规范）
├── scripts/
│   └── codex-bridge               # 官方 codex app-server --stdio JSON-RPC v2 统一桥接脚本
└── references/
    ├── templates.md               # 反问 / 派活单 / 双路盲测 / 审查模板
    └── GEMINI.optional.md         # 可选的常驻规则模板（手动 `/` 触发模式无需使用）
```

---

## License

[MIT](./LICENSE) © 2026 DDCHlsq
