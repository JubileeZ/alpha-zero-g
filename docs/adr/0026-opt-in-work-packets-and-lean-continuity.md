# Opt-in Work Packets, lean Session start, and version drift warnings

Frontier Plan-Execute models handle single-session task planning and execution tracking natively. Requiring every code commit to stage `.agents/work-packets/<slug>.md` (`commit-gate.sh` / `commit-verify.sh`) forced single-session work to create and delete dummy packets and left orphan packets on disk. Meanwhile, `docs/SPEC.md` drifted from post-v4 reality (`PONYTAIL:MANAGED`, `gpt-5.6-luna-low` hardcoded in `CONTEXT.md`), and `wayfinder/SKILL.md` pulled `setup-matt-pocock-skills` into global installs despite `azg new` / `azg apply` absorbing it.

Decision:
1. **Opt-in Work Packets:** Remove mandatory `.agents/work-packets/` path staging from `commit-gate.sh` and `commit-verify.sh`. Keep `tests/verify.sh`, `.agents/work-packets/*.md` markdown-only boundary (ADR 0023), and finished-packet / transient-doc (`task.md`, `implementation_plan.md`, `walkthrough.md`) cleanup enforcement. Reserve Work Packets + `.agents/handoff-pointer` for multi-session or cross-device handoffs.
2. **Lean Session start & `AGENTS.md`:** Collapse Session start Bind tree in `templates/project/AGENTS.md.tmpl` and root `AGENTS.md` to read `current-state.md` + active `ROADMAP.md` + `git status`/`git log -5`, reading Work Packets only on handoff; relocate Behavior Corpus watch protocol from root `AGENTS.md` into `evals/traps/CAMPAIGN.md`.
3. **Device & downstream drift warnings:** Stamp `<!-- azg-harness-version: X.Y.Z -->` inside `AGENTS.md` managed block and write `${AZG_GLOBAL_DIR}/version` in `azg setup` (include `VERSION` in smart-sync stamp). `azg update` warns when device setup differs from `VERSION`; `tests/verify.sh` emits non-fatal `[azg warn]` when repo `azg-harness-version` differs from device version. `azg apply` refreshes AZG-owned project skills (`templates/project/.agents/skills/*`).
4. **Skill prereq hygiene & spec sync:** Exclude `setup-matt-pocock-skills` from `_scan_skill_prereqs` in `lib/setup.sh`; generalize Process Gate decision model in `CONTEXT.md` (default `gpt-5.6-luna-low`, configurable per campaign); bring `docs/SPEC.md` up to v4.1 truth.

**Status:** accepted 2026-11-15

**Consequences:** Single-session commits pass `commit-gate.sh` without dummy Work Packets while safety boundaries and `verify.sh` remain enforced. Devices and adopted repos surface drift warnings until updated via `azg setup` / `azg apply`. `VERSION` bumped to `4.1.0`.

**Amends:** ADR 0022, ADR 0025 (Work Packets decoupled from mandatory per-commit staging; ADR 0025 metadata completion, single-active-packet check, and `azg packet` CLI remain active when packets exist).
