#!/usr/bin/env bash

# ─────────────────────────────────────────────────────────────────────────────
# Test: test_regressions.sh
# Description: Regression tests for defects found during code review. Each test
#              here failed before its corresponding fix and passes after.
#
#   1. YAML: nested keys must parse (the removed fallback returned empty)
#   2. YAML: a missing parser must fail loudly, never silently return empty
#   3. Dotfiles: a regular file at the destination must be backed up, not lost
#   4. Dotfiles: real directories backed up, stale symlinks repointed
#   5. Btrfs: the unguarded `rm -rf /.snapshots` must not return
#   6. Dry-run: install.sh -d must defer to the planner, not a second engine
#
# This suite is intentionally fast (no full `plan` invocations) so it can be
# run on every change.
# ─────────────────────────────────────────────────────────────────────────────

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ROOT_DIR="${SCRIPT_DIR}"
TMP_DIR=""

TESTS_RUN=0
TESTS_PASSED=0
FAILED_NAMES=()

cleanup() {
    [[ -n "${TMP_DIR}" && -d "${TMP_DIR}" ]] && rm -rf "${TMP_DIR}"
}
trap cleanup EXIT

# Non-fatal assertion helpers: record and continue, so one run reports
# every failure instead of aborting on the first.
ok() {
    TESTS_RUN=$((TESTS_RUN + 1))
    TESTS_PASSED=$((TESTS_PASSED + 1))
}

fail() {
    TESTS_RUN=$((TESTS_RUN + 1))
    FAILED_NAMES+=("$1")
    echo "FAIL: ${1}" >&2
    [[ $# -gt 1 ]] && echo "      ${2}" >&2
    return 0
}

assert_eq() {
    local expected="$1" actual="$2" name="$3"
    if [[ "${expected}" == "${actual}" ]]; then
        ok
    else
        fail "${name}" "expected '${expected}', got '${actual}'"
    fi
}

assert_ne() {
    local not_expected="$1" actual="$2" name="$3"
    if [[ "${not_expected}" != "${actual}" ]]; then
        ok
    else
        fail "${name}" "expected anything but '${not_expected}'"
    fi
}

TMP_DIR="$(mktemp -d /tmp/arch-regress.XXXXXX)"

echo "Running test_regressions.sh..."

# ── 1. Nested YAML keys must parse ────────────────────────────────────────────
# Before the fix, `_yaml_list_fallback` computed depth with ${key//[^:]}, which
# is always 0 for dot-separated keys, so every nested list came back EMPTY.
{
    source "${ROOT_DIR}/lib/common.sh" >/dev/null 2>&1
    source "${ROOT_DIR}/lib/output.sh" >/dev/null 2>&1

    if ! declare -f yaml_list_get &>/dev/null; then
        fail "yaml_list_get is defined"
    else
        ok
    fi

    pacman_count="$(yaml_list_get "${ROOT_DIR}/config/base.yaml" "packages.pacman" 2>/dev/null | grep -c .)"
    assert_ne "0" "${pacman_count}" "packages.pacman must be non-empty (was 0)"

    groups_count="$(yaml_list_get "${ROOT_DIR}/config/base.yaml" "user.groups" 2>/dev/null | grep -c .)"
    assert_ne "0" "${groups_count}" "user.groups must be non-empty (was 0)"

    services_count="$(yaml_list_get "${ROOT_DIR}/config/base.yaml" "services" 2>/dev/null | grep -c .)"
    assert_ne "0" "${services_count}" "services must be non-empty"

    # A specific value, to catch a parser that returns the right *count* of junk.
    first_pkg="$(yaml_list_get "${ROOT_DIR}/config/base.yaml" "packages.pacman" 2>/dev/null | head -1)"
    assert_eq "base-devel" "${first_pkg}" "packages.pacman yields real package names"

    # yq must be the declared parser, and the depth-computation bug must be gone.
    if grep -q 'target_depth' "${ROOT_DIR}/lib/common.sh" "${ROOT_DIR}/modules/core.sh" 2>/dev/null; then
        fail "broken depth computation removed" "target_depth still present"
    else
        ok
    fi
}

# ── 2. Missing yq must fail loudly, not silently return empty ─────────────────
# Build a PATH with coreutils but no yq, then confirm the guard trips and the
# CLI exits 4 ("Missing dependency or framework error", bin/arch-postinstall).
{
    NOYQ_BIN="${TMP_DIR}/noyq_bin"
    mkdir -p "${NOYQ_BIN}"
    for tool in bash sh sed grep awk head cat cut tr wc date id basename \
               dirname uname readlink ls stat find mktemp rm ln cp mv chmod; do
        real_path="$(command -v "${tool}" 2>/dev/null)" && ln -sf "${real_path}" "${NOYQ_BIN}/${tool}"
    done

    if PATH="${NOYQ_BIN}" command -v yq &>/dev/null; then
        fail "test harness can hide yq" "yq still visible in restricted PATH"
    else
        ok
    fi

    # The guard must return non-zero and mention the package to install.
    guard_out="$(
        set +e
        PATH="${NOYQ_BIN}" bash -c "
            source '${ROOT_DIR}/lib/common.sh' >/dev/null 2>&1
            require_yaml_parser
        " 2>&1
    )"
    guard_rc=$?
    assert_ne "0" "${guard_rc}" "require_yaml_parser fails when yq is absent"
    if [[ "${guard_out}" == *"pacman -S --needed yq"* ]]; then
        ok
    else
        fail "require_yaml_parser suggests the install command" "got: ${guard_out}"
    fi

    # The CLI must exit 4 rather than report a clean system.
    for cmd in plan check; do
        PATH="${NOYQ_BIN}" "${ROOT_DIR}/bin/arch-postinstall" "${cmd}" >/dev/null 2>&1
        assert_eq "4" "$?" "${cmd} exits 4 without yq"
    done

    # Metadata commands must keep working without yq.
    PATH="${NOYQ_BIN}" "${ROOT_DIR}/bin/arch-postinstall" --version >/dev/null 2>&1
    assert_eq "0" "$?" "--version works without yq"
}

# ── 3 & 4. Dotfile deployment must never destroy user state ──────────────────
# Before the fix, a plain file at ~/.config/<app> matched neither the
# directory nor the symlink branch, so `ln -sfn` overwrote it with no backup.
{
    D="${TMP_DIR}/dotfiles"
    H="${TMP_DIR}/home"
    mkdir -p "${D}"/{dirapp,fileapp,linkedapp} "${H}/.config" "${TMP_DIR}/other"

    printf 'dotfiles:\n  - dirapp\n  - fileapp\n  - linkedapp\n' > "${D}/cfg.yaml"
    for app in dirapp fileapp linkedapp; do
        echo "repo-content" > "${D}/${app}/repo.txt"
    done

    # Seed all three destination shapes.
    mkdir -p "${H}/.config/dirapp"
    echo "USER DIR DATA" > "${H}/.config/dirapp/keep.txt"
    echo "USER FILE DATA - irreplaceable" > "${H}/.config/fileapp"
    ln -sfn "${TMP_DIR}/other" "${H}/.config/linkedapp"

    (
        export HOME="${H}"
        source "${ROOT_DIR}/modules/core.sh" >/dev/null 2>&1
        source "${ROOT_DIR}/modules/dotfiles.sh" >/dev/null 2>&1
        # core.sh derives these at source time; override for isolation.
        DOTFILES_DIR="${D}"
        BACKUP_DIR="${TMP_DIR}/backups"
        QUIET_MODE=true
        deploy_dotfiles_from_config "${D}/cfg.yaml" >/dev/null 2>&1
    )

    for app in dirapp fileapp linkedapp; do
        if [[ -L "${H}/.config/${app}" ]]; then
            ok
        else
            fail "dotfile ${app} becomes a symlink" "still a plain $(stat -c %F "${H}/.config/${app}" 2>/dev/null || echo missing)"
        fi
    done

    # The regression: a regular file must be preserved, not overwritten.
    if [[ -f "${TMP_DIR}/backups/fileapp" ]] && \
       grep -q "irreplaceable" "${TMP_DIR}/backups/fileapp" 2>/dev/null; then
        ok
    else
        fail "regular file is backed up" "contents lost — no backup at ${TMP_DIR}/backups/fileapp"
    fi

    # Real directories must still be backed up intact.
    if [[ -f "${TMP_DIR}/backups/dirapp/keep.txt" ]]; then
        ok
    else
        fail "existing directory is backed up" "not found at ${TMP_DIR}/backups/dirapp"
    fi

    # A stale symlink to an unrelated checkout is repointed, not nested.
    if [[ "$(readlink "${H}/.config/linkedapp")" == "${D}/linkedapp" ]]; then
        ok
    else
        fail "stale symlink is repointed" "points to $(readlink "${H}/.config/linkedapp")"
    fi

    # Repo content must be reachable through the new symlink.
    if [[ "$(cat "${H}/.config/fileapp/repo.txt" 2>/dev/null)" == "repo-content" ]]; then
        ok
    else
        fail "repo content reachable via symlink"
    fi
}

# ── 5. The destructive btrfs path must stay removed ───────────────────────────
{
    # An unguarded `rm -rf /.snapshots` destroyed a live snapshot store when
    # snapper was absent (the guard failed open). Only advisory text may remain.
    rm_hits="$(grep -nE '^[[:space:]]*sudo rm -rf /\.snapshots' "${ROOT_DIR}/modules/btrfs.sh" 2>/dev/null | wc -l)"
    assert_eq "0" "${rm_hits}" "no executable 'rm -rf /.snapshots' in btrfs.sh"

    # And the failure-open guard must be gone.
    if grep -q 'if ! sudo snapper list-configs' "${ROOT_DIR}/modules/btrfs.sh" 2>/dev/null; then
        fail "btrfs guard verifies snapper presence" "old failure-open guard still present"
    else
        ok
    fi

    if grep -q 'command -v snapper' "${ROOT_DIR}/modules/btrfs.sh" 2>/dev/null; then
        ok
    else
        fail "btrfs checks for snapper before proceeding"
    fi
}

# ── 6. Dry-run must defer to the planner ─────────────────────────────────────
# Before the fix, `install.sh -d` printed 14 function names with no state
# discovery and contradicted the planner's findings.
{
    if grep -q 'run_cmd' "${ROOT_DIR}/install.sh" 2>/dev/null; then
        fail "the run_cmd shim is removed" "still present in install.sh"
    else
        ok
    fi

    if grep -q 'show_execution_plan' "${ROOT_DIR}/install.sh" 2>/dev/null; then
        ok
    else
        fail "dry-run delegates to the planner"
    fi

    # require_root must appear after the dry-run branch so previews need no sudo.
    dry_line="$(grep -n 'show_execution_plan$' "${ROOT_DIR}/install.sh" 2>/dev/null | tail -1 | cut -d: -f1)"
    root_line="$(grep -nE '^[[:space:]]*require_root$' "${ROOT_DIR}/install.sh" 2>/dev/null | tail -1 | cut -d: -f1)"
    if [[ -n "${dry_line}" && -n "${root_line}" && "${dry_line}" -lt "${root_line}" ]]; then
        ok
    else
        fail "dry-run short-circuits before require_root" "plan at line ${dry_line:-?}, require_root at ${root_line:-?}"
    fi
}

# ── 7. No unbound-variable crash in the check scripts (P1 item 5) ─────────────
# `local expected_tz current_tz` declares without assigning. Under `set -u` the
# later `[[ -z "${current_tz}" ]]` is fatal, killing the whole CLI in any
# chroot or container where timedatectl is absent. `base` is the first category,
# so `arch-postinstall check` died before printing anything.
{
    # A static "declared but not assigned" grep cannot distinguish the bug from
    # the legitimate declare-then-assign pattern, so assert the specific fix
    # and prove the behaviour: the timezone locals must be initialised.
    for f in "${ROOT_DIR}/scripts/check/base.sh" "${ROOT_DIR}/scripts/check/time.sh"; do
        if grep -q 'current_tz=""' "${f}" 2>/dev/null; then
            ok
        else
            fail "$(basename "${f}"): current_tz is initialised" \
                 "declared without a value and dereferenced under 'set -u'"
        fi
    done

    # The crash itself, reproduced: hide timedatectl and run the timezone check.
    NOTZ_BIN="${TMP_DIR}/notz_bin"
    mkdir -p "${NOTZ_BIN}"
    for tool in bash sh env cat sed grep awk head tail cut tr wc date id \
               basename dirname uname readlink ls stat find mktemp rm ln cp \
               mv chmod sleep printf tee sort uniq; do
        real="$(command -v "${tool}" 2>/dev/null)" && ln -sf "${real}" "${NOTZ_BIN}/${tool}" 2>/dev/null
    done

    if PATH="${NOTZ_BIN}" command -v timedatectl &>/dev/null; then
        fail "test harness can hide timedatectl"
    else
        ok
    fi

    out="$(PATH="${NOTZ_BIN}" "${ROOT_DIR}/bin/arch-postinstall" check base 2>&1)"
    rc=$?
    if grep -q 'unbound variable' <<< "${out}"; then
        fail "check base survives a missing timedatectl" "crashed: unbound variable"
    else
        ok
    fi
    assert_ne "1" "${rc}" "check base does not die on a missing timedatectl"
}

# ── 8. run_logged preserves exit status without pipefail (P1 item 6) ──────────
# The engine decided on `if some_cmd | tee -a "$LOG"; then`. Without
# `set -o pipefail` a pipeline's status is tee's, so a failed command read as
# success. Makefile targets source core.sh directly and do NOT set pipefail.
{
    (
        source "${ROOT_DIR}/modules/core.sh" >/dev/null 2>&1
        LOG_FILE="/dev/null"

        # Confirm the hazard the helper exists to avoid.
        if false | tee -a "${LOG_FILE}"; then
            printf 'UNSAFE\n'
        fi
    ) > "${TMP_DIR}/haz.txt" 2>&1

    if grep -q UNSAFE "${TMP_DIR}/haz.txt"; then
        fail "pipeline-in-condition hazard is understood" "harness assumption wrong"
    else
        ok
    fi

    (
        source "${ROOT_DIR}/modules/core.sh" >/dev/null 2>&1
        LOG_FILE="/dev/null"
        if run_logged false; then echo "IF-TRUE"; else echo "IF-FALSE"; fi
        if run_logged cat /etc/hostname >/dev/null; then echo "OK-TRUE"; else echo "OK-FALSE"; fi
    ) > "${TMP_DIR}/rl.txt" 2>&1

    if grep -q '^IF-FALSE$' "${TMP_DIR}/rl.txt"; then
        ok
    else
        fail "run_logged reports a failing command as failure" \
             "got: $(tr '\n' ' ' < "${TMP_DIR}/rl.txt")"
    fi

    if grep -q '^OK-TRUE$' "${TMP_DIR}/rl.txt"; then
        ok
    else
        fail "run_logged reports a succeeding command as success"
    fi

    # No conditional in the engine may still branch on a `| tee` pipeline.
    leftovers="$(grep -rn 'if .*| tee -a' "${ROOT_DIR}/modules/"*.sh 2>/dev/null | grep -v 'Prefer this over' | wc -l)"
    assert_eq "0" "${leftovers}" "no 'if cmd | tee' decisions remain in modules/"
}

# ── 9. Doctor refuses to eval an unsafe fix, and reports failures (P1 8 & 9) ──
# Fix strings are built from config-derived values and executed with `eval`
# under sudo, so a group name like 'wheel`id >/tmp/pwned`' was arbitrary root
# code execution. Separately, run_doctor_fix ended on a bare `echo` and so
# always returned 0, making `doctor --fix` report success on total failure.
{
    (
        set +u
        source "${ROOT_DIR}/lib/common.sh"  >/dev/null 2>&1
        source "${ROOT_DIR}/lib/output.sh"  >/dev/null 2>&1
        source "${ROOT_DIR}/lib/checks.sh"  >/dev/null 2>&1
        source "${ROOT_DIR}/lib/doctor.sh"  >/dev/null 2>&1
        C_RED=''; C_GREEN=''; C_RESET=''; C_GRAY=''
        C_BOLD=''; C_BLUE=''; C_CYAN=''; C_YELLOW=''

        declare -F fix_cmd_is_safe &>/dev/null || { echo "NO-VALIDATOR"; exit 0; }

        # Legitimate remediations must still be allowed.
        while IFS= read -r c; do
            [[ -z "${c}" ]] && continue
            fix_cmd_is_safe "${c}" && echo "ALLOW ${c}" || echo "REFUSE ${c}"
        done <<'ALLOWED'
sudo hostnamectl set-hostname arch-box
sudo timedatectl set-timezone Asia/Kolkata
sudo pacman -S ufw && sudo systemctl enable --now ufw && sudo ufw default deny
sudo locale-gen && echo 'LANG=en_US.UTF-8' | sudo tee /etc/locale.conf
sudo usermod -aG wheel sachin
sudo systemctl restart systemd-resolved || cat /etc/resolv.conf
sudo paccache -r && sudo journalctl --vacuum-size=100M
ALLOWED
    ) > "${TMP_DIR}/allow.txt" 2>&1

    allow_n="$( { grep -c '^ALLOW ' "${TMP_DIR}/allow.txt" 2>/dev/null || true; } | head -1)"
    assert_eq "7" "${allow_n}" "all legitimate remediations are permitted"

    # Injection payloads must be refused, and must not execute.
    PAYLOAD_DIR="${TMP_DIR}/leak"
    mkdir -p "${PAYLOAD_DIR}"
    (
        set +u
        source "${ROOT_DIR}/lib/common.sh" >/dev/null 2>&1
        source "${ROOT_DIR}/lib/output.sh" >/dev/null 2>&1
        source "${ROOT_DIR}/lib/checks.sh" >/dev/null 2>&1
        while IFS= read -r c; do
            [[ -z "${c}" ]] && continue
            fix_cmd_is_safe "${c}" && echo "ALLOW" || echo "REFUSE"
        done <<EOF
usermod -aG wheel\`id >${PAYLOAD_DIR}/a\`
usermod -aG wheel\$(id >${PAYLOAD_DIR}/b)
usermod -aG wheel; id >${PAYLOAD_DIR}/c
usermod -aG wheel > ${PAYLOAD_DIR}/d
usermod -aG 'wheel
usermod -aG wheel & wget evil
bash -c 'id >${PAYLOAD_DIR}/e'
EOF
    ) > "${TMP_DIR}/deny.txt" 2>&1

    leak_n="$( { grep -c '^REFUSE' "${TMP_DIR}/deny.txt" 2>/dev/null || true; } | head -1)"
    assert_eq "7" "${leak_n}" "every injection payload is refused"
    if grep -q '^ALLOW' "${TMP_DIR}/deny.txt" 2>/dev/null; then
        fail "no payload is allowed through the validator"
    else
        ok
    fi

    # Refusing must mean refusing: none of the payloads may have run.
    if [[ -n "$(ls -A "${PAYLOAD_DIR}" 2>/dev/null)" ]]; then
        fail "no injection payload executed" \
             "created: $(ls -A "${PAYLOAD_DIR}" | tr '\n' ' ')"
    else
        ok
    fi

    # Exit-code contract for run_doctor_fix.
    for rc_test in "1:all fail" "0:all pass"; do
        want="${rc_test%%:*}"; label="${rc_test#*:}"
        got="$(
            AUTO_YES=true
            export AUTO_YES
            (
                set +u
                source "${ROOT_DIR}/lib/common.sh" >/dev/null 2>&1
                source "${ROOT_DIR}/lib/output.sh" >/dev/null 2>&1
                source "${ROOT_DIR}/lib/checks.sh" >/dev/null 2>&1
                source "${ROOT_DIR}/lib/doctor.sh" >/dev/null 2>&1
                C_RED=''; C_GREEN=''; C_RESET=''; C_GRAY=''
                C_BOLD=''; C_BLUE=''; C_CYAN=''; C_YELLOW=''
                if [[ "${want}" == "1" ]]; then
                    US=$'\x1f'
                    CHECKS_RESULTS=("net${US}dns${US}WARN${US}m${US}d${US}cat /nonexistent-xyz-123${US}e${US}c")
                else
                    US=$'\x1f'
                    CHECKS_RESULTS=("net${US}dns${US}WARN${US}m${US}d${US}cat /etc/hostname${US}e${US}c")
                fi
                run_doctor_fix >/dev/null 2>&1
                echo $?
            )
        )"
        assert_eq "${want}" "${got}" "doctor --fix returns ${want} when ${label}"
    done
}

# ── 10. Enabling the firewall must not lock out SSH (P1 item 7) ───────────────
# `config/base.yaml` enables sshd. The old code applied `default deny
# incoming` with no allow rule anywhere in the repo, so a `full` install run
# over SSH severed the session and locked the user out on next boot.
{
    if grep -q 'ufw allow' "${ROOT_DIR}/modules/system.sh" 2>/dev/null; then
        ok
    else
        fail "firewall adds an SSH allow rule" "no 'ufw allow' in system.sh"
    fi

    # The allow rule must be added BEFORE the deny policy, or it is useless.
    allow_line="$(grep -n 'ufw allow' "${ROOT_DIR}/modules/system.sh" 2>/dev/null | head -1 | cut -d: -f1)"
    deny_line="$(grep -n 'ufw default deny incoming' "${ROOT_DIR}/modules/system.sh" 2>/dev/null | head -1 | cut -d: -f1)"
    if [[ -n "${allow_line}" && -n "${deny_line}" && "${allow_line}" -lt "${deny_line}" ]]; then
        ok
    else
        fail "SSH is allowed before 'deny incoming'" \
             "allow at ${allow_line:-?}, deny at ${deny_line:-?}"
    fi

    # The deny policy must not be applied if no SSH rule can be established.
    if grep -q 'Refusing to enable the firewall' "${ROOT_DIR}/modules/system.sh" 2>/dev/null; then
        ok
    else
        fail "firewall aborts rather than locking out SSH"
    fi
}

# ── 11. Check records must not be delimited by '|' (P1 item 10) ──────────────
# CHECKS_RESULTS used '|' as its field separator and register_check rewrote
# pipes in fix commands to '&&'. Two consequences:
#   A) "echo 'LANG=…' | sudo tee /etc/locale.conf" became "… && sudo tee …",
#      so the locale file was never written — yet doctor reported success.
#   B) Only 5 of 8 fields were sanitised, so a '|' in category or name shifted
#      every later field, moving a message into the fix slot that doctor evals.
{
    R="$(
        set +u
        source "${ROOT_DIR}/lib/common.sh" >/dev/null 2>&1
        source "${ROOT_DIR}/lib/output.sh" >/dev/null 2>&1
        source "${ROOT_DIR}/lib/checks.sh" >/dev/null 2>&1

        [ -n "${CHECK_FIELD_SEP:-}" ] || { echo "NO-SEP"; exit 0; }

        # A) a genuine shell pipeline must survive verbatim
        reset_checks
        register_check "base" "locale" "WARN" "msg" "d" \
            "sudo locale-gen && echo 'LANG=en_US.UTF-8' | sudo tee /etc/locale.conf" "e" "c" >/dev/null 2>&1
        IFS="${CHECK_FIELD_SEP}" read -r _cat _name _st _msg _det fix _exp _cur <<< "${CHECKS_RESULTS[0]}"
        if [[ "${fix}" == *"echo 'LANG=en_US.UTF-8' | sudo tee /etc/locale.conf" ]]; then
            echo "PIPE-PRESERVED"
        else
            echo "PIPE-CORRUPTED: ${fix}"
        fi

        # B) pipes in EVERY field must not shift the record
        reset_checks
        register_check "se|c" "na|me" "FA|IL" "ms|g" "de|tails" "fi|x" "ex|p" "cu|r" >/dev/null 2>&1
        IFS="${CHECK_FIELD_SEP}" read -r a1 a2 a3 a4 a5 a6 a7 a8 <<< "${CHECKS_RESULTS[0]}"
        printf 'FIELDS %s %s %s %s %s %s %s %s\n' "$a1" "$a2" "$a3" "$a4" "$a5" "$a6" "$a7" "$a8"

        # C) the delimiter must be US, not '|'
        if [[ "${CHECK_FIELD_SEP}" == $'\x1f' ]]; then echo "SEP-IS-US"; else echo "SEP-WRONG"; fi
    )" 2>&1

    if grep -q '^PIPE-PRESERVED$' <<< "${R}"; then
        ok
    else
        fail "a piped fix command survives register_check" \
             "$(grep '^PIPE-CORRUPTED' <<< "${R}" | head -1)"
    fi

    if grep -q '^SEP-IS-US$' <<< "${R}"; then
        ok
    else
        fail "CHECK_FIELD_SEP is the US control character"
    fi

    # All eight fields must round-trip exactly, pipes and all.
    fields_line="$(grep '^FIELDS ' <<< "${R}" | head -1)"
    assert_eq "FIELDS se|c na|me FA|IL ms|g de|tails fi|x ex|p cu|r" "${fields_line}" \
        "all 8 fields round-trip without shifting"

    # No reader may still split a CHECKS_RESULTS record on '|'.
    pipe_readers="$(grep -c "IFS='|' read" "${ROOT_DIR}/lib/checks.sh" "${ROOT_DIR}/lib/doctor.sh" 2>/dev/null \
                   | awk -F: '{s+=$2} END {print s+0}')"
    assert_eq "0" "${pipe_readers}" "no reader splits check records on '|'"

    # The old corrupting rewrite must be gone.
    if grep -q 'fix_cmd//|/' "${ROOT_DIR}/lib/checks.sh" 2>/dev/null; then
        fail "the '|' -> '&&' rewrite is removed" "still present in checks.sh"
    else
        ok
    fi

    # doctor.sh must source checks.sh itself: it needs CHECK_FIELD_SEP, and
    # previously only worked because the CLI happened to source it first.
    if grep -q 'checks.sh' "${ROOT_DIR}/lib/doctor.sh" 2>/dev/null; then
        ok
    else
        fail "doctor.sh sources checks.sh" "relies on an implicit sourcing order"
    fi

    sep_standalone="$(
        set +u
        LIB_DIR="${ROOT_DIR}/lib"
        source "${ROOT_DIR}/lib/doctor.sh" >/dev/null 2>&1
        [ -n "${CHECK_FIELD_SEP:-}" ] && echo present || echo absent
    )"
    assert_eq "present" "${sep_standalone}" "CHECK_FIELD_SEP available when doctor.sh is sourced alone"
}

# ── 12. Remediations must reach the fix_cmd slot (P2 item 11) ────────────────
# warn/fail take (cat name message details fix_cmd expected current). Passing a
# remediation as the 4th argument leaves fix_cmd empty, so render_json omits
# `suggested_fix` and run_doctor_fix filters the row out — the failure is
# reported but is silently unfixable. Nine such misplacements existed across
# six files; the backlog named only four of them in two files.
#
# A second, related defect: prose left in the fix slot is refused at runtime by
# fix_cmd_is_safe, so those remediations were lost too.
{
    # 1. The dedicated linter must pass on the current tree.
    if lint_out="$(bash "${ROOT_DIR}/tests/lint_check_slots.sh" 2>&1)"; then
        ok
    else
        fail "no remediation sits in the details slot" \
             "$(printf '%s' "${lint_out}" | grep -E 'DETAILS-HOLDS-FIX' | head -1)"
    fi

    # 2. Forcing every probe to fail must make the remediations observable.
    #    Stubbing the probes is what drives the WARN branches that carry a fix.
    forced="$(
        set +u
        cd "${ROOT_DIR}" || exit 1
        source lib/common.sh  >/dev/null 2>&1
        source lib/output.sh >/dev/null 2>&1
        source lib/checks.sh  >/dev/null 2>&1
        CONFIG_DIR="${ROOT_DIR}/config"; DEFAULT_PROFILE=hyprland; PROFILE=hyprland
        export CONFIG_DIR DEFAULT_PROFILE PROFILE JSON_OUTPUT=true DOCTOR_MODE=true
        package_installed()    { return 1; }
        service_exists()       { return 1; }
        service_enabled()      { return 1; }
        service_active()       { return 1; }
        user_service_exists()  { return 1; }
        aur_package_installed(){ return 1; }
        # Report every *checked* command as missing, but keep the YAML parser
        # resolvable: check_desktop reads the dotfiles list, which calls
        # require_yaml_parser, which itself probes command_exists yq.
        command_exists()       { [[ "${1}" == yq ]] && command -v yq &>/dev/null; }
        for c in bluetooth audio desktop systemd; do
            # shellcheck disable=SC1090
            source "scripts/check/${c}.sh"
            "check_${c}"
        done
        render_json
    ) 2>/dev/null"

    # audio/pkg_pipewire is one of the rows that used to lose its fix.
    pkg_fix="$(printf '%s' "${forced}" \
        | jq -r '.checks[] | select(.name=="pkg_pipewire") | .suggested_fix // "MISSING"' 2>/dev/null)"
    assert_eq "sudo pacman -S --needed pipewire" "${pkg_fix}" \
        "a missing audio package carries its remediation in suggested_fix"

    # 3. Every emitted remediation must be one the validator will actually run.
    #    A fix the validator refuses is a fix that silently does nothing.
    emitted="$(printf '%s' "${forced}" | jq -r '.checks[] | .suggested_fix // empty' 2>/dev/null | sort -u)"
    n_emitted=0; refused=0; refusal_detail=""
    while IFS= read -r cmd; do
        [[ -z "${cmd}" ]] && continue
        n_emitted=$((n_emitted + 1))
        if ! ( set +u
                source "${ROOT_DIR}/lib/checks.sh" >/dev/null 2>&1
                fix_cmd_is_safe "${cmd}" ) >/dev/null 2>&1; then
            refused=$((refused + 1))
            refusal_detail="${refusal_detail} [${cmd}]"
        fi
    done <<< "${emitted}"

    assert_eq "0" "${refused}" \
        "every emitted remediation passes fix_cmd_is_safe${refusal_detail:+ — refused:${refusal_detail}}"

    if [[ ${n_emitted} -ge 10 ]]; then
        ok
    else
        fail "forced checks emit a full set of remediations" \
             "only ${n_emitted} suggested_fix values; expected >= 10"
    fi

    # 4. A fix the validator accepts must reach the allowlist, so that
    #    ./install.sh is a runnable remediation rather than a refused one.
    if bash -c 'source lib/checks.sh >/dev/null 2>&1
                fix_cmd_is_safe "sudo ./install.sh dotfiles"' 2>/dev/null; then
        ok
    else
        fail "./install.sh is an allowlisted remediation command"
    fi
}

# ── Screenshot tool & Notification Center integration ─────────────────────────
{
    # 1. screenshot.sh exists and is executable
    if [[ -x "${ROOT_DIR}/dotfiles/hypr/scripts/screenshot.sh" ]]; then
        ok
    else
        fail "screenshot.sh exists and is executable"
    fi

    # 2. screenshot.sh --help outputs all 4 required modes
    help_out="$("${ROOT_DIR}/dotfiles/hypr/scripts/screenshot.sh" --help 2>&1 || true)"
    for mode in screen display area window; do
        if grep -q "${mode}" <<< "${help_out}"; then
            ok
        else
            fail "screenshot.sh help mentions mode '${mode}'"
        fi
    done

    # 3. swaync config.json contains screenshot tool widget and actions
    swaync_cfg="${ROOT_DIR}/dotfiles/swaync/config.json"
    if jq -e '.widgets | (index("menubar#tools") != null or index("buttons-grid#screenshot") != null)' "${swaync_cfg}" >/dev/null 2>&1; then
        ok
    else
        fail "swaync config includes screenshot widget in widgets list"
    fi

    actions="$(jq -r '."widget-config" | (."menubar#tools"["menu#screenshot"].actions[]?.command // ."buttons-grid#screenshot".actions[]?.command // empty)' "${swaync_cfg}" 2>/dev/null)"
    for mode in screen display area window; do
        if grep -q "screenshot.sh ${mode}" <<< "${actions}"; then
            ok
        else
            fail "swaync config includes action for 'screenshot.sh ${mode}'"
        fi
    done
}

# ── GPU Screen Recorder & Notification Center integration ────────────────────
{
    # 1. screenrecord.sh exists and is executable
    if [[ -x "${ROOT_DIR}/dotfiles/hypr/scripts/screenrecord.sh" ]]; then
        ok
    else
        fail "screenrecord.sh exists and is executable"
    fi

    # 2. screenrecord.sh --help outputs all required modes
    rec_help="$("${ROOT_DIR}/dotfiles/hypr/scripts/screenrecord.sh" --help 2>&1 || true)"
    for mode in screen display area window stop; do
        if grep -q "${mode}" <<< "${rec_help}"; then
            ok
        else
            fail "screenrecord.sh help mentions mode '${mode}'"
        fi
    done

    # 3. swaync config.json contains recording tool widgets
    swaync_cfg="${ROOT_DIR}/dotfiles/swaync/config.json"
    if jq -e '.widgets | (index("menubar#tools") != null or index("buttons-grid#record") != null)' "${swaync_cfg}" >/dev/null 2>&1; then
        ok
    else
        fail "swaync config includes recording widget in widgets list"
    fi

    if jq -e '.widgets | (index("label#tools") != null or index("label#record") != null)' "${swaync_cfg}" >/dev/null 2>&1; then
        ok
    else
        fail "swaync config includes tools label in widgets list"
    fi

    rec_actions="$(jq -r '."widget-config" | (."menubar#tools"["menu#record"].actions[]?.command // ."buttons-grid#record".actions[]?.command // empty)' "${swaync_cfg}" 2>/dev/null)"
    for mode in screen display area window stop menu; do
        if grep -q "screenrecord.sh ${mode}" <<< "${rec_actions}"; then
            ok
        else
            fail "swaync config includes action for 'screenrecord.sh ${mode}'"
        fi
    done

    # 4. gpu-screen-recorder declared in config/hyprland.yaml
    if grep -q "gpu-screen-recorder" "${ROOT_DIR}/config/hyprland.yaml"; then
        ok
    else
        fail "gpu-screen-recorder declared in config/hyprland.yaml"
    fi
}

# ── Keep Awake — System Sleep Inhibitor integration ──────────────────────────
{
    # 1. keep_awake.sh exists and is executable
    if [[ -x "${ROOT_DIR}/dotfiles/hypr/scripts/keep_awake.sh" ]]; then
        ok
    else
        fail "keep_awake.sh exists and is executable"
    fi

    # 2. keep_awake.sh CLI help output contains required commands
    awake_help="$("${ROOT_DIR}/dotfiles/hypr/scripts/keep_awake.sh" --help 2>&1 || true)"
    for cmd in on off toggle status is-active waybar menu; do
        if grep -q "${cmd}" <<< "${awake_help}"; then
            ok
        else
            fail "keep_awake.sh help documents command '${cmd}'"
        fi
    done

    # 3. waybar JSON output matches schema
    wb_json="$("${ROOT_DIR}/dotfiles/hypr/scripts/keep_awake.sh" waybar 2>/dev/null || true)"
    if jq -e '.text and .alt and .tooltip and .class' <<< "${wb_json}" >/dev/null 2>&1; then
        ok
    else
        fail "keep_awake.sh waybar outputs valid JSON with text, alt, tooltip, class"
    fi

    # 4. session.sh suspend checks keep_awake.sh
    if grep -q "keep_awake.sh" "${ROOT_DIR}/dotfiles/hypr/scripts/session.sh" && grep -q "is-active" "${ROOT_DIR}/dotfiles/hypr/scripts/session.sh"; then
        ok
    else
        fail "session.sh suspend checks keep_awake is-active"
    fi

    # 5. waybar config.jsonc registers custom/keep_awake module
    waybar_cfg="${ROOT_DIR}/dotfiles/waybar/config.jsonc"
    if grep -q '"custom/keep_awake"' "${waybar_cfg}"; then
        ok
    else
        fail "waybar config.jsonc registers custom/keep_awake in modules-right"
    fi

    if grep -q 'keep_awake\.sh waybar' "${waybar_cfg}"; then
        ok
    else
        fail "waybar config.jsonc configures custom/keep_awake module"
    fi

    # 6. swaync config.json registers menu#awake
    swaync_cfg="${ROOT_DIR}/dotfiles/swaync/config.json"
    if jq -e '."widget-config"["menubar#tools"]["menu#awake"].actions' "${swaync_cfg}" >/dev/null 2>&1; then
        ok
    else
        fail "swaync config.json includes menu#awake in menubar#tools"
    fi

    # 7. keep_awake.sh defines custom_duration_menu and handles decimal duration
    if grep -q "custom_duration_menu()" "${ROOT_DIR}/dotfiles/hypr/scripts/keep_awake.sh"; then
        ok
    else
        fail "keep_awake.sh defines custom_duration_menu"
    fi

    dur_out="$(bash -c "source '${ROOT_DIR}/dotfiles/hypr/scripts/keep_awake.sh' --help >/dev/null 2>&1 || true; parse_duration 1.5h")"
    if [[ "${dur_out}" == "5400" ]]; then
        ok
    else
        fail "keep_awake.sh parse_duration handles decimal 1.5h"
    fi

    # 8. waybar config.jsonc network module tracks active route (Wi-Fi & Ethernet, no wl*-only lock)
    if jq -e '.network.interface == null and (.network."format-wifi" != null) and (.network."format-ethernet" != null)' "${waybar_cfg}" >/dev/null 2>&1; then
        ok
    else
        fail "waybar config.jsonc network module supports both Wi-Fi and Ethernet"
    fi
}

# ── WonderWall AUR wallpaper manager integration ─────────────────────────────
{
    # 1. wonderwall declared under packages.aur in config/hyprland.yaml
    if grep -qx "wonderwall" < <(yq -r '.packages.aur[]' "${ROOT_DIR}/config/hyprland.yaml" 2>/dev/null); then
        ok
    else
        fail "wonderwall declared under packages.aur in config/hyprland.yaml"
    fi

    # 2. wonderwall.sh exists and is executable
    if [[ -x "${ROOT_DIR}/dotfiles/hypr/scripts/wonderwall.sh" ]]; then
        ok
    else
        fail "wonderwall.sh exists and is executable"
    fi

    # 3. wonderwall.sh --help outputs required commands cleanly
    ww_help="$("${ROOT_DIR}/dotfiles/hypr/scripts/wonderwall.sh" --help 2>&1 || true)"
    for cmd in open apply-latest menu; do
        if grep -q "${cmd}" <<< "${ww_help}"; then
            ok
        else
            fail "wonderwall.sh help documents command '${cmd}'"
        fi
    done

    # 4. wallpaper_picker.sh scans WonderWall download directories
    if grep -q "ktechpit/WonderWall" "${ROOT_DIR}/dotfiles/hypr/scripts/wallpaper_picker.sh"; then
        ok
    else
        fail "wallpaper_picker.sh includes WonderWall download directory"
    fi

    # 5. Hyprland rules, keybinds, and floating_menu integrate WonderWall
    if grep -q "wonderwall" "${ROOT_DIR}/dotfiles/hypr/config/rules.lua"; then
        ok
    else
        fail "rules.lua defines floating window rule for WonderWall"
    fi

    if grep -q "wonderwall.sh" "${ROOT_DIR}/dotfiles/hypr/config/keybinds/personal.lua" && \
       grep -q "wonderwall.sh" "${ROOT_DIR}/dotfiles/hypr/scripts/floating_menu.sh"; then
        ok
    else
        fail "personal.lua and floating_menu.sh integrate wonderwall.sh"
    fi

    # 6. Hyprpaper v0.8+ integration: no legacy preload directives; out-of-tree state persistence
    if ! grep -q "hyprpaper preload" "${ROOT_DIR}/dotfiles/hypr/scripts/wonderwall.sh" \
       "${ROOT_DIR}/dotfiles/hypr/scripts/wallpaper_picker.sh" \
       "${ROOT_DIR}/dotfiles/hypr/scripts/toggle_theme.sh" && \
       ! grep -q "^preload" "${ROOT_DIR}/dotfiles/hypr/hyprpaper.conf"; then
        ok
    else
        fail "scripts and hyprpaper.conf use hyprpaper v0.8+ syntax without legacy preload"
    fi

    # 7. wonderwall.sh apply writes to HYPRPAPER_STATE_FILE out-of-tree cleanly
    ww_state="${TMP_DIR}/hyprpaper-state.conf"
    ww_img="${TMP_DIR}/sample.png"
    printf 'fake' > "${ww_img}"
    HYPRPAPER_STATE_FILE="${ww_state}" "${ROOT_DIR}/dotfiles/hypr/scripts/wonderwall.sh" apply "${ww_img}" >/dev/null 2>&1
    if [[ -f "${ww_state}" ]] && grep -q "path = ${ww_img}" "${ww_state}"; then
        ok
    else
        fail "wonderwall.sh apply persists state to HYPRPAPER_STATE_FILE"
    fi

    # 8. wallpaper_picker.sh uses index selection (-format i) and delegates apply to wonderwall.sh
    if grep -q -- "-format i" "${ROOT_DIR}/dotfiles/hypr/scripts/wallpaper_picker.sh" && \
       grep -q "wonderwall.sh" "${ROOT_DIR}/dotfiles/hypr/scripts/wallpaper_picker.sh"; then
        ok
    else
        fail "wallpaper_picker.sh uses index lookup and delegates to wonderwall.sh"
    fi
}

# ── Core engine improvements: shared YAML, unit resolution, json_escape ──────
{
    # 1. Shared lib/yaml.sh used by both lib/common.sh and modules/core.sh
    if [[ -f "${ROOT_DIR}/lib/yaml.sh" ]] && \
       grep -q "lib/yaml.sh" "${ROOT_DIR}/modules/core.sh" && \
       grep -q "yaml.sh" "${ROOT_DIR}/lib/common.sh"; then
        ok
    else
        fail "lib/yaml.sh shared by both lib/common.sh and modules/core.sh"
    fi

    # 2. json_escape and json_escape_var handle quotes, backslashes, tabs, newlines
    json_ok="$(
        source "${ROOT_DIR}/lib/common.sh" >/dev/null 2>&1
        for sample in "" '"' 'foo"' 'a\b' $'line1\n"line2"\t\\'; do
            esc="$(json_escape "${sample}")"
            var_esc=""
            json_escape_var var_esc "${sample}"
            [[ "${esc}" == "${var_esc}" ]] || { echo "mismatch"; exit 1; }
            printf '{"v":"%s"}\n' "${esc}" | jq -e . >/dev/null || { echo "invalid"; exit 1; }
        done
        echo "OK"
    )"
    assert_eq "OK" "${json_ok}" "json_escape & json_escape_var produce valid JSON on edge inputs"

    # 3. sed fallback path escapes multi-line strings cleanly when jq and python3 are hidden
    NOJQPY_BIN="${TMP_DIR}/nojqpy_bin"
    mkdir -p "${NOJQPY_BIN}"
    for tool in bash sed grep awk cat printf tr; do
        real_path="$(command -v "${tool}" 2>/dev/null)" && ln -sf "${real_path}" "${NOJQPY_BIN}/${tool}"
    done
    sed_ok="$(
        PATH="${NOJQPY_BIN}" bash -c "
            source '${ROOT_DIR}/lib/common.sh' >/dev/null 2>&1
            json_escape \$'first\nsecond\"quote\t\\\\end'
        "
    )"
    if printf '{"v":"%s"}\n' "${sed_ok}" | jq -e . >/dev/null 2>&1; then
        ok
    else
        fail "json_escape sed fallback produces valid multi-line JSON" "got: ${sed_ok}"
    fi

    # 4. resolve_service_unit exists and preserves .timer/.socket suffixes
    res_ok="$(
        source "${ROOT_DIR}/lib/common.sh" >/dev/null 2>&1
        systemctl() {
            if [[ "$1" == "cat" && "$2" == "reflector.timer" ]]; then return 0; fi
            return 1
        }
        resolve_service_unit "reflector" "system"
    )"
    assert_eq "reflector.timer" "${res_ok}" "resolve_service_unit preserves .timer instead of .service"
}

# ── Flatpak, Drift, Backup Pruning, Desktop & Out-of-Tree Theme Cache ────────
{
    # 1. flatpak is allowlisted in fix_cmd_is_safe
    if bash -c "source '${ROOT_DIR}/lib/checks.sh' >/dev/null 2>&1; fix_cmd_is_safe 'flatpak install -y flathub org.mozilla.firefox'" 2>/dev/null; then
        ok
    else
        fail "flatpak is allowlisted in fix_cmd_is_safe"
    fi

    # 2. modules/flatpak.sh defines configure_flatpak_overrides and avoids unsafe pacman | tee
    if grep -q "configure_flatpak_overrides" "${ROOT_DIR}/modules/flatpak.sh" && \
       ! grep -qE 'pacman -S .* \| tee' "${ROOT_DIR}/modules/flatpak.sh"; then
        ok
    else
        fail "modules/flatpak.sh provides overrides and uses run_logged"
    fi

    # 3. check_packages validates declared Flatpak apps
    fp_check_json="$(
        CFG_DIR="${TMP_DIR}/fp_cfg"
        MOCK_BIN="${TMP_DIR}/fp_bin"
        mkdir -p "${CFG_DIR}" "${MOCK_BIN}"
        printf 'packages:\n  pacman: []\n  aur: []\n  flatpak:\n    - com.example.MissingApp\n' > "${CFG_DIR}/base.yaml"
        printf 'packages:\n  pacman: []\n  aur: []\n  flatpak: []\nservices: []\ndotfiles: []\n' > "${CFG_DIR}/hyprland.yaml"
        cat > "${MOCK_BIN}/flatpak" <<'EOF'
#!/usr/bin/env bash
case "$1" in
    remotes) echo "flathub" ;;
    info) exit 1 ;;
    *) exit 0 ;;
esac
EOF
        chmod +x "${MOCK_BIN}/flatpak"
        # Mock pacman so check_packages does not exit early on non-Arch CI runners
        cat > "${MOCK_BIN}/pacman" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
        chmod +x "${MOCK_BIN}/pacman"
        PATH="${MOCK_BIN}:${PATH}" CONFIG_DIR="${CFG_DIR}" bash -c '
            source "'"${ROOT_DIR}"'/lib/common.sh" >/dev/null 2>&1
            source "'"${ROOT_DIR}"'/lib/output.sh" >/dev/null 2>&1
            source "'"${ROOT_DIR}"'/lib/checks.sh" >/dev/null 2>&1
            source "'"${ROOT_DIR}"'/scripts/check/packages.sh" >/dev/null 2>&1
            JSON_OUTPUT=true
            reset_checks
            check_packages
            render_json
        ' 2>/dev/null
    )"
    fp_fix="$(printf '%s' "${fp_check_json}" | jq -r '.checks[] | select(.name=="flatpak_packages") | .suggested_fix // ""' 2>/dev/null || true)"
    if [[ "${fp_fix}" == *"flatpak install -y flathub com.example.MissingApp"* ]]; then
        ok
    else
        fail "check_packages emits flatpak remediation for missing flatpak app" "got: ${fp_fix}"
    fi

    # 4. install.sh documents -y/--yes and -p/--profile
    inst_help="$("${ROOT_DIR}/install.sh" --help 2>&1 || true)"
    if grep -q -- "--yes" <<< "${inst_help}" && grep -q -- "--profile" <<< "${inst_help}"; then
        ok
    else
        fail "install.sh --help documents --yes and --profile"
    fi

    # 5. arch-postinstall drift --json emits valid JSON schema using mocked pacman
    drift_json="$(
        DRIFT_BIN="${TMP_DIR}/drift_bin"
        DRIFT_CFG="${TMP_DIR}/drift_cfg"
        mkdir -p "${DRIFT_BIN}" "${DRIFT_CFG}"
        printf 'packages:\n  pacman:\n    - bash\n  aur: []\n' > "${DRIFT_CFG}/base.yaml"
        printf 'packages:\n  pacman: []\n  aur: []\n' > "${DRIFT_CFG}/hyprland.yaml"
        cat > "${DRIFT_BIN}/pacman" <<'EOF'
#!/usr/bin/env bash
case "$1" in
    -Qqm|-Qqem) printf "my-aur-pkg\n" ;;
    -Qqe) printf "bash\nextra-native-pkg\nmy-aur-pkg\n" ;;
    *) exit 0 ;;
esac
EOF
        chmod +x "${DRIFT_BIN}/pacman"
        PATH="${DRIFT_BIN}:${PATH}" CONFIG_DIR="${DRIFT_CFG}" "${ROOT_DIR}/bin/arch-postinstall" drift --json 2>/dev/null
    )"
    if jq -e '.untracked_pacman == ["extra-native-pkg"] and .untracked_aur == ["my-aur-pkg"]' <<< "${drift_json}" >/dev/null 2>&1; then
        ok
    else
        fail "arch-postinstall drift --json separates untracked pacman & AUR packages" "got: ${drift_json}"
    fi

    # 6. prune_dotfile_backups retains only MAX_DOTFILE_BACKUPS newest directories
    prune_ok="$(
        PH="${TMP_DIR}/prune_home"
        mkdir -p "${PH}"/.config-backup-2026010{1,2,3,4,5}-000000
        touch -d "2026-01-01" "${PH}/.config-backup-20260101-000000"
        touch -d "2026-01-02" "${PH}/.config-backup-20260102-000000"
        touch -d "2026-01-03" "${PH}/.config-backup-20260103-000000"
        touch -d "2026-01-04" "${PH}/.config-backup-20260104-000000"
        touch -d "2026-01-05" "${PH}/.config-backup-20260105-000000"
        HOME="${PH}" MAX_DOTFILE_BACKUPS=3 bash -c "
            source '${ROOT_DIR}/modules/core.sh' >/dev/null 2>&1
            source '${ROOT_DIR}/modules/dotfiles.sh' >/dev/null 2>&1
            prune_dotfile_backups >/dev/null 2>&1
            ls -1d \"\${HOME}\"/.config-backup-* | wc -l
        "
    )"
    assert_eq "3" "${prune_ok}" "prune_dotfile_backups retains newest 3 backups"

    # 7. sync_theme.sh writes active theme files out-of-tree under THEME_CACHE_DIR
    tc_dir="${TMP_DIR}/theme_cache_test"
    XDG_CONFIG_HOME="${TMP_DIR}/xdg_config" XDG_CACHE_HOME="${TMP_DIR}/xdg_cache" THEME_CACHE_DIR="${tc_dir}" \
        bash "${ROOT_DIR}/dotfiles/hypr/scripts/sync_theme.sh" --all >/dev/null 2>&1 || true
    if [[ -s "${tc_dir}/theme.lua" && -s "${tc_dir}/waybar-style.css" && -s "${tc_dir}/swaync-style.css" && -s "${tc_dir}/rofi-colors.rasi" && -s "${tc_dir}/kitty-theme.conf" && -s "${tc_dir}/ohmyposh.omp.json" && -s "${tc_dir}/fish-theme.fish" ]]; then
        ok
    else
        fail "sync_theme.sh populates out-of-tree cache artifacts"
    fi

    # 7b. No static .rasi or alacritty.toml hardcodes optional ~/.cache/arch-theme imports,
    #     and kitty.conf avoids non-relative globinclude paths
    if ! grep -rn "\.cache/arch-theme" "${ROOT_DIR}/dotfiles/rofi/" "${ROOT_DIR}/dotfiles/alacritty/alacritty.toml" 2>/dev/null && \
       ! grep -qE '^[[:space:]]*globinclude[[:space:]]+(/|~|\$)' "${ROOT_DIR}/dotfiles/kitty/kitty.conf"; then
        ok
    else
        fail "rofi/alacritty/kitty static configs avoid missing-cache or non-relative globinclude imports"
    fi

    # 8. power_profile.sh status emits valid JSON and hypridle.conf pauses media on sleep
    pp_json="$("${ROOT_DIR}/dotfiles/hypr/scripts/power_profile.sh" status 2>/dev/null || true)"
    if jq -e '.text and .alt and .tooltip and .class' <<< "${pp_json}" >/dev/null 2>&1 && \
       grep -q "playerctl" "${ROOT_DIR}/dotfiles/hypr/hypridle.conf"; then
        ok
    else
        fail "power_profile.sh JSON output and hypridle media pause configured"
    fi

    # 9. Pre-flight checklist passes on clean inputs, detects blockers, and hooks into install.sh
    touch "${TMP_DIR}/arch-release" "${TMP_DIR}/db.lck"
    mkdir -p "${TMP_DIR}/cl_home/.config"
    cl_ok_out="$(HOME="${TMP_DIR}/cl_home" ARCH_RELEASE_FILE="${TMP_DIR}/arch-release" CHECKLIST_DISK_PATH="${ROOT_DIR}" \
        bash "${ROOT_DIR}/scripts/checklist.sh" --mode dotfiles --profile hyprland 2>&1 || true)"
    if grep -q "Pre-Flight Checklist" <<< "${cl_ok_out}" && \
       grep -q "Dotfiles impact" <<< "${cl_ok_out}" && \
       grep -q "0 blockers" <<< "${cl_ok_out}"; then
        ok
    else
        fail "scripts/checklist.sh passes cleanly in dotfiles mode"
    fi

    cl_block_rc=0
    cl_block_out="$(HOME="${TMP_DIR}/cl_home" ARCH_RELEASE_FILE="${TMP_DIR}/arch-release" \
        PACMAN_DB_LOCK="${TMP_DIR}/db.lck" CHECKLIST_SKIP_NET=true CHECKLIST_DISK_PATH="${ROOT_DIR}" \
        bash "${ROOT_DIR}/scripts/checklist.sh" --mode full --profile hyprland 2>&1)" || cl_block_rc=$?
    if [[ ${cl_block_rc} -ne 0 ]] && grep -q "Pacman DB lock" <<< "${cl_block_out}"; then
        ok
    else
        fail "scripts/checklist.sh aborts non-zero when a pacman DB lock blocker exists"
    fi

    if grep -q 'run_preflight_checklist' "${ROOT_DIR}/install.sh" && \
       grep -q '\[y/N/p\]' "${ROOT_DIR}/install.sh"; then
        ok
    else
        fail "install.sh runs run_preflight_checklist and offers [y/N/p] preview confirm prompt"
    fi

    # 10. All light themes (Waybar, SwayNC, Rofi, Kitty, Alacritty) & Waybar tooltips meet WCAG AA (>= 4.5:1)
    if ! grep -q 'color:[[:space:]]*white;' < <(grep -A3 '#custom-power:hover' "${ROOT_DIR}/dotfiles/waybar/style.css"); then
        ok
    else
        fail "waybar style.css #custom-power:hover avoids hardcoded white text on light themes"
    fi

    if grep -q 'theme_mode' "${ROOT_DIR}/dotfiles/waybar/scripts/clipboard.sh" && \
       grep -q 'theme_mode' "${ROOT_DIR}/dotfiles/hypr/scripts/keep_awake.sh"; then
        ok
    else
        fail "Waybar tooltip scripts adapt Pango foreground colors for light mode"
    fi

    if command -v python3 &>/dev/null; then
        wcag_ok="$(ROOT_DIR="${ROOT_DIR}" python3 - <<'PYEOF'
import glob, os, re, sys

def parse(v):
    v = v.strip().strip('"').strip("'")
    if v.startswith("#") and len(v) == 7:
        return (int(v[1:3],16), int(v[3:5],16), int(v[5:7],16), 1.0)
    m = re.match(r"rgba?\(\s*([0-9.]+)\s*,\s*([0-9.]+)\s*,\s*([0-9.]+)(?:\s*,\s*([0-9.]+))?\s*\)", v)
    return (float(m.group(1)), float(m.group(2)), float(m.group(3)), float(m.group(4)) if m.group(4) else 1.0) if m else None

def blend(f, b):
    a = f[3]
    return (f[0]*a + b[0]*(1-a), f[1]*a + b[1]*(1-a), f[2]*a + b[2]*(1-a), 1.0)

def lum(c):
    ch = lambda v: (v/255.0)/12.92 if (v/255.0) <= 0.03928 else (((v/255.0)+0.055)/1.055)**2.4
    return 0.2126*ch(c[0]) + 0.7152*ch(c[1]) + 0.0722*ch(c[2])

def cr(c1, c2):
    l1, l2 = lum(c1), lum(c2)
    return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)

root = os.environ["ROOT_DIR"]

# Waybar light CSS
wb_req = ["bg-bar", "bg-module", "bg-hover", "bg-active", "foreground", "foreground-dim", "text", "subtext0",
          "accent-blue", "accent-cyan", "accent-purple", "accent-green", "accent-red", "accent-orange"]
wb_txt = ["foreground", "foreground-dim", "text", "subtext0",
          "accent-blue", "accent-cyan", "accent-purple", "accent-green", "accent-red", "accent-orange"]
for p in sorted(glob.glob(os.path.join(root, "dotfiles/waybar/colors*light*.css"))):
    d = {m.group(1): parse(m.group(2)) for m in re.finditer(r"@define-color\s+([a-zA-Z0-9_-]+)\s+([^;]+);", open(p).read()) if parse(m.group(2))}
    if any(d.get(k) is None for k in wb_req):
        print(f"MISSING:waybar:{os.path.basename(p)}"); sys.exit(1)
    bw, bm = blend(d["bg-bar"], (255,255,255,1)), blend(d["bg-bar"], (128,128,128,1))
    for k in wb_txt:
        if min(cr(blend(d[k], bw), bw), cr(blend(d[k], bm), bm)) < 4.5:
            print(f"LOW:waybar:{os.path.basename(p)}:{k}"); sys.exit(1)

# SwayNC light CSS
for p in sorted(glob.glob(os.path.join(root, "dotfiles/swaync/colors*light*.css"))):
    d = {m.group(1): parse(m.group(2)) for m in re.finditer(r"@define-color\s+([a-zA-Z0-9_-]+)\s+([^;]+);", open(p).read()) if parse(m.group(2))}
    bw, bm = blend(d["cc-bg"], (255,255,255,1)), blend(d["cc-bg"], (128,128,128,1))
    for k in ["text-color", "text-muted", "accent-blue", "accent-cyan", "accent-purple", "accent-green", "accent-red", "accent-orange"]:
        if min(cr(blend(d[k], bw), bw), cr(blend(d[k], bm), bm)) < 4.5:
            print(f"LOW:swaync:{os.path.basename(p)}:{k}"); sys.exit(1)

# Rofi light .rasi
for p in sorted(glob.glob(os.path.join(root, "dotfiles/rofi/colors*light*.rasi"))):
    d = {}
    for line in open(p):
        m = re.match(r"\s*([a-zA-Z0-9_-]+)\s*:\s*([^;]+);", line)
        if m:
            v = parse(m.group(2))
            if v: d[m.group(1)] = v
    bw, bm = blend(d["background"], (255,255,255,1)), blend(d["background"], (128,128,128,1))
    for k in ["foreground", "foreground-dim", "accent", "selected", "cyan", "purple", "green", "red", "orange"]:
        if min(cr(blend(d[k], bw), bw), cr(blend(d[k], bm), bm)) < 4.5:
            print(f"LOW:rofi:{os.path.basename(p)}:{k}"); sys.exit(1)
    if cr(blend(d["background"], d["selected"]), d["selected"]) < 4.5:
        print(f"LOW:rofi:{os.path.basename(p)}:selected_bg"); sys.exit(1)

# Kitty light .conf
for p in sorted(glob.glob(os.path.join(root, "dotfiles/kitty/*light*.conf"))):
    d = {line.strip().split()[0]: parse(line.strip().split()[1])
         for line in open(p) if len(line.strip().split()) == 2 and line.strip().split()[1].startswith("#")}
    bg = d["background"]
    for k in ["foreground", "color0", "color1", "color2", "color3", "color4", "color5", "color6", "color8", "color9", "color10", "color11", "color12", "color13", "color14"]:
        if cr(d[k], bg) < 4.5:
            print(f"LOW:kitty:{os.path.basename(p)}:{k}"); sys.exit(1)

# Alacritty light .toml
for p in sorted(glob.glob(os.path.join(root, "dotfiles/alacritty/themes/*light*.toml"))):
    s = open(p).read()
    bg = parse(re.search(r"\[colors\.primary\][^\[]*background\s*=\s*['\"](#[0-9a-fA-F]{6})['\"]", s).group(1))
    fg = parse(re.search(r"\[colors\.primary\][^\[]*foreground\s*=\s*['\"](#[0-9a-fA-F]{6})['\"]", s).group(1))
    if cr(fg, bg) < 4.5:
        print(f"LOW:alacritty:{os.path.basename(p)}:fg"); sys.exit(1)
    for m in re.finditer(r"^\s*(black|red|green|yellow|blue|magenta|cyan)\s*=\s*['\"](#[0-9a-fA-F]{6})['\"]", s, re.M):
        if cr(parse(m.group(2)), bg) < 4.5:
            print(f"LOW:alacritty:{os.path.basename(p)}:{m.group(1)}"); sys.exit(1)

# Oh My Posh light palette (latte.omp.json)
import json
omp = json.load(open(os.path.join(root, "dotfiles/ohmyposh/latte.omp.json")))["palette"]
base_c, txt_c = parse(omp["base"]), parse(omp["text"])
for k in ["blue", "sapphire", "teal", "green", "yellow", "peach", "maroon", "red", "mauve"]:
    if cr(base_c, parse(omp[k])) < 4.5:
        print(f"LOW:ohmyposh:latte:{k}"); sys.exit(1)
for sfc in ["surface0", "surface1"]:
    if cr(txt_c, parse(omp[sfc])) < 4.5:
        print(f"LOW:ohmyposh:latte:{sfc}"); sys.exit(1)

print("OK")
PYEOF
        )"
        assert_eq "OK" "${wcag_ok}" "All light themes (Waybar/SwayNC/Rofi/Kitty/Alacritty/OhMyPosh) meet WCAG AA contrast"
    fi

    # 11. Fish light theme hook overrides dark universal colors when theme_mode=light
    if command -v fish &>/dev/null; then
        mkdir -p "${TMP_DIR}/fish_cache" "${TMP_DIR}/fish_data" "${TMP_DIR}/fish_cfg"
        printf 'light\n' > "${TMP_DIR}/fish_cache/theme_mode"
        printf 'default\n' > "${TMP_DIR}/fish_cache/theme_scheme"
        fish_light_vals="$(XDG_CACHE_HOME="${TMP_DIR}/fish_cache" XDG_DATA_HOME="${TMP_DIR}/fish_data" XDG_CONFIG_HOME="${TMP_DIR}/fish_cfg" \
            fish -c "set -g fish_color_command '#71f79f'; source '${ROOT_DIR}/dotfiles/fish/conf.d/aliases.fish'; source '${ROOT_DIR}/dotfiles/fish/conf.d/theme.fish'; printf '%s|%s|%s' \"\$fish_color_command\" \"\$fish_color_normal\" \"\$fish_color_autosuggestion\"" 2>/dev/null || true)"
        assert_eq "#0052a8|#18181b|#4b5563" "${fish_light_vals}" "Fish theme hook sets dark command/normal/autosuggestion colors in light mode"
    fi

    # 12. glow package, keybinding guide & user manuals integration
    if grep -qx "glow" < <(yq -r '.packages.pacman[]' "${ROOT_DIR}/config/hyprland.yaml"); then
        ok
    else
        fail "config/hyprland.yaml declares glow under packages.pacman"
    fi

    manuals_list="$("${ROOT_DIR}/dotfiles/hypr/scripts/manuals.sh" --list 2>&1 || true)"
    if [[ -s "${ROOT_DIR}/dotfiles/hypr/manuals/keybindings.md" && \
          -s "${ROOT_DIR}/dotfiles/hypr/manuals/user-manual.md" && \
          -s "${ROOT_DIR}/dotfiles/hypr/manuals/theming-wallpapers.md" && \
          -s "${ROOT_DIR}/dotfiles/hypr/manuals/cli-and-tui-guide.md" ]] && \
       grep -q "keybindings.md" <<< "${manuals_list}" && \
       grep -q "manuals.sh keybindings" "${ROOT_DIR}/dotfiles/hypr/config/keybinds/personal.lua" && \
       grep -q "manuals.sh" "${ROOT_DIR}/dotfiles/hypr/scripts/floating_menu.sh" && \
       grep -q "glow|" "${ROOT_DIR}/dotfiles/hypr/scripts/tui_app.sh"; then
        ok
    else
        fail "User manuals, manuals.sh, keybinds, Control Center, and TUI hub wired properly"
    fi

    if command -v glow &>/dev/null; then
        mkdir -p "${TMP_DIR}/glow_cfg"
        if XDG_CONFIG_HOME="${TMP_DIR}/glow_cfg" glow -s light -w 80 "${ROOT_DIR}/dotfiles/hypr/manuals/keybindings.md" >/dev/null 2>&1; then
            ok
        else
            fail "glow renders keybindings.md cleanly in light mode"
        fi
    fi

    # 13. Pristine stock pacman.conf triggers UPDATE (not NOOP); tuned pacman.conf triggers NOOP
    cat > "${TMP_DIR}/stock_pacman.conf" << 'PACMAN_STOCK'
[options]
#Color
#ParallelDownloads = 5
#VerbosePkgLists
PACMAN_STOCK
    cat > "${TMP_DIR}/tuned_pacman.conf" << 'PACMAN_TUNED'
[options]
Color
ILoveCandy
ParallelDownloads = 5
VerbosePkgLists
PACMAN_TUNED
    pacman_plan_ok="$(
        set +u
        source "${ROOT_DIR}/lib/common.sh" >/dev/null 2>&1
        source "${ROOT_DIR}/lib/checks.sh" >/dev/null 2>&1
        source "${ROOT_DIR}/lib/planner.sh" >/dev/null 2>&1
        PACMAN_CONF_PATH="${TMP_DIR}/stock_pacman.conf"
        export PACMAN_CONF_PATH
        PLAN_RECORDS=(); PLAN_TOTAL=0; PLAN_CHANGES=0; PLAN_SATISFIED=0; PLAN_SKIPPED=0; PLAN_SAFE=0; PLAN_CAUTION=0; PLAN_DESTRUCTIVE=0
        plan_discover_system "${ROOT_DIR}/config/base.yaml"
        stock_op=""
        for rec in "${PLAN_RECORDS[@]}"; do
            IFS="${CHECK_FIELD_SEP}" read -r op sub res _ <<< "${rec}"
            [[ "${res}" == "pacman configuration" ]] && stock_op="${op}"
        done
        PACMAN_CONF_PATH="${TMP_DIR}/tuned_pacman.conf"
        export PACMAN_CONF_PATH
        PLAN_RECORDS=(); PLAN_TOTAL=0; PLAN_CHANGES=0; PLAN_SATISFIED=0; PLAN_SKIPPED=0; PLAN_SAFE=0; PLAN_CAUTION=0; PLAN_DESTRUCTIVE=0
        plan_discover_system "${ROOT_DIR}/config/base.yaml"
        tuned_op=""
        for rec in "${PLAN_RECORDS[@]}"; do
            IFS="${CHECK_FIELD_SEP}" read -r op sub res _ <<< "${rec}"
            [[ "${res}" == "pacman configuration" ]] && tuned_op="${op}"
        done
        printf '%s|%s' "${stock_op}" "${tuned_op}"
    )"
    assert_eq "UPDATE|NOOP" "${pacman_plan_ok}" "Planner classifies pristine pacman.conf as UPDATE and tuned as NOOP"

    # 14. Zero duplicate hl.bind() key chords across Hyprland keybind Lua files
    dup_binds="$(grep -h 'hl\.bind(' "${ROOT_DIR}/dotfiles/hypr/config/keybinds/"*.lua | sed -E 's/.*hl\.bind\(([^,]+),.*/\1/' | tr -d ' ' | sort | uniq -d)"
    assert_eq "" "${dup_binds}" "No duplicate Hyprland keybindings across keybinds/*.lua"

    # 15. Shared lib_ui.sh sources cleanly and fish/config.fish avoids duplicate vfox calls
    if bash -c "source '${ROOT_DIR}/dotfiles/hypr/scripts/lib_ui.sh'; declare -F launch_term >/dev/null && declare -F rofi_dmenu_themed >/dev/null" && \
       ! grep -q 'vfox activate fish' "${ROOT_DIR}/dotfiles/fish/config.fish"; then
        ok
    else
        fail "lib_ui.sh provides shared UI helpers and fish/config.fish avoids duplicate vfox calls"
    fi

    # 16. Menu scripts and Rofi themes use consistent Nerd Font glyphs & fonts (no Color Emojis or non-Nerd fallbacks)
    if ! grep -rnE '🎨|📡|📦|💻|📚|⚡|🔄|🌑|☀️' \
            "${ROOT_DIR}/dotfiles/hypr/scripts/floating_menu.sh" \
            "${ROOT_DIR}/dotfiles/hypr/scripts/tui_app.sh" \
            "${ROOT_DIR}/dotfiles/hypr/scripts/manuals.sh" \
            "${ROOT_DIR}/dotfiles/hypr/scripts/theme_picker.sh" \
            "${ROOT_DIR}/dotfiles/hypr/scripts/power_profile.sh" \
            "${ROOT_DIR}/dotfiles/hypr/scripts/wonderwall.sh" >/dev/null 2>&1 && \
       ! grep -qE '^  Preview Theme Colors|"  Preview Theme Colors' "${ROOT_DIR}/dotfiles/hypr/scripts/floating_menu.sh" && \
       ! grep -qE '" Catppuccin|^ Tokyo Night' "${ROOT_DIR}/dotfiles/hypr/scripts/theme_picker.sh" && \
       ! grep -rnE 'font:[[:space:]]*"(JetBrains Mono[^a-zA-Z]|JetBrainsMono Nerd Font Mono)' "${ROOT_DIR}/dotfiles/rofi/"*.rasi >/dev/null 2>&1; then
        ok
    else
        fail "Menu scripts and Rofi themes use consistent Nerd Font glyphs and JetBrainsMono Nerd Font families"
    fi

    # 17. Installation automation: setup_kwallet self-sources core.sh; streaming run_logged; btrfs uses sudo
    if grep -q "modules/core.sh" "${ROOT_DIR}/scripts/setup_kwallet.sh" && \
       bash -c 'LOG_FILE="/dev/null"; source "'"${ROOT_DIR}"'/modules/core.sh" >/dev/null 2>&1; declare -F start_sudo_keepalive >/dev/null && declare -F record_install_warning >/dev/null'; then
        ok
    else
        fail "setup_kwallet.sh sources core.sh and core.sh provides keepalive & warning helpers"
    fi

    if ! grep -qE 'run_logged (pacman|btrfs|snapper)' "${ROOT_DIR}/modules/btrfs.sh" && \
       grep -q 'run_logged sudo pacman' "${ROOT_DIR}/modules/btrfs.sh" && \
       grep -q 'run_logged sudo snapper' "${ROOT_DIR}/modules/btrfs.sh"; then
        ok
    else
        fail "modules/btrfs.sh prefixes sudo on pacman, btrfs, and snapper calls"
    fi

    # 18. Unattended shell/curl safety and install.sh profile validation & ordering
    if grep -q 'sudo chsh -s' "${ROOT_DIR}/modules/users.sh" && \
       grep -q 'sudo chsh -s' "${ROOT_DIR}/scripts/setup_fish.sh" && \
       grep -q 'curl -fsSL' "${ROOT_DIR}/scripts/setup_fish.sh"; then
        ok
    else
        fail "users.sh and setup_fish.sh use non-interactive sudo chsh and curl -fsSL"
    fi

    inst_bad_prof=0
    "${ROOT_DIR}/install.sh" --profile nonexistent_profile_xyz >/dev/null 2>&1 || inst_bad_prof=$?
    assert_eq "3" "${inst_bad_prof}" "install.sh --profile unknown fails fast with exit 3"

    inst_help2="$("${ROOT_DIR}/install.sh" --help 2>&1 || true)"
    shell_full_line="$(grep -n 'setup_system_shell' "${ROOT_DIR}/install.sh" | head -n 1 | cut -d: -f1)"
    prof_full_line="$(grep -n 'setup_\${PROFILE}' "${ROOT_DIR}/install.sh" | head -n 1 | cut -d: -f1)"
    if grep -q -- '--skip-update' <<< "${inst_help2}" && \
       grep -q -- '--skip-checklist' <<< "${inst_help2}" && \
       [[ -n "${shell_full_line}" && -n "${prof_full_line}" && "${shell_full_line}" -gt "${prof_full_line}" ]]; then
        ok
    else
        fail "install.sh documents skip flags and runs setup_system_shell after profile dotfiles in full mode"
    fi

    # 19. Hyprland init loads user_overrides safely and profile guards headless gsettings
    if grep -q 'pcall(require, "config.keybinds.user_overrides")' "${ROOT_DIR}/dotfiles/hypr/config/keybinds/init.lua" && \
       grep -q 'dbus-run-session' "${ROOT_DIR}/profiles/hyprland.sh"; then
        ok
    else
        fail "keybinds/init.lua pcalls user_overrides and profiles/hyprland.sh guards headless gsettings"
    fi

    # 20. AUR batch failure triggers per-package retry and records partial failures
    aur_retry_out="$(
        AUR_BIN="${TMP_DIR}/aur_bin"
        AUR_CFG="${TMP_DIR}/aur_cfg.yaml"
        mkdir -p "${AUR_BIN}"
        printf 'packages:\n  pacman: []\n  aur:\n    - good-aur\n    - broken-aur\n' > "${AUR_CFG}"
        cat > "${AUR_BIN}/yay" <<'EOF'
#!/usr/bin/env bash
if [[ "$1" == "-Q" ]]; then
    exit 1
fi
for arg in "$@"; do
    [[ "${arg}" == "broken-aur" ]] && exit 1
done
exit 0
EOF
        chmod +x "${AUR_BIN}/yay"
        PATH="${AUR_BIN}:${PATH}" LOG_DIR="${TMP_DIR}/aur_logs" bash -c "
            source '${ROOT_DIR}/modules/core.sh' >/dev/null 2>&1
            source '${ROOT_DIR}/modules/packages.sh' >/dev/null 2>&1
            LOG_FILE='${TMP_DIR}/aur_install.log'
            install_packages_from_config '${AUR_CFG}' >/dev/null 2>&1
            printf '%s|%s' \"\${#INSTALL_WARNINGS[@]}\" \"\${INSTALL_WARNINGS[0]:-}\"
        "
    )"
    if [[ "${aur_retry_out}" == *"1|AUR failed: broken-aur"* ]]; then
        ok
    else
        fail "packages.sh isolates broken AUR package via per-package retry and logs warning" "got: ${aur_retry_out}"
    fi

    # 21. Stage 1: fix_cmd_is_safe rejects sudo bypasses & lone &, preserves multi-line CHECKS_RESULTS, and standalone drift.sh loads cleanly
    if ! bash -c "source '${ROOT_DIR}/lib/checks.sh' >/dev/null 2>&1; fix_cmd_is_safe 'sudo sh -c id'" && \
       ! bash -c "source '${ROOT_DIR}/lib/checks.sh' >/dev/null 2>&1; fix_cmd_is_safe 'sudo rm -rf /tmp/x'" && \
       ! bash -c "source '${ROOT_DIR}/lib/checks.sh' >/dev/null 2>&1; fix_cmd_is_safe 'sudo systemctl restart foo && sudo systemctl restart bar &'" && \
       bash -c "source '${ROOT_DIR}/lib/checks.sh' >/dev/null 2>&1; fix_cmd_is_safe 'sudo pacman -S --needed --noconfirm ufw && sudo ufw allow OpenSSH && sudo ufw default deny incoming && sudo ufw --force enable'"; then
        ok
    else
        fail "fix_cmd_is_safe rejects sudo/rm/trailing-& bypasses and allows SSH-safe UFW remediation"
    fi

    ml_json="$(
        source "${ROOT_DIR}/lib/checks.sh" >/dev/null 2>&1
        JSON_OUTPUT=true
        reset_checks
        warn "test" "multiline" "line1" $'det1\ndet2' "sudo true" "exp" "cur"
        render_json
    )"
    if jq -e '.checks[0].suggested_fix == "sudo true" and (.checks[0].details | contains("det2"))' <<< "${ml_json}" >/dev/null 2>&1; then
        ok
    else
        fail "Multi-line CHECKS_RESULTS fields preserve suggested_fix and details intact" "got: ${ml_json}"
    fi

    if bash -uc "source '${ROOT_DIR}/lib/drift.sh' >/dev/null 2>&1; declare -p C_BOLD >/dev/null"; then
        ok
    else
        fail "lib/drift.sh loads output colors safely when sourced standalone under set -u"
    fi

    # 22. Stage 2: filesystem RO check ignores errors=remount-ro, maintenance handles 'M' suffix, bluetooth uses grep -qi, security allows OpenSSH
    ro_out="$(
        RO_BIN="${TMP_DIR}/ro_bin"
        mkdir -p "${RO_BIN}"
        cat > "${RO_BIN}/findmnt" <<'EOF'
#!/usr/bin/env bash
if [[ "$*" == *"TARGET,FSTYPE,OPTIONS"* ]]; then
    printf '/ ext4 rw,relatime,errors=remount-ro\n/mnt/bad ext4 ro,relatime\n'
else
    printf '/\n'
fi
EOF
        cat > "${RO_BIN}/df" <<'EOF'
#!/usr/bin/env bash
printf 'Filesystem 1024-blocks Used Available Capacity Mounted on\n/dev/sda1 1000 100 900 10%% /\n'
EOF
        chmod +x "${RO_BIN}/findmnt" "${RO_BIN}/df"
        PATH="${RO_BIN}:${PATH}" bash -c "
            source '${ROOT_DIR}/lib/common.sh' >/dev/null 2>&1
            source '${ROOT_DIR}/lib/checks.sh' >/dev/null 2>&1
            source '${ROOT_DIR}/scripts/check/filesystem.sh' >/dev/null 2>&1
            JSON_OUTPUT=true
            reset_checks
            health_filesystem
            render_json
        " 2>/dev/null
    )"
    ro_cur="$(printf '%s' "${ro_out}" | jq -r '.checks[] | select(.name=="readonly_mounts") | .current // ""' 2>/dev/null || true)"
    assert_eq "read-only (/mnt/bad)" "${ro_cur}" "health_filesystem flags real ro mount and ignores errors=remount-ro"

    j_out="$(
        J_BIN="${TMP_DIR}/j_bin"
        mkdir -p "${J_BIN}"
        cat > "${J_BIN}/journalctl" <<'EOF'
#!/usr/bin/env bash
echo "Archived and active journals take up 650.5M in the file system."
EOF
        chmod +x "${J_BIN}/journalctl"
        PATH="${J_BIN}:${PATH}" bash -c "
            source '${ROOT_DIR}/lib/common.sh' >/dev/null 2>&1
            source '${ROOT_DIR}/lib/checks.sh' >/dev/null 2>&1
            source '${ROOT_DIR}/scripts/check/maintenance.sh' >/dev/null 2>&1
            JSON_OUTPUT=true
            reset_checks
            health_maintenance
            render_json
        " 2>/dev/null
    )"
    j_stat="$(printf '%s' "${j_out}" | jq -r '.checks[] | select(.name=="journal_size") | .status // ""' 2>/dev/null || true)"
    assert_eq "INFO" "${j_stat}" "health_maintenance parses journalctl 650.5M without trailing B (not 0B PASS)"

    if grep -q 'rfkill list bluetooth.*grep -qi "bluetooth"' "${ROOT_DIR}/scripts/check/bluetooth.sh" && \
       grep -q 'ufw allow OpenSSH' "${ROOT_DIR}/scripts/check/security.sh"; then
        ok
    else
        fail "bluetooth.sh uses case-insensitive rfkill match and security.sh firewall fix preserves SSH"
    fi

    # 23. Stage 3 & 4: screenrecord >15c process match, negative cursor coords, OCR Pango escaping, Waybar tokens, Alacritty sync & kitty clean
    if ! grep -q 'pgrep -x "gpu-screen-recorder"' "${ROOT_DIR}/dotfiles/hypr/scripts/screenrecord.sh" && \
       grep -q '(-?\[0-9\]+)' "${ROOT_DIR}/dotfiles/hypr/scripts/screenshot.sh" && \
       grep -q '(-?\[0-9\]+)' "${ROOT_DIR}/dotfiles/hypr/scripts/ocr_extract.sh" && \
       grep -q 'safe_preview' "${ROOT_DIR}/dotfiles/hypr/scripts/ocr_extract.sh"; then
        ok
    else
        fail "capture scripts handle gpu-screen-reco 15c limit, negative monitor offsets, and Pango escaping"
    fi

    waybar_tokens_ok=true
    for css_f in "${ROOT_DIR}"/dotfiles/waybar/colors*.css; do
        for tok in accent-cyan bg-active bg-hover foreground-dim; do
            grep -q "@define-color ${tok}" "${css_f}" || { waybar_tokens_ok=false; break 2; }
        done
    done
    alacritty_dark_ok=true
    for toml_f in "${ROOT_DIR}"/dotfiles/alacritty/themes/*-dark.toml; do
        grep -q '\[colors\.cursor\]' "${toml_f}" && grep -q '\[colors\.selection\]' "${toml_f}" || { alacritty_dark_ok=false; break; }
    done
    if [[ "${waybar_tokens_ok}" == true && "${alacritty_dark_ok}" == true ]] && \
       grep -q 'runtime-theme.toml' "${ROOT_DIR}/dotfiles/alacritty/alacritty.toml" && \
       grep -q 'runtime-theme.toml' "${ROOT_DIR}/.gitignore"; then
        ok
    else
        fail "Waybar themes, Alacritty dark presets, and Alacritty runtime theme sync are complete"
    fi

    # 24. Theme icons & full per-scheme colors across Rofi, Hyprlock, Fish, OhMyPosh, and Theme Picker
    tp_rendered="$(
        CURRENT_MODE=dark ACTIVE_SCHEME=catppuccin bash -c '
            eval "$(sed -n "/^format_scheme_row/,/^ROFI_COLOR_ARGS/p" "'"${ROOT_DIR}"'/dotfiles/hypr/scripts/theme_picker.sh" | head -n -2)"
            printf "%b\n" "$options"
        ' 2>/dev/null || true
    )"
    if ! grep -rn 'Slot-Beauty-Dark-Icons' "${ROOT_DIR}/dotfiles/rofi/" >/dev/null 2>&1 && \
       grep -q 'format_scheme_row' "${ROOT_DIR}/dotfiles/hypr/scripts/theme_picker.sh" && \
       ! grep -q '●</span><span' "${ROOT_DIR}/dotfiles/hypr/scripts/theme_picker.sh" && \
       grep -q -- '-markup-rows' "${ROOT_DIR}/dotfiles/hypr/scripts/theme_picker.sh" && \
       ! grep -qE '&([^a]|a[^m]|am[^p]|amp[^;])' <<< "${tp_rendered}" && \
       grep -q 'Rosé Pine' <<< "${tp_rendered}"; then
        ok
    else
        fail "Rofi drops missing Slot-Beauty icon reference and theme_picker emits valid Pango markup"
    fi

    theme_matrix_ok=true
    for s in catppuccin tokyonight gruvbox everforest nord rose-pine glassmorphism; do
        for m in dark light; do
            [[ -s "${ROOT_DIR}/dotfiles/hypr/hyprlock-colors-${s}-${m}.conf" ]] || { theme_matrix_ok=false; break 2; }
            jq -e --arg k "${s}-${m}" '.[$k] != null' "${ROOT_DIR}/dotfiles/ohmyposh/palettes.json" >/dev/null 2>&1 || { theme_matrix_ok=false; break 2; }
            if [[ "${s}" != "catppuccin" ]]; then
                [[ -s "${ROOT_DIR}/dotfiles/fish/themes/${s}-${m}.fish" ]] || { theme_matrix_ok=false; break 2; }
            fi
        done
    done
    if [[ "${theme_matrix_ok}" == true ]]; then
        ok
    else
        fail "All 7 schemes x 2 modes exist for Hyprlock, OhMyPosh palettes.json, and Fish"
    fi

    sync_gruv_cache="${TMP_DIR}/gruv_cache"
    sync_gruv_xdg="${TMP_DIR}/gruv_xdg"
    sync_gruv_cfg="${TMP_DIR}/gruv_cfg"
    mkdir -p "${sync_gruv_xdg}"
    printf 'light\n' > "${sync_gruv_xdg}/theme_mode"
    printf 'gruvbox\n' > "${sync_gruv_xdg}/theme_scheme"
    XDG_CACHE_HOME="${sync_gruv_xdg}" XDG_CONFIG_HOME="${sync_gruv_cfg}" THEME_CACHE_DIR="${sync_gruv_cache}" \
        bash "${ROOT_DIR}/dotfiles/hypr/scripts/sync_theme.sh" --all >/dev/null 2>&1 || true
    gruv_rofi_icon="$(grep -oE 'icon-theme:[[:space:]]*"[^"]+"' "${sync_gruv_cache}/rofi-colors.rasi" 2>/dev/null || true)"
    gruv_omp_blue="$(jq -r '.palette.blue // ""' "${sync_gruv_cache}/ohmyposh.omp.json" 2>/dev/null || true)"
    if [[ -n "${gruv_rofi_icon}" && "${gruv_omp_blue}" == "#075c6e" ]] && \
       grep -q '7c5600' "${sync_gruv_cache}/fish-theme.fish" && \
       grep -q 'rgba(251, 241, 199' "${sync_gruv_cache}/hyprlock-colors.conf"; then
        ok
    else
        fail "sync_theme.sh applies per-scheme icon-theme, OhMyPosh, Fish, and Hyprlock colors cleanly" \
             "rofi=${gruv_rofi_icon}, omp=${gruv_omp_blue}"
    fi

    # 25. Waybar Minimal & Pro modes: configs, Arch-icon toggle, Appearance menu, theme sync persistence
    wb_mode_script="${ROOT_DIR}/dotfiles/waybar/scripts/waybar_mode.sh"
    wb_min_cfg="${ROOT_DIR}/dotfiles/waybar/config-minimal.jsonc"
    wb_min_css="${ROOT_DIR}/dotfiles/waybar/style-minimal.css"
    wb_pro_cfg="${ROOT_DIR}/dotfiles/waybar/config.jsonc"
    if [[ -x "${wb_mode_script}" && -s "${wb_min_cfg}" && -s "${wb_min_css}" ]] && \
       jq -e '."modules-left" == ["custom/arch","hyprland/workspaces"] and ."modules-center" == ["clock"] and ."modules-right" == ["pulseaudio","network","battery","custom/notification","custom/power"] and .height == 40 and ."custom/arch"."on-click-right" == "~/.config/waybar/scripts/waybar_mode.sh toggle" and (.clock."on-click-right" == null)' "${wb_min_cfg}" >/dev/null 2>&1 && \
       grep -q 'waybar_mode\.sh toggle' < <(awk '/^  "custom\/arch": \{/,/^  \},?$/' "${wb_pro_cfg}") && \
       ! grep -q 'waybar_mode\.sh' < <(awk '/^  "clock": \{/,/^  \},?$/' "${wb_pro_cfg}") && \
       grep -q 'Waybar Mode' "${ROOT_DIR}/dotfiles/hypr/scripts/floating_menu.sh" && \
       grep -q 'waybar_mode\.sh launch' "${ROOT_DIR}/dotfiles/hypr/config/autostart.lua"; then
        ok
    else
        fail "Waybar minimal config/style, Arch icon right-click toggles, Appearance menu, and autostart hook configured"
    fi

    wb_mode_cache="${TMP_DIR}/wb_mode_cache"
    wb_theme_cache="${TMP_DIR}/wb_theme_cache"
    wb_empty_cfg="${TMP_DIR}/wb_empty_cfg"
    mkdir -p "${wb_mode_cache}" "${wb_theme_cache}"
    wb_cycle="$(
        XDG_CACHE_HOME="${wb_mode_cache}" XDG_CONFIG_HOME="${wb_empty_cfg}" THEME_CACHE_DIR="${wb_theme_cache}" bash -c "
            s0=\$('${wb_mode_script}' status)
            '${wb_mode_script}' toggle >/dev/null
            s1=\$('${wb_mode_script}' status)
            p1=\$(basename \"\$('${wb_mode_script}' config-path)\")
            '${wb_mode_script}' toggle >/dev/null
            s2=\$('${wb_mode_script}' status)
            '${wb_mode_script}' minimal >/dev/null
            has_min=no
            grep -q 'Waybar Minimal Mode Overrides' '${wb_theme_cache}/waybar-style.css' 2>/dev/null && has_min=yes
            printf '%s|%s|%s|%s|%s' \"\$s0\" \"\$s1\" \"\$p1\" \"\$s2\" \"\$has_min\"
        " 2>/dev/null || true
    )"
    assert_eq "pro|minimal|config-minimal.jsonc|pro|yes" "${wb_cycle}" \
        "waybar_mode.sh toggles pro <-> minimal and sync_theme appends style-minimal.css"

    # 26. SwayNC & Waybar hardening: strict JSON, grouping, layer rules, dark theme tokens
    sw_cfg="${ROOT_DIR}/dotfiles/swaync/config.json"
    if jq -e '."notification-grouping" == true and ."relative-timestamps" == true and (."widget-config"."buttons-grid".actions | map(.label) | any(contains("Mute Mic")) and any(contains("Bar Mode")))' "${sw_cfg}" >/dev/null 2>&1 && \
       jq -e '(."modules-right" | index("hyprland/language") != null) and .network.interface == null and ."custom/arch"."on-click-middle" != null and .pulseaudio."on-click-right" != null and ."custom/power"."on-click-right" != null' "${wb_pro_cfg}" >/dev/null 2>&1 && \
       jq -e '.network.interface == null' "${wb_min_cfg}" >/dev/null 2>&1 && \
       grep -q 'swaync-control-center.*ignore_alpha' "${ROOT_DIR}/dotfiles/hypr/config/looknfeel.lua" && \
       ! grep -q 'swaync-control-center' "${ROOT_DIR}/dotfiles/hypr/themes/presets/glassmorphism-dark.lua" && \
       ! grep -q 'swaync-control-center' "${ROOT_DIR}/dotfiles/hypr/themes/presets/glassmorphism-light.lua"; then
        ok
    else
        fail "SwayNC grouping/grid, Waybar strict JSON/UX, and deduplicated ignore_alpha layer rules"
    fi

    wb_missing_tokens=""
    for css_f in "${ROOT_DIR}/dotfiles/waybar/colors-"*.css; do
        grep -q '@define-color border-glass' "${css_f}" || wb_missing_tokens+=" $(basename "${css_f}"):border-glass"
        grep -q '@define-color border-glow' "${css_f}" || wb_missing_tokens+=" $(basename "${css_f}"):border-glow"
    done
    assert_eq "" "${wb_missing_tokens}" "All Waybar color palettes define border-glass and border-glow"

    # 27. Dynamic Waybar Bluetooth states & dynamic SwayNC Mic Mute toggle
    if jq -e '.bluetooth."format-on" != null and .bluetooth."format-off" != null and .bluetooth."format-disabled" != null and .bluetooth."format-connected" != null and .bluetooth."format-connected-battery" != null and .bluetooth."on-click-right" != null' "${wb_pro_cfg}" >/dev/null 2>&1 && \
       grep -q '#bluetooth\.connected' "${ROOT_DIR}/dotfiles/waybar/style.css" && \
       grep -q '#bluetooth\.disabled' "${ROOT_DIR}/dotfiles/waybar/style.css" && \
       jq -e '."widget-config"."buttons-grid".actions[] | select(.label | contains("Mute Mic")) | (.type == "toggle" and (."update-command" | length > 0))' "${sw_cfg}" >/dev/null 2>&1 && \
       grep -q 'button\.toggle:checked' "${ROOT_DIR}/dotfiles/swaync/style.css"; then
        ok
    else
        fail "Waybar Bluetooth dynamic states/CSS and SwayNC Mic Mute toggle/active styling configured"
    fi

    # 28. sync_theme.sh syncs GTK3 & GTK4/Libadwaita colors and settings.ini from palettes.json
    gtk_cache_root="${TMP_DIR}/gtk_cache"
    gtk_cfg_root="${TMP_DIR}/gtk_cfg"
    gtk_theme_cache="${TMP_DIR}/gtk_theme_cache"
    mkdir -p "${gtk_cache_root}" "${gtk_cfg_root}/gtk-3.0" "${gtk_cfg_root}/gtk-4.0" "${gtk_theme_cache}"
    printf 'gruvbox\n' > "${gtk_cache_root}/theme_scheme"
    printf 'dark\n' > "${gtk_cache_root}/theme_mode"
    printf '[Settings]\ngtk-font-name=TestFont 11\ngtk-theme-name=old\n' > "${gtk_cfg_root}/gtk-3.0/settings.ini"
    XDG_CACHE_HOME="${gtk_cache_root}" XDG_CONFIG_HOME="${gtk_cfg_root}" THEME_CACHE_DIR="${gtk_theme_cache}" \
        bash "${ROOT_DIR}/dotfiles/hypr/scripts/sync_theme.sh" --component gtk >/dev/null 2>&1 || true
    gruv_gtk_bg="$(jq -r '."gruvbox-dark".base' "${ROOT_DIR}/dotfiles/ohmyposh/palettes.json")"
    if grep -q "window_bg_color ${gruv_gtk_bg}" "${gtk_cfg_root}/gtk-4.0/gtk.css" && \
       grep -q "theme_bg_color ${gruv_gtk_bg}" "${gtk_cfg_root}/gtk-3.0/gtk.css" && \
       grep -q '^gtk-font-name=TestFont 11$' "${gtk_cfg_root}/gtk-3.0/settings.ini" && \
       grep -q '^gtk-application-prefer-dark-theme=1$' "${gtk_cfg_root}/gtk-3.0/settings.ini" && \
       grep -q '^gtk-application-prefer-dark-theme=1$' "${gtk_cfg_root}/gtk-4.0/settings.ini" && \
       jq -e '."default-dark" != null and ."default-light" != null' "${ROOT_DIR}/dotfiles/ohmyposh/palettes.json" >/dev/null 2>&1; then
        ok
    else
        fail "sync_theme.sh syncs GTK3/GTK4 CSS and preserves settings.ini keys from palettes.json"
    fi

    # 29. All 16 Hyprland theme presets have unique active_border color gradients
    dup_borders="$(grep -hE '\bactive_border\b' "${ROOT_DIR}/dotfiles/hypr/themes/presets/"*.lua | tr -d '[:space:]' | sort | uniq -d)"
    preset_border_cnt="$(grep -hcE '\bactive_border\b' "${ROOT_DIR}/dotfiles/hypr/themes/presets/"*.lua | awk '{s+=$1} END{print s}')"
    if [[ "${preset_border_cnt}" -eq 16 && -z "${dup_borders}" ]]; then
        ok
    else
        fail "All 16 Hyprland theme presets define unique active_border gradients" "count=${preset_border_cnt} dups=${dup_borders}"
    fi
}



# ── Summary ──────────────────────────────────────────────────────────────────

if [[ ${#FAILED_NAMES[@]} -gt 0 ]]; then
    echo "  -> test_regressions.sh: ${TESTS_PASSED}/${TESTS_RUN} assertions passed, ${#FAILED_NAMES[@]} FAILED:" >&2
    for name in "${FAILED_NAMES[@]}"; do
        echo "       - ${name}" >&2
    done
    exit 1
fi

echo "  -> test_regressions.sh: ${TESTS_PASSED}/${TESTS_RUN} assertions passed."
exit 0
