# Live Campaign — Behavior Corpus

| Field | Value |
|-------|-------|
| Status | **Current** Principles Treatment v2 (ADR 0021) · Candidate slot **empty** · Corpus 12 Executor Traps |
| Device Setup | Principles v2 + cleanup + telegraphic; skills `azg-domain-data-analysis` / `azg-domain-research`; `azg setup --force` |
| Candidate slot | empty — default Trap Candidate arm = Current global |
| Last gate | `gate-principles-v2` R=5 @ `gpt-5.6-luna-low` docker · **RECOMMEND_ADOPT** → promoted |
| Maj / Coverage | 83%=83%=83% · Coverage 12/12 · mean Cand 83% > Cur 78% > B 75% |
| Next | New Candidate pack under `templates/candidates/` when operator starts one |

Do not commit `campaigns/` / `worktrees/` / `homes/` (gitignored).

---

## Watch protocol — agent owns the watch

When this agent **starts** or **inherits** a Behavior Corpus Process Gate campaign (setsid, background `run-process-gate` / `run-trap-campaign`):

1. **Do not** leave the user to `tail -f` / poll alone. Agent watches until finish or hard block. Launch long runner with stdout visible and `notify_on_output` matcher `^AZG_TRAP_CAMPAIGN_FINISHED`; do not redirect away completion event. Preview pause may need human `y` or `--yes`.
2. Poll: filled scorecards vs expected · `campaign.log` / `campaign.pid` · terminal artifacts (`LEDGER.md`, `aggregate.json`, `LAST-GATE.md`).
3. Cadence: completion event → report immediately. Without event, fixed 120-second heartbeat: first check at 120s, then every 120s; never stretch interval. On process exit without artifact → diagnose.
4. **On finish:** report outcome (overall + Coverage + recommend) in chat; update `evals/traps/CAMPAIGN.md` and/or `docs/agents/current-state.md` (and any bound Work Packet) as needed. Do not end the turn with only "watch this path."
