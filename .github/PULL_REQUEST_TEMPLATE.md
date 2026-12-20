## Summary

<!-- Briefly describe what this PR changes and why. -->

## Type of Change

- [ ] Bug fix (`fix:`)
- [ ] Feature (`feat:`)
- [ ] Refactor (`refactor:`)
- [ ] Documentation (`docs:`)
- [ ] Tests / CI (`test:` / `ci:`)

## Checklist

- [ ] Added or updated regression tests in `tests/test_regressions.sh` (if behavior changed)
- [ ] Updated relevant docs (`README.md`, `docs/`, `dotfiles/hypr/manuals/`, `CHANGELOG.md`)
- [ ] Ran `make test-fast` (or `make test`) and verified all suites pass
- [ ] Ran `make lint` (and `shellcheck -S warning` on modified shell scripts)
- [ ] If adding/editing `scripts/check/*.sh`: verified 7-arg `warn`/`fail` contract with `bash tests/lint_check_slots.sh`
- [ ] If adding a dotfile or check category: registered in `config/hyprland.yaml` or `ALL_CATEGORIES` (`bin/arch-postinstall`)
- [ ] No new `.conf` files added under `dotfiles/hypr/` (Lua only)
