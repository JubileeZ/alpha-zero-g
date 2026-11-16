# Alpha-Zero-G v4 — Design Specification

**Canonical spec.** If any other doc disagrees with this file, this file wins.

**Audience:** AI agents and humans maintaining or extending Alpha-Zero-G. Read with [`ROADMAP.md`](../ROADMAP.md) and [`current-state.md`](agents/current-state.md).

---

## 1. What Alpha-Zero-G is

Alpha-Zero-G is an **outer agent harness** installer and template system. It does **not** replace IDE/CLI agent loops (Antigravity `agy`, Cursor, ChatGPT/Codex). It ships **repo + global configuration** so solo developers and small teams produce reliable agent output across **Windows** (Git Bash / WSL2), **macOS**, and **Linux** (including **CachyOS** / Arch), using **Antigravity, Cursor, and/or ChatGPT/Codex**.

| Layer | Owner | Alpha-Zero-G provides |
|-------|--------|---------------------|
| Inner harness | IDE / CLI vendor | Nothing — use built-in tools, indexing, models |
| Outer harness | Alpha-Zero-G | Always-on principles, deterministic hooks (IDE + Git `pre-commit`), curated skills sync, work-state memory, verification gates |

**Product shape:** `templates/` is the single source of truth. Users get harness files via:

- **Greenfield:** `git clone` + `azg setup` + `azg new my-app`
- **Brownfield:** `azg apply` into an existing repo

Both paths consume `templates/project/`.

---

## 2. Target users & constraints

| Constraint | Decision |
|------------|----------|
| Token budget | Compact always-on global rules (~31 lines Principles Treatment v2) + thin project `AGENTS.md` managed block; on-demand skills; `gh` CLI over MCP by default |
| Multi-device | Git-synced project harness; global machine UX via `azg setup` + version drift warnings |
| Multi-IDE / CLI | `AGENTS.md` cross-tool truth; `.agents/` Antigravity home; `.cursor/rules/` and `.cursor/hooks/` thin Cursor adapters; `~/.codex/AGENTS.md`, `~/.codex/skills/`, and `.git/hooks/pre-commit` for ChatGPT/Codex; 1:1:1 skill parity |
| No GitHub required for work state | Filesystem layers (`ROADMAP.md`, `docs/agents/current-state.md`, opt-in Work Packets) always work; GitHub is default **adapter** only |

---

## 3. Distribution & onboarding

```bash
git clone <alpha-zero-g-repo>
cd alpha-zero-g
./azg setup                             # once per machine (global)
./azg new my-app --tracker github       # greenfield
cd my-app
bash tests/verify.sh                    # portable delivery gate
```

Brownfield (instead of `azg new`):

```bash
cd existing-repo && azg apply --tracker github
```

- `azg setup` **fails fast** if prerequisites (`jq`) are missing; does **not** hide setup inside `new`.
- `azg apply` **is** the upgrade path for project harness files (`--dry-run` supported).
- Merge contract:
  - Project `AGENTS.md`: `<!-- AZG:MANAGED:START -->` / `<!-- AZG:MANAGED:END -->` (never clobber user prose outside markers).
  - Global `AGENTS.md`: `<!-- AZG:AGENT-INSTRUCTIONS:START -->` / `<!-- AZG:AGENT-INSTRUCTIONS:END -->` (and strips retired `PONYTAIL:MANAGED` blocks).

---

## 4. Global vs project split

| Global (`azg setup`) | Project (git repo) |
|----------------------|--------------------|
| `~/.gemini/config/AGENTS.md` + `~/.codex/AGENTS.md` (Principles Treatment v2 + cleanup + telegraphic) | Project `AGENTS.md` managed block (`azg-harness-version` stamped) |
| `~/.cursor/rules/azg-agent-instructions.mdc` (rendered from global `AGENTS.md` block) | `.agents/hooks.json` + `.agents/hooks/*.sh` |
| Active vendored + `azg-domain-*` skills → `~/.gemini/config/skills/`, `~/.cursor/skills/`, & `~/.codex/skills/` | `.cursor/rules/*.mdc` + `.cursor/hooks.json` + `.cursor/hooks/*` + `.git/hooks/pre-commit` |
| `${AZG_GLOBAL_DIR}/azg-skills.json`, `azg-ownership.json`, `statusline.sh`, `settings.json`, `version` | `docs/agents/*` work-state & adapters, `ROADMAP.md`, opt-in `.agents/work-packets/` |
| `~/.gemini/config/mcp_config.json` stub (`gh` default; commented read-only GitHub MCP) | `tests/verify.sh` + `tests/test-harness.sh` |

**Never** put team-critical rules only in `~/.cursor/` — other devs and cloud agents cannot see them.

---

## 5. Day-0 project template (harness-only)

No app code, no stack wizard in v4+. Template ships **agent infrastructure only**:

```
AGENTS.md                    # user zone + slim AZG:MANAGED block (version stamped)
ROADMAP.md                   # phase checklist scaffold
docs/agents/
  current-state.md           # reality snapshot
  progress.md                # work-state update & compaction guide
  issue-tracker.md           # GitHub default (pre-seeded)
  triage-labels.md
  domain.md
  CONTEXT.md.tmpl            # reference only — copied to CONTEXT.md lazily when needed
.agents/
  hooks.json
  hooks/
    block-destructive-ops.sh
    commit-gate.sh             # git commit: verify.sh + work-packets safety + cleanup
    commit-scan.sh
  skills/
    progress-updates/
  work-packet.md.tmpl          # opt-in template for .agents/work-packets/<slug>.md
.cursor/
  hooks.json
  hooks/
    run-hook.cmd               # Windows-safe polyglot launcher (100755 on Unix)
    block-destructive-ops.sh
    commit-verify.sh
  rules/
    read-agents-md.mdc
    progress-updates.mdc
.vscode/settings.json        # terminal cwd = workspace (Windows-safe)
tests/
  test-harness.sh            # meta-harness self-check
  verify.sh                  # portable delivery gate + device version drift warning
```

### `AGENTS.md` managed block includes

- `<!-- azg-harness-version: X.Y.Z -->` stamp for drift detection against device `${AZG_GLOBAL_DIR}/version`
- Placeholder fill ritual (`<!-- AGENT: ... -->`)
- Lean Session start (`current-state.md`, active `ROADMAP.md` slice, `git status` + `git log -5`, opt-in Work Packet only on handoff)
- Harness Safety (hook-deny fallback without multi-line heredocs; `.agents/work-packets/*.md` markdown-only boundary)
- Domain Vocabulary pointers (`docs/agents/domain.md`, `/grill-with-docs`)
- Work State & Checkpoints pointers (`docs/agents/issue-tracker.md`, `docs/agents/progress.md`, opt-in Work Packets)

**Do not** inline encyclopedic content in `AGENTS.md`. Depth lives in `docs/agents/`.

---

## 6. Hooks

| Hook | Event | Purpose |
|------|-------|---------|
| `block-destructive-ops.sh` | Antigravity `PreToolUse` / Cursor `beforeShellExecution` | Block `rm -rf` root/home, force-push, reset `--hard`, hook self-modification, and non-markdown files or script execution in `.agents/work-packets/` |
| `commit-gate.sh` / `commit-verify.sh` / `.git/hooks/pre-commit` | `git commit` (Antigravity / Cursor / Codex & CLI) | Block unless `tests/verify.sh` passes, `.agents/work-packets/` contains only `*.md` files, <=1 active `Status: In Progress` packet exists (ADR 0025), and no finished Work Packet, finished `task.md`, or stray `implementation_plan.md` / `walkthrough.md` remains |

Stop / PreCompact continuity hooks are **retired** (ADR 0022). Work Packets are **opt-in** for multi-session / Device Handoff rather than mandatory on every code commit (ADR 0026); when present, ADR 0025 metadata completion and single-active-packet checks apply.

---

## 7. Work-state & continuity

| Layer | File | Purpose |
|-------|------|---------|
| 1 — Task (opt-in) | GitHub issue or `.agents/work-packets/<packet-id>.md` | Multi-session or Device Handoff: why, scope, blockers; deleted when done (`azg packet [list|close|prune]`) |
| 2 — Phase | `ROADMAP.md` | Checkboxes; mark done only when code + tests pass |
| 3 — Reality | `docs/agents/current-state.md` | What exists on disk today |

**Handoff:** `.agents/handoff-pointer` (Packet ID) + `.agents/work-packets/<packet-id>.md`. Commit when switching device or IDE.

**Issue tracker:** Adapter pattern. Default GitHub (`gh` CLI). `docs/agents/issue-tracker.md` names active backend.

---

## 8. Global skills & always-on rules

- **Always-on rules (`templates/global/AGENTS.md`):** Principles Treatment v2 (ADR 0021) + Temporary File Cleanup + Telegraphic Writing Style; mirrored to `~/.cursor/rules/azg-agent-instructions.mdc`.
- **First-party azg skills (`templates/global/skills/azg/`):** `azg-domain-data-analysis` and `azg-domain-research` (always installed by `azg setup`).
- **Curated vendor skills (`templates/global/skills/vendor/mattpocock-skills/`):** Managed via `${AZG_GLOBAL_DIR}/azg-skills.json` (`azg skill list|enable|disable`) with transitive prerequisite resolution (excluding `setup-matt-pocock-skills`, which `azg new` / `azg apply` absorb).
- **Ponytail:** Retired from always-on global `AGENTS.md` (ADR 0015) and removed from `templates/global/skills/vendor/` (`mattpocock-skills` is the sole curated vendor pack).
- **Smart sync:** `azg setup` skips vendor skill copy when `VENDOR.lock` SHA, `VERSION`, and active skill list are unchanged (override with `--force`).

---

## 9. MCP policy

- **Default:** `gh` CLI documented in `issue-tracker.md`; no active MCP servers required.
- **Opt-in:** `mcp_config.json` stub with **commented** read-only GitHub MCP example.
- Do not enable full GitHub MCP (25k+ schema tax) by default.

---

## 10. Vendor, update & version-sync workflow

```
Maintainer:  azg update --vendor  →  refreshes templates/global/skills/vendor/*
Device:      azg update           →  git pull Alpha-Zero-G; warns if device version != VERSION
             azg setup            →  syncs global AGENTS.md/rules, skills (Antigravity/Cursor/Codex), statusline, and writes ${AZG_GLOBAL_DIR}/version
Project:     azg apply --dry-run  →  previews project harness upgrades
             azg apply            →  updates hooks (.agents, .cursor, .git/hooks/pre-commit), managed AGENTS.md block, skills, rules, verify.sh
             bash tests/verify.sh →  warns if repo azg-harness-version != device version
```

---

## 11. Explicitly out of scope

- `azg new --stack` language/framework wizard
- Jira / Linear / beads issue-tracker adapter templates
- Blocking Stop / PreCompact continuity hooks (ADR 0022)
- Full GitHub MCP enabled by default
- Removed `ponytail-skills` vendor pack (`templates/global/skills/vendor/`) and any always-on ponytail rules or `judge` / `orchestrate` global skills without passing Behavior Corpus Process Gate (ADR 0015, ADR 0017)

---

## 12. Evaluation & verification

- **Repo & harness integrity:** `AZG_STRICT=1 bash tests/run-all.sh` (shellcheck + docs link check + 21 Bash suites across Ubuntu and macOS).
- **Behavior Corpus Process Gate:** `evals/traps/run-process-gate.sh` (ADR 0012 + ADR 0013 Docker Eval Isolation + ADR 0019 Observable Outcome scorers on 12 Executor Traps; SWE-bench Lite removed).

---

## Doc map

| Question | Read |
|----------|------|
| Zero context start | [`AGENT-ONBOARDING.md`](AGENT-ONBOARDING.md) |
| Spec (this file) | [`SPEC.md`](SPEC.md) |
| Phase checklist | [`../ROADMAP.md`](../ROADMAP.md) |
| What exists today | [`current-state.md`](agents/current-state.md) |
| Progress update ritual | [`progress.md`](agents/progress.md) |
| Glossary | [`../CONTEXT.md`](../CONTEXT.md) |
| Legacy v3 plan | `docs/archive/` (historical only) |
