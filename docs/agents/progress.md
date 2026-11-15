# Agent Progress Updates

How agents record progress so the **next** agent (or device) can continue without chat history.

---

## Three layers (update the right one)

| Layer | File | Update when | Purpose |
|-------|------|-------------|---------|
| **1 — Task (opt-in)** | GitHub Issue or `.agents/work-packets/<packet-id>.md` | Multi-session or cross-device handoff | Why, scope, blockers, commit links |
| **2 — Phase checklist** | `ROADMAP.md` | A roadmap bullet is **done** (code + tests + lint pass) | `- [ ]` → `- [x]` on the matching line |
| **3 — Reality snapshot** | `docs/agents/current-state.md` | Something moves from "planned" to "exists" | Next agent knows what is on disk **today** |

**Do not** use chat history as the source of truth. **Do** commit doc updates in the **same PR/commit** as the code they describe.

---

## Workflow per work session

```mermaid
flowchart LR
    Start["Read current-state.md"] --> Issue["Pick / create task or issue"]
    Issue --> Work["Implement + test + lint"]
    Work --> Roadmap["Check ROADMAP box if bullet done"]
    Roadmap --> State["Update current-state.md if exists-table changed"]
    State --> Close["Close task or issue with summary"]
```

### 1. Start

Follow Session start in `AGENTS.md` (once per session). Pick or create a task/issue (or opt-in Work Packet for multi-session/handoff work).

### 2. During work

- Comment on the issue/task if blocked or scope changes.
- Do **not** check ROADMAP boxes for partial work.

### 2b. Device Handoff (user-triggered)

- Handoff write: only when user asks (handoff / device switch / leave-for-other-agent).
- Canonical: opt-in bound Work Packet + `.agents/handoff-pointer` (Packet ID only). Commit with work.
- Day-to-day same device: `ROADMAP.md` + `current-state.md` (plus bound packet if used).
- Do not write `.agents/session-handoff.md` (retired duplicate SFDBN).

### 3. Before finishing (pre-commit gate)

- Run applicable lint/test commands (`bash tests/verify.sh`) to verify success.
- Cleanup when task complete: delete `implementation_plan.md` / `walkthrough.md`; **delete** any finished Work Packet file (do not empty). Durable state stays in ROADMAP / current-state / git.

### 4. On completion — update docs

| If you… | Then update… |
|---------|----------------|
| Finished a `ROADMAP.md` bullet | `- [x]` that bullet only — not whole phases |
| Added a file/dir listed in "does NOT exist" | Move row to **What exists**; remove from "does NOT exist" |
| Changed architecture (hard to reverse) | New ADR in `docs/adr/` — do not bury in ROADMAP |
| Resolved new domain term | `CONTEXT.md` glossary entry only |
| Advanced to next phase (all bullets in phase done) | `current-state.md` **Active phase** header + `ROADMAP.md` status line; collapse completed phase checklist in `ROADMAP.md` to single summary line (Active-Phase Compaction). |

---

## What NOT to update on every small change

| File | When to touch |
|------|----------------|
| `CONTEXT.md` | New or clarified **domain terms** only — not implementation progress |
| `docs/deployment.md` | Production deployment guides only — not local dev tweaks |
| `AGENTS.md` | New commands, safety rules, or structure changes — not routine progress |

---

## Compaction (in place)

Keep live tracking docs small. Prefer rewrite in place over new machinery.

1. **ROADMAP — Active-Phase Compaction.** When a phase completes, collapse its checklist to one header/summary line. Keep only the active phase expanded.
2. **current-state = current truth only.** Tables describe what exists / gaps **today**. Drop stale "was planned" narrative; move historical dumps to archive (with a one-line pointer left behind).
3. **CONTEXT = glossary only.** Domain terms + definitions. No implementation progress, no phase history, no design dumps.

ADRs stay in `docs/adr/`. Supersede via status — do **not** move them into archive.

---

## Archive (`docs/archive/`)

Historical detail that must leave the live always-on / JIT path, but should stay in git.

**Layout**

- Multi-file dump: `docs/archive/<kebab-slug>/` (optional `index.md`)
- Single file: `docs/archive/<kebab-slug>.md`
- Optional date when helpful: `docs/archive/<YYYY-MM-DD>-<kebab-slug>.md` or dated folder

Create `docs/archive/` lazily on first dump. After moving detail, leave a pointer in the live file (one line + path).

**When to archive**

- Completed phase checklist too long for a one-line ROADMAP summary, and detail still useful
- Superseded design / research dumps no longer part of current truth
- Long narrative removed from `current-state` so the file stays a snapshot

**Never archive (guardrails)**

- Live `CONTEXT.md` / `CONTEXT-MAP.md` — glossary stays at root; trim in place
- ADRs — keep under `docs/adr/`; mark superseded / accepted; do not relocate

Archive is **not** always-on. Open only when the task needs historical detail.

---

## Multi-device sync

| Syncs via git | Does not sync via git |
|---------------|------------------------|
| `ROADMAP.md`, `current-state.md`, code, ADRs | Temporary files, local build caches |
| Task/Issue state | Local `.env` |

Pull before starting on a new device. Read `current-state.md` after pull — not the previous chat.

---

## Checklist for agents (copy mentally)

- [ ] Session start ritual followed (`AGENTS.md`)
- [ ] Task/issue created or referenced
- [ ] Tests + lint pass
- [ ] `ROADMAP.md` checkbox(es) match **only** what this commit ships
- [ ] `current-state.md` updated if existence table changed
- [ ] Compaction / archive applied if phase advanced or live docs bloated
- [ ] Task closed with a summary
