# Alpha-Zero-G

Alpha-Zero-G is an **outer agent harness installer and template system** designed to make AI agents (**Antigravity (`agy`)**, **Cursor**, and **ChatGPT / OpenAI Codex**) reliable and budget-conscious for solo developers and small teams. It does not replace your IDE's or CLI's agent loops; instead, it provides shared guardrails, skills, and project scaffolding.

It ships the following capabilities out-of-the-box across **Windows** (Git Bash / WSL2), **Linux** (including **CachyOS** / Arch via `pacman`/`paru`, `fish`/`zsh`-safe), and **macOS**:
- **Harness-Only Project Templates**: Automatically scaffolds `AGENTS.md`, `ROADMAP.md`, Work Packets under `.agents/work-packets/`, and issue-tracker adapters so agents share repo-native context across tools and devices without relying on chat history or full MCP schemas.
- **Global Config & Shared Skills**: Installs shared `AGENTS.md` instructions, active vendored skills, and first-party `azg` skills with 1:1:1 parity to `~/.gemini/config/` (Antigravity), `~/.cursor/` (Cursor), and `~/.codex/` (ChatGPT / Codex), plus a cross-platform Antigravity statusline script (azg-owned assets only; see ADR 0008).
- **Safety & Commit Gates**: Provides local `.agents/hooks/`, `.cursor/hooks/`, and a `.git/hooks/pre-commit` adapter (enforcing `commit-gate` / `tests/verify.sh` in Codex and plain CLI sessions).
- **Brownfield & Greenfield Support**: Easily apply the harness to new projects (`azg new`) or safely retrofit existing repositories (`azg apply`).

**v4 complete.** Start here:

| Doc | Purpose |
|-----|---------|
| [Agent onboarding](docs/AGENT-ONBOARDING.md) | Zero-context start for AI agents |
| [v4 design spec](docs/SPEC.md) | Canonical — what we are building |
| [Roadmap](ROADMAP.md) | Phase checklist |
| [Current state](docs/agents/current-state.md) | What exists vs gaps |

## Quick start

Greenfield:

```bash
git clone <this-repo>
cd Alpha-Zero-G
./azg setup                    # once per machine
./azg new my-app               # greenfield harness (v4: harness-only)
cd my-app
bash tests/verify.sh           # portable delivery gate
```

Brownfield:

```bash
cd /path/to/existing-repo
/path/to/alpha-zero-g/azg apply .
bash tests/verify.sh
```

## Updating

```bash
git pull
./azg update --vendor          # refresh pinned skills
./azg setup                    # sync to ~/.gemini/, ~/.cursor/, ~/.codex/
./azg apply --dry-run .        # preview harness upgrade in a project repo
./azg apply .                  # refresh project harness + .git/hooks/pre-commit
```

## Uninstall

```bash
./azg uninstall
```
