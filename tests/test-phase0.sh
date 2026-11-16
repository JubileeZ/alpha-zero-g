#!/usr/bin/env bash
# tests/test-phase0.sh — TDD suite for Phase 0: repo skeleton
#
# Tests are written to specify exact expected behavior, then run to confirm green.
# Run from repo root:  bash tests/test-phase0.sh
#
# Exit code: 0 if all tests pass, 1 if any fail.

set -uo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/harness.sh"



# ---------------------------------------------------------------------------
# T E S T S
# ---------------------------------------------------------------------------

section "1. Repository structure"

assert_file_exists  "VERSION file exists"                              "${REPO_ROOT}/VERSION"
assert_file_exists  "azg dispatcher exists"                            "${AZG}"
assert_file_executable "azg is executable"                             "${AZG}"
assert_dir_exists   "lib/ directory exists"                            "${REPO_ROOT}/lib"
assert_dir_exists   "templates/ directory exists"                      "${REPO_ROOT}/templates"
assert_dir_exists   "tests/ directory exists"                          "${REPO_ROOT}/tests"
assert_dir_exists   "docs/ directory exists"                           "${REPO_ROOT}/docs"

section "2. VERSION file"

_expected_ver="$(cat "${REPO_ROOT}/VERSION" 2>/dev/null | tr -d '[:space:]')"
assert_file_contains "VERSION contains '${_expected_ver}'"   "${REPO_ROOT}/VERSION"   "${_expected_ver}"
if [[ "${_expected_ver}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  pass "VERSION is semver format (${_expected_ver})"
else
  fail "VERSION is not semver format" "got: '${_expected_ver}'"
fi

section "3. lib/ — all scripts present and executable"

for script in common.sh setup.sh scaffold.sh apply.sh update.sh uninstall.sh vendor-sync.sh apply-overlay.sh; do
  assert_file_exists      "lib/${script} exists"      "${REPO_ROOT}/lib/${script}"
  assert_file_executable  "lib/${script} executable"  "${REPO_ROOT}/lib/${script}"
done

section "4. common.sh — sources cleanly and exposes expected interface"

# Source in a subshell so it doesn't pollute this script's env
_common_test=$(bash -c "
  source '${REPO_ROOT}/lib/common.sh' 2>&1
  echo \"AZG_OS=\${AZG_OS:-UNSET}\"
  echo \"AZG_ROOT=\${AZG_ROOT:-UNSET}\"
  echo \"AZG_VERSION=\${AZG_VERSION:-UNSET}\"
  echo \"AZG_GLOBAL_DIR=\${AZG_GLOBAL_DIR:-UNSET}\"
")

_os_val=$(echo "${_common_test}"   | grep '^AZG_OS='   | cut -d= -f2)
_root_val=$(echo "${_common_test}" | grep '^AZG_ROOT=' | cut -d= -f2)
_ver_val=$(echo "${_common_test}"  | grep '^AZG_VERSION=' | cut -d= -f2)
_dir_val=$(echo "${_common_test}"  | grep '^AZG_GLOBAL_DIR=' | cut -d= -f2)

if [ "${_os_val}" = "linux" ] || [ "${_os_val}" = "macos" ] || [ "${_os_val}" = "windows" ]; then
  pass "AZG_OS detected correctly (${_os_val})"
else
  fail "AZG_OS not detected" "got: '${_os_val}'"
fi

assert_var_set "AZG_ROOT is set"         "AZG_ROOT"        "${_root_val}"
assert_var_set "AZG_VERSION is set"      "AZG_VERSION"     "${_ver_val}"
assert_var_set "AZG_GLOBAL_DIR is set"   "AZG_GLOBAL_DIR"  "${_dir_val}"

# AZG_VERSION in common.sh should match VERSION file
_ver_file="$(cat "${REPO_ROOT}/VERSION" | tr -d '[:space:]')"
if [ "${_ver_val}" = "${_ver_file}" ]; then
  pass "AZG_VERSION (${_ver_val}) matches VERSION file"
else
  fail "AZG_VERSION mismatch" "common.sh: '${_ver_val}'  VERSION file: '${_ver_file}'"
fi

# AZG_GLOBAL_DIR should be under HOME
if [[ "${_dir_val}" == "${HOME}/.gemini/antigravity-cli" ]]; then
  pass "AZG_GLOBAL_DIR is \$HOME/.gemini/antigravity-cli"
else
  fail "AZG_GLOBAL_DIR has wrong value" "got: '${_dir_val}'"
fi

# CachyOS distro detection & pacman/paru hints
_cachy_dir="$(azg_mktemp_d "tmp_azg_cachy-XXXXXX")"
printf 'NAME="CachyOS Linux"\nID=cachyos\nID_LIKE=arch\n' > "${_cachy_dir}/os-release"
_cachy_out="$(AZG_UNAME_S=Linux AZG_OS_RELEASE_FILE="${_cachy_dir}/os-release" bash -c "
  source '${REPO_ROOT}/lib/common.sh' 2>&1
  echo \"AZG_OS=\${AZG_OS}\"
  echo \"AZG_DISTRO=\${AZG_DISTRO}\"
  azg_pkg_install_hint jq
")"
if echo "${_cachy_out}" | grep -q '^AZG_OS=linux$' \
  && echo "${_cachy_out}" | grep -q '^AZG_DISTRO=cachyos$' \
  && echo "${_cachy_out}" | grep -q 'pacman -S jq' \
  && echo "${_cachy_out}" | grep -q 'paru -S jq'; then
  pass "CachyOS detected via os-release with pacman/paru hints"
else
  fail "CachyOS detection or hint failed" "got: ${_cachy_out}"
fi

section "5. common.sh — helper functions are defined"

for fn in info ok warn err die step require_cmd require_jq azg_pkg_install_hint \
          ensure_dir atomic_write atomic_copy copy_template render_template \
          replace_managed_block azg_ownership_list_add azg_ownership_list_owns \
          azg_codex_skill_is_foreign azg_install_git_pre_commit; do
  if bash -c "source '${REPO_ROOT}/lib/common.sh' && declare -f ${fn}" > /dev/null 2>&1; then
    pass "function ${fn}() is defined"
  else
    fail "function ${fn}() is missing from common.sh"
  fi
done

section "5b. replace_managed_block fail-closed markers"

_rmb_dir="$(azg_mktemp_d "tmp_azg_rmb-XXXXXX")"
printf 'before\n<!-- AZG:MANAGED:START -->\nold\n<!-- AZG:MANAGED:END -->\nafter\n' > "${_rmb_dir}/ok.md"
if bash -c "source '${REPO_ROOT}/lib/common.sh' && replace_managed_block '${_rmb_dir}/ok.md' '<!-- AZG:MANAGED:START -->' '<!-- AZG:MANAGED:END -->' 'new'"; then
  if grep -q 'new' "${_rmb_dir}/ok.md" && grep -q 'before' "${_rmb_dir}/ok.md" && grep -q 'after' "${_rmb_dir}/ok.md"; then
    pass "replace_managed_block rewrites valid markers and keeps outer prose"
  else
    fail "replace_managed_block corrupted surrounding prose" "$(cat "${_rmb_dir}/ok.md")"
  fi
else
  fail "replace_managed_block rejected valid markers"
fi

printf 'before\n<!-- AZG:MANAGED:START -->\nold\nno-end\n' > "${_rmb_dir}/bad.md"
if bash -c "source '${REPO_ROOT}/lib/common.sh' && replace_managed_block '${_rmb_dir}/bad.md' '<!-- AZG:MANAGED:START -->' '<!-- AZG:MANAGED:END -->' 'new'"; then
  fail "replace_managed_block accepted missing end marker"
else
  if grep -q 'no-end' "${_rmb_dir}/bad.md" && ! grep -q '^new$' "${_rmb_dir}/bad.md"; then
    pass "replace_managed_block rejects missing end marker without rewrite"
  else
    fail "replace_managed_block mutated file despite missing end marker" "$(cat "${_rmb_dir}/bad.md")"
  fi
fi

section "6. azg dispatcher — version flags"

assert_exit             "azg version exits 0"                0  "${AZG}" version
assert_output_contains  "azg version prints version number" "${_expected_ver}"  "${AZG}" version
assert_exit             "azg --version exits 0"              0  "${AZG}" --version
assert_output_contains  "azg --version prints version"       "${_expected_ver}"  "${AZG}" --version
assert_exit             "azg -v exits 0"                     0  "${AZG}" -v
assert_output_contains  "azg -v prints version"              "${_expected_ver}"  "${AZG}" -v

section "7. azg dispatcher — help flags"

assert_exit             "azg help exits 0"       0  "${AZG}" help
assert_output_contains  "help shows 'setup'"     "setup"      "${AZG}" help
assert_output_contains  "help shows 'new'"       "new"        "${AZG}" help
assert_output_contains  "help shows 'apply'"     "apply"      "${AZG}" help
assert_output_contains  "help shows 'update'"    "update"     "${AZG}" help
assert_output_contains  "help shows 'uninstall'" "uninstall"  "${AZG}" help
assert_exit             "azg --help exits 0"     0  "${AZG}" --help
assert_exit             "azg -h exits 0"         0  "${AZG}" -h
# bare azg with no args should also show help (exit 0)
assert_exit             "azg with no args exits 0"  0  "${AZG}"

section "8. azg dispatcher — unknown command exits non-zero"

assert_exit             "azg badcmd exits 1"          1  "${AZG}" badcmd
assert_output_contains  "azg badcmd prints error"     "Unknown command"   "${AZG}" badcmd



section "10. Template directory structure"

assert_dir_exists  "templates/global/ exists"                                    "${REPO_ROOT}/templates/global"
assert_dir_exists  "templates/global/skills/ exists"                             "${REPO_ROOT}/templates/global/skills"
assert_dir_exists  "templates/global/skills/vendor/ exists"                      "${REPO_ROOT}/templates/global/skills/vendor"
assert_dir_exists  "templates/global/skills/vendor/mattpocock-skills/ exists"    "${REPO_ROOT}/templates/global/skills/vendor/mattpocock-skills"
assert_dir_exists  "templates/global/skills/overlay/ exists"                     "${REPO_ROOT}/templates/global/skills/overlay"
assert_dir_exists  "templates/global/skills/overlay/mattpocock-skills/ exists"   "${REPO_ROOT}/templates/global/skills/overlay/mattpocock-skills"
assert_file_exists "templates/global/mcp_config.json exists"                     "${REPO_ROOT}/templates/global/mcp_config.json"
assert_file_exists "tool-map.json exists"                                        "${REPO_ROOT}/templates/global/skills/overlay/mattpocock-skills/tool-map.json"
assert_file_exists "ANTIGRAVITY-NOTE-VENDOR.md.tmpl exists" \
  "${REPO_ROOT}/templates/global/skills/overlay/_shared/ANTIGRAVITY-NOTE-VENDOR.md.tmpl"
assert_dir_exists  "templates/project/ exists"                                   "${REPO_ROOT}/templates/project"
assert_dir_exists  "templates/project/.agents/ exists"                           "${REPO_ROOT}/templates/project/.agents"
assert_dir_exists  "templates/project/.agents/skills/ exists"                    "${REPO_ROOT}/templates/project/.agents/skills"

section "11. tool-map.json is valid JSON with correct keys"

_tool_map="${REPO_ROOT}/templates/global/skills/overlay/mattpocock-skills/tool-map.json"
if command -v jq > /dev/null 2>&1; then
  if jq empty "${_tool_map}" > /dev/null 2>&1; then
    pass "tool-map.json is valid JSON"
  else
    fail "tool-map.json is invalid JSON"
  fi
  for key in Read Write Edit Bash Grep Glob; do
    _val=$(jq -r ".${key} // empty" "${_tool_map}" 2>/dev/null)
    if [ -n "${_val}" ]; then
      pass "tool-map.json has key '${key}' → '${_val}'"
    else
      fail "tool-map.json missing key '${key}'"
    fi
  done
else
  skip "jq not available — skipping JSON validation (install jq to enable)"
fi

section "12. mcp_config.json is valid JSON"

_mcp="${REPO_ROOT}/templates/global/mcp_config.json"
if command -v jq > /dev/null 2>&1; then
  if jq empty "${_mcp}" > /dev/null 2>&1; then
    pass "mcp_config.json is valid JSON"
  else
    fail "mcp_config.json is invalid JSON"
  fi
  if jq -e '.mcpServers' "${_mcp}" > /dev/null 2>&1; then
    pass "mcp_config.json has 'mcpServers' key"
  else
    fail "mcp_config.json missing 'mcpServers' key"
  fi
else
  skip "jq not available — skipping JSON validation"
fi

section "13. ANTIGRAVITY-NOTE-VENDOR.md.tmpl contains {{SKILL_NAME}} placeholder"

assert_file_contains \
  "ANTIGRAVITY-NOTE-VENDOR.md.tmpl contains {{SKILL_NAME}} placeholder" \
  "${REPO_ROOT}/templates/global/skills/overlay/_shared/ANTIGRAVITY-NOTE-VENDOR.md.tmpl" \
  "{{SKILL_NAME}}"

section "14. Cross-platform guards in common.sh"

# Ensure common.sh doesn't use sed -i internally
if grep -v '^[[:space:]]*#' "${REPO_ROOT}/lib/common.sh" | grep -q 'sed -i'; then
  fail "common.sh must NOT use 'sed -i' (BSD/GNU incompatible)"
else
  pass "common.sh does not use 'sed -i' (in non-comment code)"
fi

# Ensure ((VAR++)) is not used (set -e incompatible when VAR=0)
if grep -v '^[[:space:]]*#' "${REPO_ROOT}/lib/common.sh" | grep -qE '\(\([A-Za-z_]+\+\+\)\)'; then
  fail "common.sh must NOT use ((VAR++)) with set -e"
else
  pass "common.sh does not use ((VAR++)) (in non-comment code)"
fi

# Check all lib scripts for the same guard (excluding comment lines)
for script in setup.sh scaffold.sh apply.sh update.sh uninstall.sh vendor-sync.sh apply-overlay.sh azg; do
  _path="${REPO_ROOT}/lib/${script}"
  [ "${script}" = "azg" ] && _path="${REPO_ROOT}/azg"
  [ -f "${_path}" ] || continue
  if grep -v '^[[:space:]]*#' "${_path}" | grep -q 'sed -i'; then
    fail "${script}: must NOT use 'sed -i'"
  else
    pass "${script}: no 'sed -i'"
  fi
done

section "15. azg shebang and bash compatibility"

_shebang=$(head -1 "${AZG}")
if [ "${_shebang}" = "#!/usr/bin/env bash" ]; then
  pass "azg uses '#!/usr/bin/env bash' shebang"
else
  fail "azg shebang is wrong" "got: '${_shebang}'"
fi

_shebang_common=$(head -1 "${REPO_ROOT}/lib/common.sh")
if [ "${_shebang_common}" = "#!/usr/bin/env bash" ]; then
  pass "common.sh uses '#!/usr/bin/env bash' shebang"
else
  fail "common.sh shebang is wrong" "got: '${_shebang_common}'"
fi

# GHA macos-latest PATH bash is 3.2 — these builtins exit 127 there (ignore comments)
_bash4_hits=""
for _f in "${REPO_ROOT}"/lib/*.sh; do
  _hit="$(grep -nE '(^|[[:space:]])(mapfile|readarray)([[:space:]]|$)|declare[[:space:]]+-A' "${_f}" 2>/dev/null \
    | grep -vE '^[[:digit:]]+:[[:space:]]*#' || true)"
  [ -n "${_hit}" ] && _bash4_hits="${_bash4_hits}${_f}:
${_hit}
"
done
if [ -z "${_bash4_hits}" ]; then
  pass "lib/*.sh has no Bash 4-only mapfile/readarray/declare -A"
else
  fail "lib/*.sh must stay Bash 3.2-safe (GHA macos-latest)" "${_bash4_hits}"
fi

section "9. Aggregate runner (Phase 8)"

assert_file_exists "tests/run-all.sh exists" "${REPO_ROOT}/tests/run-all.sh"
assert_file_executable "tests/run-all.sh executable" "${REPO_ROOT}/tests/run-all.sh"
assert_exit "run-all --list exits 0" 0 bash "${REPO_ROOT}/tests/run-all.sh" --list
_list_out="$(bash "${REPO_ROOT}/tests/run-all.sh" --list 2>&1)" || true
if echo "${_list_out}" | grep -q "test-azg.sh" && echo "${_list_out}" | grep -q "test-phase10.sh" && echo "${_list_out}" | grep -q "shellcheck" && echo "${_list_out}" | grep -q "host-contract-smoke"; then
  pass "run-all --list covers shellcheck, test-azg, host-contract, phase10"
else
  fail "run-all --list missing expected suites" "got: ${_list_out}"
fi

# ---------------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------------
TOTAL=$((PASS + FAIL + SKIP))
printf "\n${_clr_bold}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${_clr_reset}\n"
printf "  Results  ${_clr_green}%d passed${_clr_reset}  " "${PASS}"
[ "${FAIL}" -gt 0 ] && printf "${_clr_red}%d failed${_clr_reset}  " "${FAIL}"
[ "${SKIP}" -gt 0 ] && printf "${_clr_yellow}%d skipped${_clr_reset}  " "${SKIP}"
printf "/ %d total\n" "${TOTAL}"
printf "${_clr_bold}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${_clr_reset}\n\n"

[ "${FAIL}" -eq 0 ]
