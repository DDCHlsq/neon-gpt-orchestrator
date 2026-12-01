# neon-gpt-orchestrator

**English** | [简体中文](./README.zh-CN.md)

A **Manager / Executor multi-model orchestration Skill** for **Google Antigravity (Gemini 4 Neon)** × **OpenAI Codex (GPT-6.2 Astra / Sol)**.

Designed for workflows where you don't have Claude and work with **Gemini 4 Neon** and **GPT (Codex)**: Neon stays in charge of human communication, requirement discovery, constructive pushback, product/UX specs, visual prototypes, and acceptance, while Codex handles codebase grounding, full-stack code execution, browser/network work, and independent code reviews — all through Codex's official `codex app-server --stdio` protocol with zero database hacks and zero background daemons.

---

## Key Features

1. **Clean Manager / Executor Separation — with Human-Friendly Tone**
   - **Gemini 4 Neon (Manager / Design Lead / QA / Translator)**: Clarifies ambiguous requirements, pushes back on misconceptions, produces clear specs, finalized copy, visual guidelines or low-cost prototypes, acceptance criteria, and verifies UX/visual quality. Always keeps a natural, human voice — strips out GPT's dense jargon before reporting back to you. Does not write production code by default (only two narrow exceptions: tiny micro-edits and aesthetic/UX fallback polish after 1–2 unsuccessful revision rounds).
   - **GPT / Codex (Universal Executor / Fact-Checker / Auditor)**: Ground-truth codebase inspection, full-stack implementation (frontend, backend, refactors, debugging, tests), browser/web tasks, and fresh-session independent code reviews.
2. **Stage 0: Challenge & Clarify Gate**
   - Actively resists blind agreement: when facing high-consequence ambiguity, typos/misconceptions, breaking changes, technical dead ends, or clearly outdated practices, Neon verifies the facts first and pushes back with a concise 4-part prompt (issue → consequence → better path → your call).
3. **Session-Scoped Hot Switching for Global GPT Worker & Reasoning Effort**
   - Defaults: **Worker = `6.2 Astra Standard`**, **Reasoning Effort = `xhigh`** (default `xhigh` for both Astra and Sol).
   - Switch anytime at the start or mid-conversation: `6.2 Astra Standard`, `6.2 Astra Fast`, `6.2 Sol Standard`, `6.2 Sol Fast`, `6.2 Sol UltraFast` (note: Astra does not support `ultrafast`), with effort levels `low` / `medium` / `high` / `xhigh` / `max` / `ultra`. The settings apply to new `ask`, `work`, and `review` threads and reset for each new AGY conversation. Reviews also set `review_model` to the selected model. For direct CLI calls, `CODEX_BRIDGE_WORKER` and `CODEX_BRIDGE_EFFORT` set new-thread defaults.
4. **Official `codex app-server --stdio` Protocol (No Hacks, No Daemon)**
   - Spawns short-lived stdio subprocesses per call and exits cleanly when done, supporting safe parallel runs (parallel write workers isolate cleanly in `~/.cache/agy-worktrees/`, outside `/tmp`).
   - Threads persist with `source=vscode`. On `thread/start`, the bridge sends `threadSource="user"` for usage reporting. It then calls `thread/name/set` to add the prefix `[AGY·查]` (ask), `[AGY·写]` (work), or `[AGY·审]` (review). External threads can take time to appear in the sidebar. Refresh the list or reopen the Codex App to see them.
   - Survives new AGY conversations and context compaction: recover any past thread with `codex-bridge list --only-agy` (paginated, includes linked worktrees) and `show --full` / `show --json`, then `resume` seamlessly.
5. **Sandboxed Execution & Approval Controls**
   - `work` defaults to `workspaceWrite` with `networkAccess: true`, `approvalPolicy: on-request`, and `approvalsReviewer: auto_review`. Codex's Guardian reviews approval requests and reports denials for Neon or you to decide. The server grants write access to the working directory by default. Only `work --worktree` from a repository subdirectory adds the isolated worktree root to `writableRoots`. Use `--offline` to disable network access.
   - `resume` inherits the thread's model, service tier, reasoning effort, working directory, and permissions (including sandbox, network, and approval settings). It ignores both new-thread environment defaults. Pass `--worker` to change the model and tier, or `--effort` to change reasoning effort. Changing `--sandbox` preserves the thread's network setting by default. When switching sandboxes, we recommend passing `--online` or `--offline` to make the intended network access explicit.
   - Need AGY to review standard approval prompts live? Pass `--approvals-reviewer user` (enforces monotonic deadlines and strict `<request_id>` matching so late replies can never approve a later request).

---

## Prerequisites

- **Google Antigravity (AGY)** (using Gemini 4 Neon or similar models)
- **Codex CLI** (`>= 0.172.0` recommended, with `codex app-server --stdio` support) signed in via `codex login`
- **Python 3** (standard library only, zero third-party dependencies)

---

## One-Click Installation

Install into Antigravity's global skills directory (`~/.gemini/config/skills/`). This skill sets `disable-model-invocation: true` in its frontmatter — **strictly manual-only**. It will never auto-activate during normal chats (even if you mention GPT, Codex, or code review); it only turns on when you explicitly invoke **`/<skill-name>`**.

### Option 1: Clone + One-Click Symlink Install (Recommended)

Updates automatically on `git pull`:

```bash
git clone https://github.com/DDCHlsq/neon-gpt-orchestrator.git ~/AgentProjects/neon-gpt-orchestrator
cd ~/AgentProjects/neon-gpt-orchestrator
./install.sh
```

Want a shorter slash command (e.g. `/codex`; lowercase single-segment kebab-case only):

```bash
./install.sh --name codex
```

*(Note: with a custom `--name`, `scripts/` and `references/` remain symlinked to the repo; after pulling changes to `SKILL.md`, re-run `./install.sh --name codex` to refresh it.)*

### Option 2: Direct One-Line Clone into Global Skills

```bash
git clone https://github.com/DDCHlsq/neon-gpt-orchestrator.git ~/.gemini/config/skills/neon-gpt-orchestrator
```

*(With Option 2, the skill is already in place — no need to run `./install.sh`.)*

### Install Options & Uninstall

```bash
./install.sh --copy                                   # Copy files instead of symlinking
./install.sh --target ./.agents/skills                # Install into the current project only
./install.sh --uninstall                              # Uninstall default global install
./install.sh --name codex --uninstall                 # Uninstall custom-named global install
./install.sh --target ./.agents/skills --uninstall    # Uninstall project-level install
```

*(Optional: if you prefer always-on global rules instead of manual `/` activation, see [references/GEMINI.optional.md](./references/GEMINI.optional.md).)*

---

## Usage

### 1. Activate in Any Antigravity Chat

```text
/neon-gpt-orchestrator Help me design and build the user settings page — inspect the codebase first.
```

Specify a different Worker or reasoning effort right away:

```text
/neon-gpt-orchestrator Use 6.2 Sol Fast with high reasoning effort and help me debug the login timeout.
```

Switch anytime mid-conversation:

```text
Switch the global GPT Worker to 6.2 Astra Standard with xhigh reasoning effort.
```

### 2. `codex-bridge` CLI Quick Reference

Here `BRIDGE` points to `scripts/codex-bridge` inside your installed skill directory (for example, `~/.gemini/config/skills/neon-gpt-orchestrator/scripts/codex-bridge`):

```bash
# Read-only codebase grounding / blind dual-track analysis ([AGY·查])
"$BRIDGE" ask --worker astra-standard --effort xhigh --dir /path/to/project --title "Inspect auth flow" --prompt-file /tmp/task.md

# Workspace-write execution ([AGY·写])
"$BRIDGE" work --worker astra-standard --effort xhigh --dir /path/to/project --title "Build settings page" --prompt-file /tmp/spec.md

# Parallel isolated worktree + UI mockup image attachment (use a distinct --out per worker)
"$BRIDGE" work --worker astra-standard --effort xhigh --dir /path/to/project --worktree --image /tmp/mockup.png --title "Build settings UI" --prompt-file /tmp/ui-spec.md --out /tmp/ui.md

# Resume with the original model, service tier, reasoning effort, cwd, sandbox, network, and approvals
"$BRIDGE" resume --thread-id <UUID> --prompt-file /tmp/followup.md

# Native independent code review ([AGY·审]; add --fail-on-block to exit 2 on BLOCK)
"$BRIDGE" review --dir /path/to/project --title "Settings review" --uncommitted

# Branch review with custom acceptance criteria (resolves merge-base SHA automatically)
"$BRIDGE" review --dir /path/to/project --title "Branch review" --base main --prompt-file /tmp/review.md --fail-on-block

# Recover past [AGY] threads across conversations or context compaction
"$BRIDGE" list --dir /path/to/project --only-agy --limit 20
"$BRIDGE" show --thread-id <UUID> --full
"$BRIDGE" archive --thread-id <UUID>
```

---

## Repository Layout

```text
neon-gpt-orchestrator/
├── README.md                      # English overview & one-click installation guide
├── README.zh-CN.md                # 简体中文说明文档与一键安装指南
├── LICENSE                        # MIT License
├── install.sh                     # Safe one-click installer / uninstaller (ownership-checked)
├── SKILL.md                       # Antigravity Skill specification (manual-only)
├── scripts/
│   └── codex-bridge               # Official codex app-server --stdio JSON-RPC v2 bridge
└── references/
    ├── templates.md               # Pushback / work-order / dual-track / review templates
    └── GEMINI.optional.md         # Optional always-on rule template (not needed for `/` mode)
```

---

## License

[MIT](./LICENSE) © 2026 DDCHlsq
