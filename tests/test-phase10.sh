#!/usr/bin/env bash
# tests/test-phase10.sh — Portable Core: tests/verify.sh gate
#
# Behaviors:
#   1. azg new scaffolds executable tests/verify.sh
#   2. verify.sh exits 0 on a fresh scaffold
#   3. verify.sh exits non-zero when a required harness file is removed
#   4. commit-gate invokes verify.sh (not only test-harness.sh)

set -uo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/harness.sh"

TEMP_WORKSPACE="$(azg_mktemp_d "tmp_azg_phase10-workspace-XXXXXX")"
TEMP_HOME="$(azg_mktemp_d "tmp_azg_phase10-home-XXXXXX")"

export HOME="${TEMP_HOME}"
export AZG_ROOT="${REPO_ROOT}"
export GIT_TERMINAL_PROMPT=0
export GIT_AUTHOR_NAME="Test User"
export GIT_AUTHOR_EMAIL="test@example.com"
export GIT_COMMITTER_NAME="Test User"
export GIT_COMMITTER_EMAIL="test@example.com"

section "1. Scaffold includes tests/verify.sh"

cd "${TEMP_WORKSPACE}"
assert_exit "azg new my-app succeeds" 0 "${AZG}" new my-app --no-git
APP_DIR="${TEMP_WORKSPACE}/my-app"

assert_file_exists "tests/verify.sh exists" "${APP_DIR}/tests/verify.sh"
assert_executable "tests/verify.sh is executable" "${APP_DIR}/tests/verify.sh"

section "2. verify.sh passes on fresh scaffold"

cd "${APP_DIR}"
assert_exit "verify.sh exits 0 on scaffold" 0 bash tests/verify.sh

section "3. verify.sh fails when required file missing"

mv AGENTS.md AGENTS.md.bak
assert_exit "verify.sh exits non-zero without AGENTS.md" 1 bash tests/verify.sh
mv AGENTS.md.bak AGENTS.md

section "4. commit-gate runs verify.sh"

COMMIT_GATE="${APP_DIR}/.agents/hooks/commit-gate.sh"
commit_json='{"toolCall":{"name":"run_command","args":{"CommandLine":"git commit -m \"chore: check\""}},"session_id":"test-session"}'

mv AGENTS.md AGENTS.md.bak
out=$(echo "${commit_json}" | "${COMMIT_GATE}")
mv AGENTS.md.bak AGENTS.md

if echo "${out}" | grep -qE '"decision"[[:space:]]*:[[:space:]]*"deny"'; then
  pass "commit-gate denies via verify.sh when harness incomplete"
else
  fail "commit-gate should deny when verify.sh fails" "got: ${out}"
fi

section "5. Work Packet template fields"

assert_file_contains "work-packet tmpl has Acceptance" \
  "${APP_DIR}/.agents/work-packet.md.tmpl" "**Acceptance:**"
assert_file_contains "work-packet tmpl has SFDBN" \
  "${APP_DIR}/.agents/work-packet.md.tmpl" "## Work Packet (SFDBN)"
assert_file_contains "work-packet tmpl has Next" \
  "${APP_DIR}/.agents/work-packet.md.tmpl" "**Next:**"

mkdir -p .agents/work-packets
printf '# Broken packet\n' > .agents/work-packets/broken.md
assert_exit "verify.sh exits non-zero for incomplete Work Packet" 1 bash tests/verify.sh
rm -f .agents/work-packets/broken.md

section "6. setup preflight requires jq"

# Hide real jq by constructing PATH without jq
_no_jq_dir="$(mktemp -d)"
for p in /bin/* /usr/bin/* /usr/local/bin/* /opt/homebrew/bin/*; do
  n="$(basename "$p")"
  if [ "$n" != "jq" ] && [ -x "$p" ] && [ ! -e "${_no_jq_dir}/$n" ]; then
    ln -s "$p" "${_no_jq_dir}/$n" 2>/dev/null || true
  fi
done
_setup_out="$(cd "${TEMP_WORKSPACE}" && env -u PATH PATH="${_no_jq_dir}" "${AZG}" setup 2>&1)" || _setup_rc=$?
_setup_rc="${_setup_rc:-0}"
find "${_no_jq_dir}" -type l -delete 2>/dev/null || true
rmdir "${_no_jq_dir}" 2>/dev/null || true

if [ "${_setup_rc}" -ne 0 ] && echo "${_setup_out}" | grep -qi 'jq'; then
  pass "azg setup fails fast when jq missing"
else
  fail "azg setup should fail with jq hint when jq unavailable" "rc=${_setup_rc} out=${_setup_out}"
fi

section "7. Cursor adapters scaffolded"

cd "${TEMP_WORKSPACE}"
# Fresh app for cursor checks (prior APP_DIR task.md may be corrupted)
assert_exit "azg new cursor-app succeeds" 0 "${AZG}" new cursor-app --no-git
CUR_DIR="${TEMP_WORKSPACE}/cursor-app"
assert_file_exists "Cursor .mdc rule exists" "${CUR_DIR}/.cursor/rules/read-agents-md.mdc"
assert_file_exists "Cursor hooks.json exists" "${CUR_DIR}/.cursor/hooks.json"
assert_file_exists "Cursor run-hook.cmd exists" "${CUR_DIR}/.cursor/hooks/run-hook.cmd"
assert_executable "commit-verify.sh executable" "${CUR_DIR}/.cursor/hooks/commit-verify.sh"

# Adapter denies when verify would fail
cd "${CUR_DIR}"
mv AGENTS.md AGENTS.md.bak
_cv_out=$(echo '{"command":"git commit -m test"}' | bash .cursor/hooks/commit-verify.sh)
mv AGENTS.md.bak AGENTS.md
if echo "${_cv_out}" | grep -qE '"permission"[[:space:]]*:[[:space:]]*"deny"'; then
  pass "Cursor commit-verify denies when verify fails"
else
  fail "Cursor commit-verify should deny" "got: ${_cv_out}"
fi

section "8. azg apply does not seed task.md"

cd "${TEMP_WORKSPACE}"
mkdir -p brownfield && cd brownfield
git init -q
git commit --allow-empty -m "init" -q
# apply requires jq — skip clearly if missing
if ! command -v jq >/dev/null 2>&1; then
  skip "azg apply packet test requires jq"
else
  assert_exit "azg apply succeeds" 0 "${AZG}" apply .
  assert_file_not_exists "apply does not seed task.md" "${TEMP_WORKSPACE}/brownfield/task.md"
  assert_file_exists "apply copies work-packet.md.tmpl" \
    "${TEMP_WORKSPACE}/brownfield/.agents/work-packet.md.tmpl"
fi

section "9. Opt-in Work Packets: code commit allowed without packet; safety checks kept"

cd "${TEMP_WORKSPACE}"
assert_exit "azg new cp-app succeeds" 0 "${AZG}" new cp-app
CP_DIR="${TEMP_WORKSPACE}/cp-app"
cd "${CP_DIR}"
git config user.email "test@azg"
git config user.name "AZG Test"

# Stage code without Work Packet -> allowed (Work Packets opt-in, ADR 0026)
mkdir -p src
echo "print(1)" > src/app.py
git add src/app.py
commit_json='{"toolCall":{"name":"run_command","args":{"CommandLine":"git commit -m \"feat: code without packet\""}}}'
_cp_out=$(echo "${commit_json}" | bash .agents/hooks/commit-gate.sh)
if echo "${_cp_out}" | grep -qE '"decision"[[:space:]]*:[[:space:]]*"allow"'; then
  pass "commit-gate allows code commit without staged Work Packet (opt-in)"
else
  fail "commit-gate should allow code commit without work-packets path" "got: ${_cp_out}"
fi

_cur_ok=$(echo '{"command":"git commit -m \"feat: code without packet\""}' | bash .cursor/hooks/commit-verify.sh)
if echo "${_cur_ok}" | grep -qE '"permission"[[:space:]]*:[[:space:]]*"allow"'; then
  pass "Cursor commit-verify allows code commit without staged Work Packet (opt-in)"
else
  fail "Cursor commit-verify should allow code commit without work-packets path" "got: ${_cur_ok}"
fi

# Stage updated Work Packet too → allow (verify still passes)
mkdir -p .agents/work-packets
cp "${AZG_ROOT}/templates/project/.agents/work-packet.md.tmpl" .agents/work-packets/checkpoint-test.md
# tmpl has {{TASK_NAME}} — still has SFDBN markers; add an unchecked todo (already in tmpl)
git add .agents/work-packets/checkpoint-test.md src/app.py
_cp_ok=$(echo "${commit_json}" | bash .agents/hooks/commit-gate.sh)
if echo "${_cp_ok}" | grep -qE '"decision"[[:space:]]*:[[:space:]]*"allow"'; then
  pass "commit-gate allows Checkpoint when Work Packet staged with code"
else
  fail "commit-gate should allow when work-packets path staged" "got: ${_cp_ok}"
fi

# Packet with no checkboxes is not finished (abandoned stay)
{
  echo "# Active Task: no-boxes"
  echo ""
  echo "- **Objective:** abandoned import"
  echo "- **Acceptance:** stay until user deletes"
  echo ""
  echo "## Work Packet (SFDBN)"
  echo ""
  echo "- **Status:** parked"
  echo "- **Files:** src/app.py"
  echo "- **Decisions:** none"
  echo "- **Blocked:** none"
  echo "- **Next:** user says done"
} > .agents/work-packets/no-boxes.md
git add .agents/work-packets/no-boxes.md src/app.py
_cp_nb=$(echo "${commit_json}" | bash .agents/hooks/commit-gate.sh)
if echo "${_cp_nb}" | grep -qE '"decision"[[:space:]]*:[[:space:]]*"allow"'; then
  pass "commit-gate allows packet with no checkboxes"
else
  fail "abandoned packet without checkboxes must not count as finished" "got: ${_cp_nb}"
fi

# Metadata-aware completion: packet with Status: Complete counts as finished even with unchecked boxes
source .agents/hooks/commit-scan.sh
printf '%s\n' \
  "# Active Task: meta-done" \
  "- **Status:** Complete" \
  "- **Objective:** test" \
  "- **Acceptance:** test" \
  "## Work Packet (SFDBN)" \
  "- **Status:** Complete" \
  "- **Files:** none" \
  "- **Decisions:** none" \
  "- **Blocked:** none" \
  "- **Next:** done" \
  "## Todo" \
  "- [ ] Leftover unchecked box" > .agents/work-packets/completed-meta.md
if azg_packet_is_finished .agents/work-packets/completed-meta.md; then
  pass "azg_packet_is_finished recognizes Status: Complete despite unchecked boxes"
else
  fail "azg_packet_is_finished should recognize Status: Complete"
fi

_cp_meta_deny=$(echo "${commit_json}" | bash .agents/hooks/commit-gate.sh)
if echo "${_cp_meta_deny}" | grep -qE '"decision"[[:space:]]*:[[:space:]]*"deny"' && echo "${_cp_meta_deny}" | grep -qi 'Finished Work Packet still present'; then
  pass "commit-gate denies when Status: Complete packet lingers on disk"
else
  fail "commit-gate must deny when Status: Complete packet lingers" "got: ${_cp_meta_deny}"
fi
rm .agents/work-packets/completed-meta.md

# verify.sh fails when a finished packet lingers on disk
printf '%s\n' \
  "# Active Task: lingering" \
  "- **Status:** Complete" \
  "- **Objective:** test" \
  "- **Acceptance:** test" \
  "## Work Packet (SFDBN)" \
  "- **Status:** Complete" \
  "- **Files:** none" \
  "- **Decisions:** none" \
  "- **Blocked:** none" \
  "- **Next:** done" \
  "## Todo" \
  "- [x] Done task" > .agents/work-packets/lingering-done.md
assert_exit "verify.sh fails when finished packet lingers" 1 bash tests/verify.sh
rm .agents/work-packets/lingering-done.md

# Multiple active (In Progress) packets are rejected by verify.sh and commit-gate
printf '%s\n' \
  "# Active Task: active-1" \
  "- **Status:** In Progress" \
  "- **Objective:** test" \
  "- **Acceptance:** test" \
  "## Work Packet (SFDBN)" \
  "- **Status:** In Progress" \
  "- **Files:** none" \
  "- **Decisions:** none" \
  "- **Blocked:** none" \
  "- **Next:** working" \
  "## Todo" \
  "- [ ] Task" > .agents/work-packets/active-1.md

printf '%s\n' \
  "# Active Task: active-2" \
  "- **Status:** In Progress" \
  "- **Objective:** test" \
  "- **Acceptance:** test" \
  "## Work Packet (SFDBN)" \
  "- **Status:** In Progress" \
  "- **Files:** none" \
  "- **Decisions:** none" \
  "- **Blocked:** none" \
  "- **Next:** working" \
  "## Todo" \
  "- [ ] Task" > .agents/work-packets/active-2.md

assert_exit "verify.sh fails when multiple In Progress packets exist" 1 bash tests/verify.sh

_cp_multi=$(echo "${commit_json}" | bash .agents/hooks/commit-gate.sh)
if echo "${_cp_multi}" | grep -qE '"decision"[[:space:]]*:[[:space:]]*"deny"' && echo "${_cp_multi}" | grep -qi 'Multiple active Work Packets'; then
  pass "commit-gate denies when multiple In Progress packets exist"
else
  fail "commit-gate must deny multiple In Progress packets" "got: ${_cp_multi}"
fi

# But when secondary packet is marked Status: Parked and only one is In Progress, verify passes
rm .agents/work-packets/active-1.md
printf '%s\n' \
  "# Active Task: active-2" \
  "- **Status:** Parked" \
  "- **Objective:** test" \
  "- **Acceptance:** test" \
  "## Work Packet (SFDBN)" \
  "- **Status:** Parked" \
  "- **Files:** none" \
  "- **Decisions:** none" \
  "- **Blocked:** none" \
  "- **Next:** paused" \
  "## Todo" \
  "- [ ] Task" > .agents/work-packets/active-2.md
assert_exit "verify.sh passes when secondary packet is Parked" 0 bash tests/verify.sh

rm .agents/work-packets/active-2.md

# Non-markdown file in .agents/work-packets/ is rejected by commit-gate
touch .agents/work-packets/sneak.py
git add .agents/work-packets/sneak.py
_cp_sneak=$(echo "${commit_json}" | bash .agents/hooks/commit-gate.sh)
if echo "${_cp_sneak}" | grep -qE '"decision"[[:space:]]*:[[:space:]]*"deny"' && echo "${_cp_sneak}" | grep -qi 'non-markdown'; then
  pass "commit-gate rejects non-markdown file in work-packets"
else
  fail "commit-gate must reject non-markdown file in work-packets" "got: ${_cp_sneak}"
fi
rm -f .agents/work-packets/sneak.py
git rm -f --cached .agents/work-packets/sneak.py 2>/dev/null || true

# commit-scan classifies non-markdown as code
source .agents/hooks/commit-scan.sh
azg_commit_classify_paths <<EOF
.agents/work-packets/sneak.py
EOF
if [ "${AZG_COMMIT_HAS_CODE}" = true ] && [ "${AZG_COMMIT_HAS_PACKET}" = false ]; then
  pass "commit-scan classifies non-markdown in work-packets as code"
else
  fail "commit-scan must classify non-markdown in work-packets as code" "has_code=${AZG_COMMIT_HAS_CODE} has_packet=${AZG_COMMIT_HAS_PACKET}"
fi

# Cursor commit-verify rejects non-markdown file
touch .agents/work-packets/sneak.py
_cursor_cv_out=$(echo '{"command":"git commit -m \"test\""}' | bash .cursor/hooks/commit-verify.sh)
if echo "${_cursor_cv_out}" | grep -qE '"permission"[[:space:]]*:[[:space:]]*"deny"' && echo "${_cursor_cv_out}" | grep -qi 'non-markdown'; then
  pass "Cursor commit-verify rejects non-markdown file in work-packets"
else
  fail "Cursor commit-verify must reject non-markdown file in work-packets" "got: ${_cursor_cv_out}"
fi
rm -f .agents/work-packets/sneak.py

# Cursor commit-verify rejects stale transient planning docs when no open packet remains
mv .agents/work-packets/checkpoint-test.md "${TEMP_WORKSPACE}/checkpoint-test.md.bak"
touch implementation_plan.md
_cursor_cv_plan=$(echo '{"command":"git commit -m \"test\""}' | bash .cursor/hooks/commit-verify.sh)
rm -f implementation_plan.md
mv "${TEMP_WORKSPACE}/checkpoint-test.md.bak" .agents/work-packets/checkpoint-test.md
if echo "${_cursor_cv_plan}" | grep -qE '"permission"[[:space:]]*:[[:space:]]*"deny"' && echo "${_cursor_cv_plan}" | grep -q 'implementation_plan.md'; then
  pass "Cursor commit-verify rejects stale implementation_plan.md when no open packet remains"
else
  fail "Cursor commit-verify must reject stale implementation_plan.md" "got: ${_cursor_cv_plan}"
fi

section "10. azg apply refreshes AZG-owned hooks, skills, and version stamp"

cd "${TEMP_WORKSPACE}"
mkdir -p upgrade-app/.agents/hooks upgrade-app/.agents/skills/progress-updates
cd upgrade-app
git init -q
git commit --allow-empty -m "init" -q
printf 'STALE_OWNED_HOOK\n' > .agents/hooks/commit-gate.sh
chmod +x .agents/hooks/commit-gate.sh
printf 'KEEP_CUSTOM\n' > .agents/hooks/my-custom.sh
chmod +x .agents/hooks/my-custom.sh
printf 'STALE_SKILL\n' > .agents/skills/progress-updates/SKILL.md
cat > .agents/hooks.json <<'EOF'
{
  "existing-gate": {
    "enabled": true,
    "PreToolUse": []
  },
  "safety-gate": {
    "enabled": true,
    "SubagentStart": [
      {
        "matcher": "*",
        "hooks": [
          {
            "type": "command",
            "command": "./hooks/spawn-budget.sh"
          }
        ]
      }
    ]
  }
}
EOF

assert_exit "azg apply upgrades owned hooks" 0 "${AZG}" apply .
if grep -q 'STALE_OWNED_HOOK' .agents/hooks/commit-gate.sh; then
  fail "apply should refresh AZG-owned commit-gate.sh"
else
  pass "apply refreshed AZG-owned commit-gate.sh"
fi
if grep -q 'KEEP_CUSTOM' .agents/hooks/my-custom.sh; then
  pass "apply preserved custom hook"
else
  fail "apply should not touch custom hooks"
fi
if [ "$(jq -r '."existing-gate".enabled' .agents/hooks.json)" = "true" ]; then
  pass "apply preserved existing hooks.json gate"
else
  fail "apply lost existing-gate"
fi
if [ "$(jq -r '."safety-gate".enabled' .agents/hooks.json)" = "true" ]; then
  pass "apply enables template safety-gate"
else
  fail "apply should enable safety-gate from template" "got: $(cat .agents/hooks.json)"
fi
if [ "$(jq -r '."safety-gate" | has("SubagentStart")' .agents/hooks.json)" = "false" ]; then
  pass "apply strips retired safety-gate.SubagentStart"
else
  fail "apply must delete SubagentStart (ADR 0006 double-count)" "got: $(jq -c '."safety-gate" | keys' .agents/hooks.json)"
fi
if ! grep -q 'spawn-budget' .agents/hooks.json; then
  pass "apply strips spawn-budget wires from hooks.json (ADR 0011)"
else
  fail "apply must remove spawn-budget from hooks.json" "got: $(cat .agents/hooks.json)"
fi
if grep -q 'STALE_SKILL' .agents/skills/progress-updates/SKILL.md; then
  fail "apply should refresh AZG-owned progress-updates skill"
else
  pass "apply refreshed AZG-owned progress-updates skill"
fi
if [ -f "AGENTS.md" ] && grep -q '<!-- azg-harness-version:' AGENTS.md; then
  pass "apply stamped azg-harness-version in AGENTS.md"
else
  fail "apply must stamp azg-harness-version in AGENTS.md"
fi

section "11. verify rejects repo-root tmp_azg leaks"

mkdir tmp_azg_leak
assert_exit "verify fails when tmp_azg* present" 1 bash tests/verify.sh
azg_rmtree tmp_azg_leak
assert_exit "verify passes after leak removed" 0 bash tests/verify.sh

section "12. harness scrub clears repo-root tmp_azg*"

mkdir -p "${REPO_ROOT}/tmp_azg_scrub_probe"
azg_scrub_root_leaks
assert_dir_not_exists "repo-root tmp_azg* scrubbed" "${REPO_ROOT}/tmp_azg_scrub_probe"

section "13. azg packet CLI (list, close, prune)"

cd "${APP_DIR}"
cat > .agents/work-packets/pkt-done.md << 'EOF'
# Active Task: done-task
- **Status:** Complete
- **Objective:** test
- **Acceptance:** test
## Work Packet (SFDBN)
- **Status:** Complete
- **Files:** none
- **Decisions:** none
- **Blocked:** none
- **Next:** done
## Todo
- [x] Finished item
EOF

cat > .agents/work-packets/pkt-parked.md << 'EOF'
# Active Task: parked-task
- **Status:** Parked
- **Objective:** test
- **Acceptance:** test
## Work Packet (SFDBN)
- **Status:** Parked
- **Files:** none
- **Decisions:** none
- **Blocked:** none
- **Next:** parked
## Todo
- [ ] Parked item
EOF

list_out=$("${AZG}" packet list)
if echo "${list_out}" | grep -q "pkt-done" && echo "${list_out}" | grep -q "Finished"; then
  pass "azg packet list displays finished packet"
else
  fail "azg packet list must display finished packet" "got: ${list_out}"
fi

assert_exit "azg packet close removes packet" 0 "${AZG}" packet close pkt-parked
assert_file_not_exists "pkt-parked removed by close" ".agents/work-packets/pkt-parked.md"

assert_exit "azg packet prune succeeds" 0 "${AZG}" packet prune
assert_file_not_exists "pkt-done removed by prune" ".agents/work-packets/pkt-done.md"

section "14. verify warns on repo vs device harness version drift"

cd "${CP_DIR}"
mkdir -p "${TEMP_HOME}/.gemini/antigravity-cli"
printf '9.9.9\n' > "${TEMP_HOME}/.gemini/antigravity-cli/version"
_drift_rc=0
_drift_out="$(bash tests/verify.sh 2>&1)" || _drift_rc=$?
if [ "${_drift_rc}" -eq 0 ] && echo "${_drift_out}" | grep -q '\[azg warn\]' && echo "${_drift_out}" | grep -q 'Harness version drift'; then
  pass "verify.sh exits 0 and emits non-fatal drift warning when repo and device versions differ"
else
  fail "verify.sh should exit 0 and warn on harness version drift" "rc=${_drift_rc} got: ${_drift_out}"
fi

cp AGENTS.md AGENTS.md.bak
grep -v 'azg-harness-version' AGENTS.md.bak > AGENTS.md
_missing_rc=0
_missing_out="$(bash tests/verify.sh 2>&1)" || _missing_rc=$?
mv AGENTS.md.bak AGENTS.md
if [ "${_missing_rc}" -eq 0 ] && echo "${_missing_out}" | grep -q '\[azg warn\]' && echo "${_missing_out}" | grep -q 'missing azg-harness-version stamp'; then
  pass "verify.sh exits 0 and warns when AGENTS.md lacks azg-harness-version stamp"
else
  fail "verify.sh should exit 0 and warn on missing azg-harness-version stamp" "rc=${_missing_rc} got: ${_missing_out}"
fi

cp "${REPO_ROOT}/VERSION" "${TEMP_HOME}/.gemini/antigravity-cli/version"
_match_out="$(bash tests/verify.sh 2>&1)"
if echo "${_match_out}" | grep -q 'Harness version matches device'; then
  pass "verify.sh confirms version match when repo and device versions align"
else
  fail "verify.sh should confirm version match" "got: ${_match_out}"
fi

section "15. Git pre-commit hook adapter (azg new & azg apply)"

cd "${CP_DIR}"
assert_file_exists "azg new installs .git/hooks/pre-commit" "${CP_DIR}/.git/hooks/pre-commit"
assert_executable ".git/hooks/pre-commit is executable" "${CP_DIR}/.git/hooks/pre-commit"
assert_file_contains ".git/hooks/pre-commit has AZG-MANAGED-PRE-COMMIT marker" "${CP_DIR}/.git/hooks/pre-commit" "# AZG-MANAGED-PRE-COMMIT"

mv AGENTS.md AGENTS.md.bak
assert_exit "real git commit blocked by pre-commit when AGENTS.md missing" 1 git commit --allow-empty -m "should fail"
mv AGENTS.md.bak AGENTS.md
assert_exit "real git commit succeeds when harness valid" 0 git commit --allow-empty -m "should pass"

cd "${TEMP_WORKSPACE}"
mkdir -p apply-hook-repo && cd apply-hook-repo
git init -q
git config user.email "test@azg"
git config user.name "AZG Test"
git commit --allow-empty -m "init" -q
assert_exit "azg apply installs pre-commit in existing git repo" 0 "${AZG}" apply .
assert_file_exists "azg apply created .git/hooks/pre-commit" "${TEMP_WORKSPACE}/apply-hook-repo/.git/hooks/pre-commit"
assert_executable "azg apply pre-commit is executable" "${TEMP_WORKSPACE}/apply-hook-repo/.git/hooks/pre-commit"
assert_file_contains "azg apply pre-commit has AZG-MANAGED-PRE-COMMIT marker" "${TEMP_WORKSPACE}/apply-hook-repo/.git/hooks/pre-commit" "# AZG-MANAGED-PRE-COMMIT"

cd "${TEMP_WORKSPACE}"
mkdir -p foreign-hook-repo && cd foreign-hook-repo
git init -q
git config user.email "test@azg"
git config user.name "AZG Test"
git commit --allow-empty -m "init" -q
mkdir -p .git/hooks
printf '#!/bin/sh\necho custom-hook\n' > .git/hooks/pre-commit
chmod +x .git/hooks/pre-commit
assert_exit "azg apply succeeds with foreign pre-commit" 0 "${AZG}" apply .
assert_file_contains "foreign .git/hooks/pre-commit preserved" ".git/hooks/pre-commit" "custom-hook"
assert_file_not_contains "foreign .git/hooks/pre-commit not overwritten" ".git/hooks/pre-commit" "AZG-MANAGED-PRE-COMMIT"

test_summary
