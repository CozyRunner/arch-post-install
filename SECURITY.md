# Security Policy

## Supported Versions

Security fixes are applied to the latest commit on the `main` branch.

| Branch | Supported |
| --- | --- |
| `main` | Yes |
| Older commits / archived configs (`docs/archive/`) | No |

## Reporting a Vulnerability

If you discover a security issue (for example, a command-injection bypass in `fix_cmd_is_safe`, unsafe `eval` / `sudo` handling, or insecure dotfile/cache permissions):

1. **Do not** disclose exploit details in a public pull request or issue comment.
2. Report it privately using **GitHub Security Advisories** at
   [https://github.com/CozyRunner/arch-post-install/security/advisories/new](https://github.com/CozyRunner/arch-post-install/security/advisories/new)
   (if private advisories are unavailable, open a minimal issue asking `@CozyRunner` for a private contact channel without sharing exploit payloads).
3. Include affected file path(s), reproduction steps, and potential impact.

## Security Design Highlights

- Remediation strings in `doctor --fix` / `fix` are validated against the `FIX_CMD_ALLOWED_CMDS` allowlist in `lib/checks.sh` before `eval`.
- `install.sh` refuses to run directly as `root` (`require_root`) and uses a background `sudo` keepalive instead of recommending `NOPASSWD: ALL`.
- Automated dotfile deployment backs up existing files to `~/.config-backup-<timestamp>/` before creating symlinks.
