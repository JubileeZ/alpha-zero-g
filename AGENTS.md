# Alpha-Zero-G
---

## Project Identity

Outer agent harness installer: templates + `azg` CLI for Antigravity (`agy`), Cursor, and ChatGPT/Codex. v4 complete. Spec: `docs/SPEC.md`.

**Stack:** Bash (3.2-safe `lib/`; prefer ≥4.0 locally) · jq · Python 3.x · Git · agy / cursor / codex

---

## Repo Structure

```
.agents/          # hooks, skills
docs/             # ADR, agent guides, architect refs
lib/              # azg CLI scripts
templates/        # global/ + project/ scaffolds
tests/            # verify, run-all, phase suites
azg               # CLI entrypoint
CONTEXT.md        # glossary
VERSION           # release version
```

---

## Key Commands

| Command | When |
|---------|------|
| `bash tests/verify.sh` | Iteration / checkpoint (seconds) |
| `bash tests/run-all.sh` | Pre-PR; CI parity; broad `templates/`/`lib/` (minutes) |
| `AZG_STRICT=1 bash tests/run-all.sh` | Strict CI parity (fails if shellcheck/python3 missing) |
| `shellcheck azg lib/*.sh evals/*.sh tests/*.sh` | Lint edited Bash |
| `bash tests/run-all.sh --list` | Suite order when unsure |
| `bash tests/run-verify-docs.sh` | Docs-only link check (python3 / python / `py -3`) |

**Diff → suite:** setup/common/Cursor device → `test-cursor-device-setup.sh` · scaffold/apply → `test-azg.sh` + `test-phase*.sh` · `templates/project/` → `test-phase10.sh` + `test-mutation-verify.sh` · `evals/traps/` → `test-traps.sh` + `test-eval-isolation.sh` · hooks → `host-contract-smoke.sh` + `test-phase5.sh`

**Commit Readiness:** Run smallest checks for touched area (Diff -> 
suite); confirm pass before commit.Ensure CI passes after changes.; 
confirm they pass before proposing a commit. Pre-PR / CI parity: 
`bash tests/run-all.sh` (or `AZG_STRICT=1` when matching CI).

**OS / Shells:** run `azg`, hooks, and `tests/*.sh` via `bash` (Linux incl. CachyOS `fish`/`zsh`, macOS, Windows Git Bash or WSL2). App/node commands may use PowerShell or native shell.

---

## Safety Rules

- Never commit, print, or paste secret values (from `.env`, credentials, tokens, or chat). App/harness code may read env vars; do not exfiltrate their values.
- `templates/` / `lib/` edits → run matching phase tests after
- No breaking Downstream harness: preserve `AZG:MANAGED` user-zone merge; don't break `azg apply` / hooks contracts without an explicit migration
- Agent harness device changes: implement scalably for current/future devices and new repos

---

## Code Conventions

- `lib/*.sh` sources `lib/common.sh` (`info`/`warn`/`die`, cross-platform helpers)
- Shellcheck clean; inline disables only when necessary

---

## Agent guidance

- Downstream client `AGENTS.md`: hybrid layout (user zone above markers; managed between)
- Keep `AGENTS.md` light; detail → `docs/agents/`

### Eval campaigns — agent owns the watch

When starting or inheriting a Behavior Corpus Process Gate campaign (`run-process-gate` / `run-trap-campaign`): read and follow the watch protocol in [`evals/traps/CAMPAIGN.md`](evals/traps/CAMPAIGN.md). Live camps (gitignored): `evals/traps/campaigns/<id>/`.

---

<!-- AZG:MANAGED:START -->
<!-- azg-harness-version: 4.2.0 -->
## Placeholder fill

`<!-- AGENT: ... -->` in agent/tracking docs (e.g. `AGENTS.md`, `ROADMAP.md`, `docs/agents/*`):
1. Ask fill or skip; skip → leave comment exact.
2. One section at a time; ≤3 options, recommended first.
3. Done → drop resolved comments + inapplicable sections; telegraphic prose.

---

## Session start

Once per session (not every turn). Continuity from listed files (chat ≠ continuity):

1. `docs/agents/current-state.md` (reality).
2. `ROADMAP.md` active phase / first unchecked only.
3. `git status` + `git log -5 --oneline` before edit.
4. If continuing a handoff (`.agents/handoff-pointer` or user-named Packet ID), Bind and read `.agents/work-packets/<slug>.md`.
5. Other docs JIT via pointers (`CONTEXT.md`, `docs/agents/progress.md`, `docs/agents/issue-tracker.md`, ADRs).

---

## Harness Safety

- Safety-hook deny: explain block; give exact manual command/content; leave hook unchanged (do not execute blocked action). Never emit multi-line heredocs (`cat << 'EOF'`); use single-line commands or write payload to temporary scratch files.
- Work Packets only in `.agents/`: `.agents/work-packets/` contains only `*.md` Work Packets; code files, scripts, or executables in `work-packets/` strictly forbidden. Project skills under `.agents/skills/` may contain skill assets and scripts.

---

## Domain Vocabulary

- Ambiguous domain terms: follow `docs/agents/domain.md` (read `CONTEXT.md` / `CONTEXT-MAP.md` + relevant ADRs; use glossary/ADR terms only).
- Glossary/ADR writes: `/grill-with-docs` (uses `/domain-modeling`) after a term is resolved — domain concepts only; glossary-only; lazy create/update per that skill.

---

## Work State & Checkpoints

- Tracker: `docs/agents/issue-tracker.md`. Updates/compaction/archive/cleanup: `docs/agents/progress.md`.
- Autonomous progress & push: user prompt asking to update progress and commit/push authorizes full cycle: update docs, run `bash tests/verify.sh`, commit, and `git push`.
- Checkpoints: `commit-gate` enforces `bash tests/verify.sh` on `git commit` via Antigravity `PreToolUse`, Cursor `beforeShellExecution`, and `.git/hooks/pre-commit` (Codex / CLI). Work Packets under `.agents/work-packets/<slug>.md` are opt-in for multi-session or cross-device handoffs; delete finished packets on commit (do not leave empty stubs).
- Handoff / device switch / leave-for-other-agent: write Packet ID to `.agents/handoff-pointer` and commit `.agents/work-packets/<slug>.md`. Other device: pull, then Bind that Packet ID.
- Cleanup when task complete: delete `implementation_plan.md` / `walkthrough.md` and any finished Work Packet file. Durable state stays in `ROADMAP.md` / `docs/agents/current-state.md` / git.
<!-- AZG:MANAGED:END -->
