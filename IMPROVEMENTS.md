# Improvement Backlog

Prioritized list of defects and structural improvements identified during a full code review of the engine (`install.sh`, `bin/`, `lib/`, `modules/`, `scripts/`) and the desktop layer (`dotfiles/`).

**Status legend:** `[ ]` open · `[~]` in progress · `[x]` done · `[d]` deferred with reason

Every entry cites `file:line` and, where the defect is behavioural, a concrete reproduction or measurement so it can be confirmed without re-reading the whole engine.

**Historical baseline (initial review):** `make test` passed 5/5 suites, 66 assertions, ~3m33s.  
**Current test coverage:** 6/6 suites, 216 assertions (`test_regressions.sh`: 149, `test_framework.sh`: 14, `test_cli.sh`: 9, `test_json.sh`: 5, `test_categories.sh`: 8, `test_plan.sh`: 31).

---

## Progress

**All prioritized defects and feature gaps from items 1–20 are complete and locked in by regression tests.**

Items 1–11 shared a root cause worth naming: the engine *failed silently*. A missing parser, an unexpected file type, a missing binary, a command that never ran, a failed remediation, an uninitialised variable, a record delimiter that couldn't survive its own data, and a remediation filed in the wrong positional slot all produced the same outcome — a successful-looking run that did the wrong thing, or a destructive one. Each now fails loudly and refuses to act on state it has not verified.

| # | Item | Resolution |
|---|---|---|
| 1 | YAML fallback returned empty for every nested key | `yq` is now a hard dependency; every config path aborts with an install hint and a non-zero exit |
| 2 | Dotfile deployment destroyed regular files | All three destination shapes (dir / file / symlink) are now preserved before linking |
| 3 | `rm -rf /.snapshots` behind a fail-open guard | `rm -rf` deleted; subvolume and directory cases handled explicitly, unknown state aborts |
| 4 | Two disagreeing dry-run implementations | `install.sh -d` delegates to `plan`; the `run_cmd` shim is gone |
| 5 | Unbound variable killed the whole CLI | `current_tz` initialised in both check scripts |
| 6 | `set -e` aborted the install mid-flight | New `run_logged` helper; per-unit warnings instead of aborting the run |
| 7 | UFW deny-incoming with no SSH allow rule | SSH allowed *before* the deny policy; aborts rather than risk a lockout |
| 8 | Doctor failures never reached the exit code | `run_doctor_fix` returns 1 when any remediation failed |
| 9 | `eval` on config-derived fix strings | New allowlist validator; unsafe fixes are refused, not executed |
| 10 | `\|` delimiter corrupted fix commands and shifted fields | Records now US-delimited (`CHECK_FIELD_SEP`); nothing is rewritten, all 8 fields round-trip |
| 11 | Remediations filed in the `details` slot, prose in `fix_cmd` | 13 call sites corrected; remediations reaching `suggested_fix` went 1/12 → 12/12; `tests/lint_check_slots.sh` prevents recurrence |
| 12 | Duplicated YAML parsers in `lib/common.sh` and `modules/core.sh` | Extracted shared `lib/yaml.sh` sourced by both engines |
| 13 | `json_escape` multi-line order & subshell overhead | Fixed `sed` join order and added pure-bash `json_escape_var` fast path |
| 14 | Idempotency gaps in system/user/dotfiles modules | Key-preserving `set_etc_key` and non-mutating guards across modules |
| 15 | Service suffix stripping & user bus timers | `resolve_service_unit()` preserves `.timer`/`.socket`/`.service` across system/user |
| 16 | Desktop `full` mode gaps | Added `display_manager` (`none`/`sddm`/`greetd`), `tune_reflector()`, portal checks, pre-install checklist & confirmation summary |
| 17 | Planner summary arithmetic & `--config` semantics | Tracked `PLAN_SKIPPED` separately and cleaned up `plan_discover_profile` |
| 18 | CLI argument & check-glob validation gaps | De-duplicated categories, `doctor fix`, strict exit 3/4 validation |
| 19 | Missing glassmorphism Alacritty themes | Added `glassmorphism-dark.toml` and `glassmorphism-light.toml` |
| 20 | Documentation drift & stale paths | Synced `README.md`, `ARCHITECTURE.md`, `docs/check-framework.md`, and `CONTRIBUTING.md` |

`tests/test_regressions.sh` (149 assertions) locks these behaviours and the subsequent engine/desktop hardening passes in. Full suite covers **6/6 suites, 216 assertions**.

**Still open:** None — items 1–20, all regression-test fixtures, and desktop/UX hardening items below are complete.

### Notable finding during this pass

Item 6's fix exposed a second, subtler bug in the same pattern. `if some_cmd | tee -a "$LOG"; then` is
only correct under `set -o pipefail`; without it the branch sees *tee's* status and always succeeds.
The Makefile targets source `core.sh` directly and do **not** set pipefail, so the SSH-safety decision
in item 7 would have silently inverted. This was caught by a fake `ufw` that failed but was reported
as succeeding. The new `run_logged` helper captures the command's own exit status and is
pipefail-independent — worth using for any future conditional command.

---

## P0 — Critical (data loss / silent total failure)

### 1. YAML fallback parser returns nothing for every nested key

- [x] **Fixed — `yq` is now a hard dependency and the tool fails loudly.** Decision: declare the dependency rather than reimplement a parser. A loud failure beats silent corruption.

`lib/common.sh` and `modules/core.sh` both gained a `require_yaml_parser` guard; the broken depth computation is deleted from both and the stubs return an explicit error. The `full`/`base` flows still bootstrap `yq` via `setup_core()` before the first config read. The `dotfiles` mode and every config-consuming module function (`install_packages_from_config`, `enable_services_from_config`, `setup_users`, `deploy_dotfiles_from_config`, `install_flatpaks_from_config`, `setup_hyprland`) each guard independently — necessary because `yaml_list` is consumed via process substitution, so its exit status is invisible to the caller.

Verified: nested keys now parse (30 / 7 lines, previously 0 / 0); with `yq` hidden, every path exits non-zero with an install hint; `arch-postinstall` returns its documented **exit 4** while `--version` and `list` still work.

<details><summary>Original defect detail</summary>

- **Site:** `lib/common.sh:266-310` and `modules/core.sh:163-216` (duplicated — see item 12).

```bash
local target_depth="${key//[^:]}"   # comment claims "count colons for depth"
target_depth="${#target_depth}"
```

`${key//[^:]}` deletes every non-colon character. Keys are **dot**-separated (`packages.pacman`, `user.groups`), so `target_depth` is always `0`. The parser additionally tracks no parent path at all, so the `packages.` prefix of the key is never used. The convention is also internally inconsistent: `services:` sits at depth 0 while `pacman:` sits at depth 1, so no single constant is correct for both.

| Call | Before | After |
|---|---|---|
| `packages.pacman` | **0** | 30 ✅ |
| `user.groups` | **0** | 7 ✅ |
| `hyprland.yaml packages.pacman` | **0** | ✅ |
| `services` | 7 | 7 ✅ |

**Impact without `yq` on `PATH`:** `install_base_packages` installed zero packages, `setup_users` added the user to no groups (not even `wheel`) while reporting success, and `plan` declared a clean system with no declared packages. Silent wrong behaviour is the worst failure mode for a provisioning tool.

</details>

### 2. Dotfile deployment destroys existing regular files with no backup

- [x] **Fixed.** `modules/dotfiles.sh:37-71`

The `if` handled `-d dest` (backup) and `-L dest` (unlink), but a **plain file** matched neither branch, so no backup occurred and `ln -sfn` overwrote it.

Reproduction (verified in sandbox, pre-fix):

```
before:  ~/.config/myapp  = regular file, "IMPORTANT USER DATA"
  -> branch: NONE (no backup performed)
after:   ~/.config/myapp -> /…/dotfiles/myapp   (symlink, DATA LOST)
```

This contradicted three places in the repo:

- `lib/planner.sh:284` — *"Existing file will be backed up and replaced with symlink"*
- `ARCHITECTURE.md:66` — *"automatically preserves timestamped backups"*
- `README.md:56` — *"automatic backups of existing configs"*

Now `-L` is tested first (so symlinked directories aren't mistaken for real ones), any remaining `-e` target — directory **or** file — is backed up, a failed `mv` skips the entry rather than proceeding, and the `ln` result is checked. `~/.config` is also created first, and the reason strings distinguish "existing directory" from "existing file". The planner's promise is now accurate.

### 3. `rm -rf /.snapshots` behind a guard that fails open

- [x] **Fixed.** `modules/btrfs.sh:41-100`

<details><summary>Original defect detail</summary>

- **Site:** `modules/btrfs.sh:46-56`

```bash
if ! sudo snapper list-configs 2>/dev/null | grep -qw "root"; then
    …
    sudo rm -rf /.snapshots 2>/dev/null || true
```

The guard failed open: if `snapper` was missing (the `pacman -S` at `btrfs.sh:43` was never checked), `list-configs` errored, the pipeline returned non-zero, `!` inverted it, and the code concluded "no root config exists" and deleted the snapshot store. A `grep` over a command that never ran is not a state check.

Secondary: `rm -rf` **cannot** delete a btrfs subvolume root — `unlink()` returns `ENOTEMPTY`, and `2>/dev/null` hid the failure, so the `# handle safely` comment was false.

</details>

`rm -rf` is gone entirely; only advisory text naming it as a manual remedy remains. The function now refuses to proceed on an unknown state:

- the `pacman -S` result is checked, and `command -v snapper` is verified before any reasoning about configs;
- `snapper list-configs` output is captured, and a **failed** invocation returns 1 rather than being read as "no config exists";
- `/.snapshots` is probed with `findmnt -n -o FSTYPE` — a mounted btrfs subvolume is removed via `btrfs subvolume delete` (which actually works, unlike `rm -rf`), with failure aborting;
- a plain directory is removed with `rmdir` only when empty; a non-empty `/.snapshots` aborts with a manual-remedy message, so this code path can never destroy user data;
- `create-config` failure aborts.

### 4. Two independent, disagreeing dry-run implementations

- [x] **Fixed.** `install.sh:181-199` — `plan` is now the single dry-run authority.

<details><summary>Original defect detail</summary>

- **Site:** `install.sh:154-160` vs `lib/planner.sh`

`DRY_RUN` appeared in only 4 places repo-wide and gated nothing but the top-level dispatch:

- `install.sh -d` printed 14 function names and performed **no state discovery**.
- `arch-postinstall plan` did real discovery and risk classification — and **contradicted** the executor (planner promised a dotfile backup that `dotfiles.sh` never performed; planner checks `^AutoEnable` while `system.sh:137` only matches the commented form).

Additionally, `install.sh -d` still required `sudo -v` and refused to run as root, and skipped `check_internet` entirely, so an offline machine previewed cleanly then hard-exited.

</details>

The `run_cmd` shim is deleted, so `DRY_RUN` no longer gates anything. `install.sh -d` now delegates to `bin/arch-postinstall plan`, so the preview and the executor can no longer disagree by construction. The delegation happens **before** `require_root`, so a preview needs no sudo and mutates nothing.

Verified: `./install.sh -d base` and `./bin/arch-postinstall plan` emit an identical 161-line operation set, and `require_root` appears only after the dry-run branch (both asserted by regression tests).

---

## P1 — High

### 5. Unbound variable kills the entire CLI

- [x] **Fixed.** `scripts/check/base.sh:56-60`, `scripts/check/time.sh:14-18`

<details><summary>Original defect detail</summary>

- **Site:** `scripts/check/base.sh:57-62` and `scripts/check/time.sh:15-20`

```bash
local expected_tz current_tz      # declares, does not assign
expected_tz="$(…)"
if command_exists timedatectl; then
    current_tz="$(…)"
fi
if [[ -z "${current_tz}" && -L /etc/localtime ]]; then   # ← dereferences unset
```

Under `set -uo pipefail` (`bin/arch-postinstall:8`) this was fatal: `current_tz: unbound variable`, exit 1, no summary, no JSON, no exit-code contract. `base` is the **first** entry in `ALL_CATEGORIES`, so `arch-postinstall check` died on its first category. Latent only because `timedatectl` always exists on real Arch — it fires in a chroot, container, or recovery shell.

</details>

Both sites now use `local expected_tz="" current_tz=""`, with a comment recording why the initialisation is load-bearing. Verified by hiding `timedatectl` and running `check base`: previously `current_tz: unbound variable`, exit 1; now 7/7 pass, exit 0.

### 6. `set -e` aborts the install mid-flight

- [x] **Fixed.** `modules/services.sh:38-88` and every `if … | tee -a` decision across `modules/`

<details><summary>Original defect detail</summary>

- **Site:** `modules/services.sh:41,44,47,50`; also `btrfs.sh:75`, `system.sh:105`, `system.sh:122-125`

```bash
if systemctl cat "${svc}" &>/dev/null; then
        sudo systemctl enable --now "${svc}" 2>&1 | tee -a "${LOG_FILE}"
```

Only the `if` **condition** is errexit-exempt; the pipeline in the **body** is not, and `pipefail` propagates `systemctl`'s status. Highest-risk call is `install.sh:188` `run_cmd enable_base_services`, which enables `docker` (`config/base.yaml:52`) — a unit that fails routinely. The abort left ZRAM, UFW, snapper, fonts, fish, flatpak and **all dotfiles** unconfigured, surfaced only by the generic trap message at `core.sh:39`.

The identical pattern was correctly guarded at `packages.sh:51` and `flatpak.sh:55` — the protection was accidental, not intentional.

</details>

`enable_services_from_config` now uses the new `run_logged` helper for every `enable`, warns per-unit instead of aborting, and reports a final `failed` list. The same helper replaced all remaining `if cmd | tee -a "$LOG_FILE"` decisions in `modules/` (11 sites).

**`run_logged` exists because the original pattern was wrong in a second way.** Without `set -o pipefail`, a pipeline's status is *tee's*, so `if sudo ufw allow OpenSSH | tee -a "$LOG"; then` takes the success branch even when `ufw` failed. The Makefile targets source `core.sh` directly and do **not** set pipefail — so the SSH-safety decision in item 7 would have silently inverted. I hit this while testing item 7: a fake `ufw` that failed was reported as succeeding. `run_logged` captures the command's own exit status and is pipefail-independent.

### 7. UFW `default deny incoming` with SSH enabled and no allow rule

- [x] **Fixed.** `modules/system.sh:114-170`

<details><summary>Original defect detail</summary>

- **Site:** `modules/system.sh:122-125`

`config/base.yaml:51` enables `sshd`; `system.sh:122-125` then hard-dropped all inbound traffic. No `ufw allow OpenSSH` / `22/tcp` existed anywhere in the repo. A `full` install run over SSH severed the session and locked the user out on next boot. The `install.sh:121-130` confirmation text did not mention the firewall.

Secondary: Docker's nat chain bypasses UFW's `INPUT` policy entirely, so the `log_success "…default deny incoming posture"` overstated the result.

</details>

`setup_firewall` now reads `services` from the config and, **before** applying any policy, allows SSH when `sshd`/`openssh`/`ssh`/`dropbear` is present — trying the `OpenSSH` profile and falling back to `22/tcp` for systems with no profile registered. The ordering is load-bearing and is asserted by a test.

Three safety properties:

- if neither allow method succeeds, it **aborts before `ufw default deny incoming`** — the lockout is never even staged;
- after the defaults are applied it re-checks `ufw status` and aborts rather than enabling if no SSH rule is present;
- a `SSH_CONNECTION` warning tells the user to keep the session open.

`ufw_has_rule_ssh` is a new helper matching either the profile name or `22/tcp`.

### 8. Doctor remediation failures never reach the exit code

- [x] **Fixed.** `lib/doctor.sh:146-186`

<details><summary>Original defect detail</summary>

- **Site:** `bin/arch-postinstall:344-345`, `lib/doctor.sh:115-163`

`get_exit_code` derives status only from `COUNT_FAIL`/`COUNT_WARN`, which the *checks* populate. `run_doctor_fix` tracked its own `applied`/`skipped`/`failed` locals, printed them, and returned the status of a trailing `echo` (0).

Result: `arch-postinstall doctor --fix -y` and `make fix` **exited 0 even when every remediation failed** — breaking the contract documented at `bin:105-110` and making the command unusable in automation.

</details>

`run_doctor_fix` now returns 1 when any remediation failed. The `eval` status is also captured explicitly first, so the failure message reports the real exit code — the old `$?` inside the `else` branch had already been clobbered by the `[[ ]]` test and always printed the same wrong value.

Verified: all-pass → 0, all-fail → 1, mixed → 1, nothing fixable → 0.

### 9. `eval` on config-derived fix strings

- [x] **Fixed.** `lib/checks.sh:52-125` (new `fix_cmd_is_safe`), `lib/doctor.sh:146-158`

<details><summary>Original defect detail</summary>

- **Site:** `lib/doctor.sh:148`

```bash
if eval "${fix}"; then
```

`fix` is field 6 of `CHECKS_RESULTS`, populated verbatim from YAML values by `scripts/check/security.sh:29,46`, `systemd.sh:38,65,74`, `base.sh:47,72,94`. Under `sudo` with `-y`, a group name like `` wheel`;id >/tmp/p` `` executed arbitrary commands. Confirmed by reproduction — `$(...)`, backticks and `;` payloads all executed.

</details>

Fix strings are now validated by `fix_cmd_is_safe` **before** `eval`. It is an allowlist, not a blocklist:

- hard-denies `` ` ``, `;`, `<`, `>`, `$` (so **no** expansion or substitution of any kind), newlines, and bare `&`;
- requires balanced quotes, so a stray quote cannot swallow the rest of the command;
- splits on `|`, `&&`, `||` and requires every segment to start with a command in `FIX_CMD_ALLOWED_CMDS` (~55 package/service tools);
- a rejected fix is counted as a failure, reported with the offending text, and **not** executed.

All 10 legitimate remediations in the repo are still permitted; all 7 injection payloads are refused with no side effects. `scripts/check/packages.sh:130` used `$(pacman -Qdtq)`, which the validator correctly refuses — rewritten as `pacman -Qdtq | xargs -r sudo pacman -Rns --noconfirm`.

This is a real behaviour change: an unsafe fix that previously ran now does not. That is the point, but it means a config carrying metacharacters will surface as a refused remediation rather than a silent success.


### 10. `|` → `&&` rewrite in fix commands reports false success

- [x] **Fixed.** `lib/checks.sh:32-41,146-174`, `lib/doctor.sh:19-27` and its four readers

<details><summary>Original defect detail</summary>

- **Site:** `lib/checks.sh:76`

`register_check` rewrote pipes in `fix_cmd` to `&&`. `scripts/check/base.sh:94` supplies:

```
sudo locale-gen && echo 'LANG=…' | sudo tee /etc/locale.conf
```

which became `… && sudo tee …` — printing to stdout instead of writing the file. `doctor.sh:149` then reported `✔ Fix applied successfully` while the locale was unchanged.

Related: only `message/details/fix/expected/current` were `|`-sanitised — `category` and `name` were not.

</details>

Records are now delimited by `CHECK_FIELD_SEP` = ASCII Unit Separator (`$'\x1f'`), exported as a named constant. A pipe is legal data in every field — most of all in `fix_cmd`, where `a | tee file` is an ordinary pipeline — so nothing is rewritten and `fix_cmd` is stored verbatim. A stray US is still stripped defensively, now from **all 8** fields rather than 5.

**The second half was worse than the backlog recorded.** A `|` in `name` did not merely corrupt `fix`; it shifted the record so that `fix` received the **details** string. Since `doctor` passes `fix` straight to `eval` (item 9), that was a second injection path, and it survived the item-9 validator only because item 9 now also validates the *shape* of the command. Reproduced before the fix:

```
name=group_wheel        <-- truncated at the injected '|'
fix=details             <-- field shifted: was 'sudo true'
```

After the change all 8 fields round-trip exactly with pipes in each.

**Incidental fix:** `lib/doctor.sh` now sources `lib/checks.sh` itself. It needs `CHECK_FIELD_SEP`, and previously only worked because `bin/arch-postinstall` happened to source `checks.sh` first — an implicit ordering dependency that would have broken the moment `CHECK_FIELD_SEP` was introduced.

Verified: `check base --json`, `check base` and `doctor` all still work end-to-end.

### 10a. Planner records use the same `|` delimiter (found while fixing item 10)

- [x] **Fixed.** `lib/planner.sh` now uses `CHECK_FIELD_SEP` (`$'\x1f'`) consistently across `PLAN_RECORDS` and both renderers.

## P2 — Medium

### 11. `register_check` argument misplacement hides remediations

- [x] **Fixed.** 13 call sites across 8 check scripts, plus a new `tests/lint_check_slots.sh`

<details><summary>Original defect detail</summary>

- **Site:** `scripts/check/desktop.sh:51-52,67-68`, `scripts/check/security.sh:64-65`

Signature is `warn cat name message details fix_cmd expected current`, but these calls pass the remediation as `details`, leaving `fix_cmd` empty. `render_json` then omits `suggested_fix` and `run_doctor_fix` filters the row out entirely. The `FAIL` at `security.sh:64` (unexpected UID-0 accounts — a real security finding) is unfixable by the tool.

</details>

**The scope was more than twice what the backlog recorded.** It named 4 sites in 2 files; there were **9 misplaced remediations across 6 files** (`audio.sh` ×2, `bluetooth.sh` ×4, `desktop.sh` ×2, `systemd.sh` ×1, plus one each in `base.sh` and `security.sh` where a config-derived `${...}` string was duplicated into `details`).

A **second, more expensive** defect lived in the same slots: **prose left in `fix_cmd`** (`"Check packages providing ${svc}"`, `"Kill high-memory processes using btop/htop"`, `"Inspect /etc/passwd immediately"`). These are not commands, so the item-9 `fix_cmd_is_safe` allowlist **refuses them at runtime** — a remediation that can never fire. And `./install.sh dotfiles` was refused because `./install.sh` was not in the allowlist, so even the correctly-slotted dotfile fix would have been silently dropped.

Also fixed: `filesystem.sh` passed `expected` (`"read-write"`) into the `fix_cmd` position — a 6-arg call that skipped the fix slot entirely, so JSON reported a nonsense `suggested_fix` and the real `expected`/`current` were both lost.

**Measured effect** (probe helpers stubbed to force every WARN branch, `check bluetooth audio desktop systemd`): remediations reaching `suggested_fix` went from **1/12 to 12/12**, and all 12 now pass `fix_cmd_is_safe` — i.e. every one is a command `doctor --fix` will actually attempt.

**Guard rail added:** `tests/lint_check_slots.sh` (wired into `make lint`) statically parses every `warn`/`fail` call in `scripts/check/*.sh` and fails if a remediation sits in `details`, or if `fix_cmd` is not an allowlisted command shape. It neutralises `${...}` and command substitution before tokenising, so it never executes source text. It reports **6 details-slot + 4 fix-slot violations** against a pristine `HEAD` and is clean on the fixed tree — proven to fire, not just to pass.

### 12. Duplicated YAML parsers that must be fixed together

- [x] **Fixed.** Extracted shared YAML parsing helpers (`require_yaml_parser`, `yaml_list_get`, `yaml_value_get`, `yaml_list`, `yaml_value`) into `lib/yaml.sh`; sourced by both `lib/common.sh` and `modules/core.sh`.

### 13. `json_escape` defects

- [x] **Fixed.** Multi-line `sed` join order corrected (`:a; $!{N;ba}` before escaping) and added zero-subshell fast path (`json_escape_var` + non-control check in `lib/common.sh`); regression-tested across `jq` and `sed`-fallback paths.

### 14. Idempotency claims the code does not honour

- [x] **Fixed.** Resolved across `modules/system.sh`, `modules/users.sh`, `modules/core.sh` (`set_etc_key`), and `modules/dotfiles.sh` (`chmod` only on non-executable files).

### 15. Service probing and dual-bus handling

- [x] **Fixed.** Added `resolve_service_unit` in `lib/common.sh` preserving `.timer`/`.socket`/`.service` suffixes across system and user scopes (`scripts/check/systemd.sh`, `lib/planner.sh`, `modules/services.sh`), added user `.timer`/`.socket` handling and linger awareness in `modules/services.sh`.

### 16. Desktop gaps in `full` mode

- [x] Optional display manager support added (`display_manager: none | sddm | greetd` in `config/hyprland.yaml`, `profiles/hyprland.sh`, `lib/planner.sh`, and `scripts/check/desktop.sh`), plus accurate post-install login guidance.
- [x] `scripts/check/desktop.sh` updated to validate `xdg-desktop-portal-hyprland`, `xdg-desktop-portal-gtk`, and accept `swaync` or `dunst`.
- [x] `tune_reflector()` implemented in `modules/system.sh` and wired into `install.sh` `full`/`base` flows.
- [x] `install.sh` pre-flight checklist (`scripts/checklist.sh`) and `confirm_install` updated to validate Arch OS, sudo/wheel access, internet connectivity, `/var/lib/pacman/db.lck`, disk space, core CLI tools, storage/GPU, and YAML/dotfiles impact while offering inline `[y/N/p]` dry-run plan preview and explicitly surfacing SSH/firewall posture, Reflector, Bluetooth, services, and `wheel`/`docker` group additions.

### 17. Planner summary arithmetic and `--config` semantics

- [x] **Fixed.** `PLAN_SKIPPED` tracked separately so `changes + already_satisfied + skipped == total_operations`; `base.yaml` `dotfiles:` planned; `plan_discover_profile` parameter cleaned up.

### 18. CLI argument handling gaps

- [x] **Fixed.** Categories de-duplicated, `doctor fix` accepted, `list` and `install` validate arguments with exit 3, unchecked check-script glob exits 4, and `assert_aur_package_installed` `pacman -Qm` fallback separated from `awk` pipeline.

### 19. Desktop layer — missing glassmorphism alacritty theme

- [x] `dotfiles/alacritty/themes/` has no `glassmorphism-{dark,light}.toml`, so the active scheme falls back to `dark.toml`, which is **Catppuccin Mocha** (`#1e1e2e`/`#cdd6f4`) while kitty, waybar, rofi and hypr are glassmorphism. Added both `glassmorphism-dark.toml` and `glassmorphism-light.toml`.

### 20. Documentation drift

- [x] `ARCHITECTURE.md:155` — duplicate `## 4.` heading (two sections numbered 4) resolved.
- [x] `ARCHITECTURE.md:141` — claims 14 Lua presets; 16 exist (updated).
- [x] `ARCHITECTURE.md` lists 7 theme schemes; 8 families (16 variants) ship (updated).
- [x] `yq` — the tool that decides whether the engine works — is documented as a hard dependency across `README.md`, `ARCHITECTURE.md`, `docs/check-framework.md`, and `CONTRIBUTING.md`, with mandatory checks in `Makefile:76` and preflights in `install.sh` / `arch-postinstall`.
- [x] File trees in `README.md`, `ARCHITECTURE.md`, `docs/check-framework.md`, and `dotfiles/hypr/README.md` updated to accurately reflect `lib/planner.sh`, `tests/test_plan.sh`, `tests/test_regressions.sh`, `tests/lint_check_slots.sh`, `dotfiles/swaync/`, and removal of root `archive/`.
- [x] Corrected 7-argument contract violation in `docs/check-framework.md` and documented `tests/lint_check_slots.sh`.
- [x] Corrected stale keybindings (`SUPER + Alt + T` / `SUPER + Shift + T`), PipeWire sound troubleshooting, and modern `hyprctl rollinglog` diagnostics.

---

## Regression tests to add

Every P0/P1 bug above is cheap to test for. Adding these fixtures would have caught all of them.

- [x] **No-`yq` fixture** — covered by `tests/test_regressions.sh:71-148` (verifies `packages.pacman`/`user.groups`/`services` populate with `yq`, and verifies `require_yaml_parser` and CLI commands exit `4` when `yq` is hidden via restricted `PATH`); `.github/workflows/lint.yml:18` installs both `jq` and `yq`.
- [x] **Regular-file dotfile** — covered by `tests/test_regressions.sh:149-215` (creates a regular file, directory, and stale symlink under `$HOME/.config/<app>`, deploys, and verifies backup preservation and symlink creation).
- [x] **Pristine `pacman.conf`** — covered by `tests/test_regressions.sh` (`PACMAN_CONF_PATH` fixture verifies `plan_discover_system` classifies stock `#Color`/`#ParallelDownloads` config as `UPDATE` and tuned config as `NOOP`).
- [x] **Doctor-fix failure** — covered by `tests/test_regressions.sh:426-452` (verifies `run_doctor_fix` returns `1` on failed remediation and `0` when all pass).
- [x] **`plan --no-color`** — covered by `tests/test_plan.sh:64-67` (asserts clean exit and no ANSI escape sequences).
- [x] **Summary arithmetic** — covered by `tests/test_plan.sh:299-300` (asserts `summary.changes + summary.already_satisfied + summary.skipped == summary.total_operations`).
- [x] **JSON escaping** — covered by `tests/test_regressions.sh:908-937` (tests multi-line strings with quotes, backslashes, and tabs across `json_escape`, `json_escape_var`, and the `sed` fallback, validated with `jq`).

---

## Additional Engine & Desktop Hardening (Completed)

- [x] **Pre-flight installation checklist (`scripts/checklist.sh`, `install.sh`, `Makefile`):** Read-only pre-flight audit (`make checklist` / `./scripts/checklist.sh`) and automatic gate in `install.sh` that aborts on blockers and provides `[y/N/p]` dry-run plan preview before prompting for `sudo` or modifying the system.
- [x] **Package drift & backup hygiene (`lib/drift.sh`, `modules/dotfiles.sh`):** Added `arch-postinstall drift` (`--json`, `--export`) / `make drift` for detecting undeclared native/AUR packages, plus `prune_dotfile_backups()` / `make clean-backups` retaining the newest 3 `~/.config-backup-*` snapshots.
- [x] **Flatpak & desktop runtime hardening (`modules/flatpak.sh`, `scripts/check/packages.sh`, `scripts/check/desktop.sh`, `dotfiles/hypr/scripts/power_profile.sh`):** Hardened Flatpak execution with `run_logged`, `FLATPAK_SCOPE`, `configure_flatpak_overrides`, Flathub checks, `flatpak` fix-command allowlisting, `nwg-displays`, `powerprofilesctl` UI switcher, and `playerctl -a pause` on sleep.
- [x] **Out-of-tree runtime caches (`~/.cache/hypr/hyprpaper-state.conf`, `~/.cache/arch-theme/`):** Theme switching and WonderWall wallpaper persistence write active outputs outside `dotfiles/` (with Rofi `-theme-str` overrides and relative `globinclude runtime-theme*.conf` in `dotfiles/kitty/kitty.conf` + `.gitignore` rules) so runtime state never dirties Git.
- [x] **Expanded static checks (`Makefile` `lint`, `test-fast`):** Validates `bash -n` (including Waybar scripts), `tests/lint_check_slots.sh`, YAML (`yq`), JSON (`jq`), Lua (`luac -p`), Fish (`fish -n`), Rofi themes (`rofi -dump-theme`), and Kitty config (`kitty +runpy`), alongside a fast `make test-fast` unit/CLI target.
- [x] **Shared UI helpers & Rofi theme consistency (`dotfiles/hypr/scripts/lib_ui.sh`):** Deduplicated `launch_term()` across 4 launchers, provided `rofi_dmenu_themed()` with cached `rofi-colors.rasi` injection for all Rofi menus (`keep_awake.sh`, `screenshot.sh`, `ocr_extract.sh`, `screenrecord.sh`, `waybar/scripts/clipboard.sh`), and consolidated Waybar's `power_menu.sh` wrapper.
- [x] **Keybinding conflict cleanup & offline manuals (`dotfiles/hypr/config/keybinds/*.lua`, `dotfiles/hypr/manuals/`):** Resolved `SUPER + Up/Down`, `SUPER + SHIFT + C`, and `SUPER + ALT + S` collisions plus 6 redundant duplicate bindings (enforced by a regression test), added `glow` + 4 offline manuals, and bound `SUPER + K` / `SUPER + ALT + M`.
- [x] **Waybar portability, Fish startup & strict shell hygiene (`dotfiles/waybar/`, `dotfiles/fish/config.fish`, `scripts/setup_kwallet.sh`):** Removed hardcoded `hwmon4` path in Waybar `temperature`, removed duplicate `vfox` activation in `fish/config.fish`, and added `set -euo pipefail` across `scripts/setup_kwallet.sh` and Waybar helper scripts.

---

## Investigated and found **not** to be bugs

Recorded so they are not re-investigated. All three were initially plausible and were disproven by direct testing.

- [x] ~~`run_cmd` invokes shell functions via `"$@"`~~ — **not a bug.** Bash command lookup resolves functions before `PATH`, so `run_cmd tune_pacman` works correctly. Verified by execution.
- [x] ~~`plan --no-color` hangs forever~~ — **not a bug.** It appeared to hang (15s timeout, zero output) but that was CPU contention from concurrent background jobs. On an idle machine it completes in ~4.07s. The test suite is not hanging either; it is genuinely slow (15 `plan` invocations × ~4s ≈ 3m33s).
- [x] ~~`planner.sh:393-396` pacman tuning check matches commented-out defaults~~ — **not a bug.** `^Color`, `^ParallelDownloads` and `^VerbosePkgLists` correctly reject `#Color`, `#ParallelDownloads = 5`, `#VerbosePkgLists`. Tested against a pristine stock `pacman.conf`: `pacman_ok=false`, correctly reporting that tuning is needed. Only `ILoveCandy` lacks its `^` anchor, which is harmless because the other three checks still fail.

---

## Performance

- [x] **Batched discovery & zero-subshell JSON escaping:** `lib/planner.sh` caches `pacman -Qq`, `yay -Qqm`, `flatpak list`, `systemctl list-unit-files`, and `systemctl list-units` once per `plan` run, and `lib/common.sh` provides `json_escape_var` (pure-bash fast path) used by `render_plan_json` and `render_json` to eliminate hundreds of per-field subshell forks.
