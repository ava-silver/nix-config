# Datadog Workspace environment

You are running inside a Linux arm64 Datadog Workspace container (`IN_WORKSPACE=1`, home `/home/bits`), not on macOS. The Nix config and other `AGENTS.md` files are mostly shared with macOS, so some macOS assumptions do not apply here:

- **Unavailable macOS/local tools:** `terminal-browser`, `acli`, `colima`, `gt` (wrapper targets `/opt/homebrew/bin/gt`), and the `workspaces` CLI are not available here. There is no GUI, macOS keychain (`GITLAB_TOKEN` is unset), or systemd user session.
- **Docker:** Use `sudo docker` instead of Colima (the Docker daemon runs here, and `bits` is not in the `docker` group).
- **Git and GitHub auth:** Git uses HTTPS with org-aware `gh` credentials (`ava-silver_ddog` for `ddoghq`/`ddoghq-sandbox`, `ava-silver` otherwise), so clones, fetches, and pushes work without SSH agent forwarding. Commit signing uses Workspace's local signing agent (`~/.local/share/workspaces/signing/`).
- **SSH agent:** Not forwarded by default over Rex. If a task needs SSH beyond GitHub, ask the user to run `rex -S <host> forward ssh-agent` from macOS.
- **AWS:** `~/.aws/` is not pre-populated; check that SSO profiles exist before running `aws-sso-exec`.
