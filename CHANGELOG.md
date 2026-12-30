# Changelog

What each release changed, newest first, in the style of [Keep a Changelog](https://keepachangelog.com). The versions are the GitHub releases, `X.Y.Z` tags that `tag.yaml` cuts after every green push run of CI on `main` ([release chain](docs/maintenance.md#release-chain)), so a change adds its entry under the next version, or under a new `Unreleased` heading until that release exists. Planned work is in [ROADMAP.md](ROADMAP.md).

## 0.0.42 (2026-12-30)

- full: `hurl` starts again. It is compiled with cargo during the install, which takes a few minutes, because the release binary needs a libxml2 that Ubuntu 26.04 does not have. `libxml2-dev` and `libclang-dev` join the module for it, and `cargo.binstall = false` keeps every `cargo:` tool of the module on source builds. On an existing machine, `mise uninstall --all hurl` removes the broken one.
- cheat: the yq sheet converts JSON to YAML with `-oy`, and the ax sheet names a selector where ax needs one.
- Tests: `mise run test` checks that the image sets `DJD_NO_MUX=1`, and the weekly full build starts `hurl`.

## 0.0.41 (2026-12-30)

- zsh: git-open's directory comes after the mise tools on `PATH`, no longer in front of them. `git open` works as before.
- cheat: the omp sheet no longer lists the xd devices, which omp 19.9.0 does not have.
- Tests: `.mise/tasks/test/offline`, run directly, takes test names as arguments. It ignored them and ran every test.

## 0.0.40 (2026-12-30)

- omp: the five skills (capnweb, manage-docs, slop-checker, testing-principles, t-wada-tdd) are now copies of the versions in budybye/dotfiles. Among the changes, capnweb no longer recommends the removed `@hono/node-ws`, and manage-docs knows all ten sections of DESIGN.md.
- cheat: the delta sheet names `--list-syntax-themes`; `--list-themes` does not exist.
- Docs: SECURITY.md says which actions of the `lint` job receive `github.token`.

## 0.0.39 (2026-12-30)

- full: `fortune` comes from Ubuntu's `fortune-mod`, so the login banner has a text. PyPI's `fortune` ships no cookies and printed an error at every login. `djd update` leaves the old one installed on an existing machine; `mise uninstall --all pipx:fortune` removes it.
- omp: the capnweb skill is described for Cap'n Web work only, not for any WebSocket, type error or review task.
- Tests: `mise run test` checks in which shells `.zprofile` starts herdr.

## 0.0.38 (2026-12-30)

- zsh: `cd` in `zsh -ic 'cd dir; cmd'`, or with the output in a pipe, no longer prints the `ls -la` listing. A `cd` typed at the prompt still does.
- omp: the capnweb skill says that `Map`, `Set` and `RegExp` serialize from capnweb 0.13.0 on; it called `Map` unsupported.

## 0.0.37 (2026-12-30)

- zsh: forgit no longer defines its aliases (`ga`, `glo`, `gd` and about 25 more). Its commands run as `git forgit add`, `git forgit log` and so on.
- Docs: SECURITY.md shows the `models.json` that pi's default model needs.

## 0.0.36 (2026-12-21)

- git: the global ignore file matches only the swap files Vim writes (`.swp`, `.swo` and so on). The old patterns also matched names such as `_src/`, `_sdk/` and `.ssl/`, so `git add .` left them out without a word.
- Docs: the README's Remove section names the shell and REPL histories, `.zshrc.local` and the pi and omp model lists among what stays.

## 0.0.35 (2026-12-21)

- djd: `djd doctor` names the backup files as `*.djd-backup-<epoch>-<pid>`, as `djd apply` writes them, and `hooks/server-pre-dotfiles` no longer prints a systemctl error where there is no systemd.
- Lint: `lint:config` reports a `[tasks.lint]` with no `lint:` entry instead of stopping silently, and reads a mise-action step whose `uses:` follows its name or is quoted; `lint:workflows` reads a matrix `- runs-on:` and a dockerignore negation indented with white space.
- Tests: `tests/vm-checks.sh` reports the failing line of a check inside a function too (`set -E`).
- Docs: README, architecture, tech, testing, problems, requirements, maintenance and references match the code (one published image, what the dockerignore leaves out, the no-sandbox entries of the image, omp-only skills, the Actions pins carry their releases).
- Dotfiles: the cheatsheets for just, jj, atuin, zoxide, delta, rg and omp match the tools and the shipped config.
- Config: the devcontainer drops its commented-out extensions and the remote-* extensions, which run on the UI side; starship and gh drop entries that were off or equal to the default, and starship puts a space before the command duration.
- `bump:apps` no longer moves the version of the next tool when a tool's table has no version line.

## 0.0.34 (2026-12-16)

- Lint: `lint:config` reads `[tasks.lint]` by table, so a check whose name has a hyphen or a digit, or a `depends` that `mise fmt` puts on one line, no longer fails a correct config.
- Tests: `server-hooks` covers an `sshd -T` output with no port line.

## 0.0.33 (2026-12-16)

- Lint: `lint:config` fails when a check in `.mise/tasks/lint/` is missing from the `depends` of `[tasks.lint]` in `.mise/config.toml`, so `mise run lint` cannot skip it.
- zsh: `.zshrc` no longer runs `setopt hist_expand auto_param_keys auto_param_slash list_types prompt_subst` or `autoload -Uz colors && colors`. A `.zshrc.local` that uses `$fg[...]` needs its own `autoload -Uz colors && colors`.
- agent: `PI_NATIVES_DIR` is built from the `OMP_PROFILE` of `mise-config/config.agent.toml` itself, so an `OMP_PROFILE` set in `config.local.toml` needs its own `PI_NATIVES_DIR`.
- Tests: `djd-module` checks that every module in the canonical order has its `config.<module>.toml` and the reverse (mise ignores a `MISE_ENV` name without a file), and `lint.sh` checks each branch of the `lint:docs` test-list check, the last sheldon plugin's `rev`, a reformatted mise pin, an unknown command in the docs, and the `*.yml` branch of `lint:workflows` and a `push.yaml` with no installer token.

## 0.0.32 (2026-12-15)

- pi: the agent module no longer sets `PI_TELEMETRY` or `enableInstallTelemetry`; pi 1.7.0 removed both, with its install telemetry.
- Image: `djd-desktop-entrypoint` requires its USER argument (it defaulted to `dayjobdoor`); compose and `test:desktop` already pass it. `herdr-dev` stops the dev preset when a pane split fails.
- Tests: `server-hooks` refuses a real checkout and restores the managed sshd drop-in; since 0.0.16, run on a server, it could delete the real one, and since 0.0.8 take the user out of the `docker` group.
- server: the post-packages hook always runs `usermod -aG docker`; its membership check matched any group name containing docker, so a user in a group such as `docker-users` was not added to `docker`.
- Lint: `lint:config` compares every pi npm package by exact name, including one whose line is not `name@version`, and fails when pi lists none. It also fails on a zsh plugin without a full commit `rev`, and `lint:workflows` checks the token of every release step, not only that one uses `DJD_GITHUB_TOKEN`.
- `djd doctor` reports an unreadable sheldon lock as `FAIL plugins`; it printed `ok plugins`, because sed's read error went to stderr inside an `elif` condition, where `set -e` does not apply. `mise run ci` passes a set `GITHUB_TOKEN` to act by name, so the value stays out of act's arguments.

## 0.0.31 (2026-12-15)

- Lint: `lint:config` fails when an npm extension that pi and omp both load has two versions.
- Tests: checks that could not fail now can (the mise-action pin, the workflow count of `ci`, exit codes in `djd-module` and `server-hooks`).
- Config: git, lsd, the devcontainer and `pypi` drop values equal to their defaults; the ruby prompt symbol is the ruby icon instead of Rust's; HackGen installs to `~/.local/share/fonts` whatever `XDG_DATA_HOME` says.

## 0.0.30 (2026-12-15)

- Lint: `lint:config` runs on macOS's bash 3.2 again, and `lint:docs` fails when a test in `tests/` is missing from the choices or the default list of `test:offline`.
- Tests: `tree-check` has a canary for the gitignored pi and omp model lists.
- lazydocker: the config keeps only the values that differ from the defaults (single border, white inactive border, a blue CPU graph).

## 0.0.29 (2026-12-14)

- Workflows: mise-action 5.5.0 (Dependabot, #5).

## 0.0.28 (2026-12-08)

- Workflows: mise-action 5.4.0 (Dependabot, #4).

## 0.0.27 (2026-12-07)

- desktop: fcitx5 starts with the RDP session (`home/.config/autostart/org.fcitx.Fcitx5.desktop`), so Mozc is on from the first window. Ubuntu's fcitx5 ships no autostart entry and the final hook purges im-config, so until now fcitx5 never ran: a login to the published image had no fcitx5 process. With the entry, a login to the image in Docker and in a microsandbox microVM had fcitx5 with the group `keyboard-us` + `mozc`, and `nihongo` typed into xfce4-terminal came out as 日本語.
- docs: `guidance.md` is gone, because the manage-docs catalog keeps that name for an index and `llms.txt` already is one. Its procedures moved to their owners: the maintainer steps (pins, the mise release, the first release, a failed publish, the repository settings) to the Procedures section of `docs/maintenance.md`, running CI locally and keeping a VM to `docs/testing.md`, keeping an edit that a program made to `docs/problems.md`, and the git identity and npm config to the djd section of the README. Duplicates went: the act section and the repository settings now live once. New: a sequence diagram of the release, a chart of timeouts against measured runs, tables of the image-store probe, the build cache and the container and VM differences. `docs/tech.md` no longer calls Obsidian, Vicinae and Ferdium pinned `http:` URLs; they are `github:` tools. `docs/architecture.md` records the image booting in a microsandbox microVM.

## 0.0.26 (2026-12-07)

- mise 2026.12.2 (was 2026.10.23) in every pin. Its bundled aqua registry knows the Bitwarden CLI assets renamed in `cli-v2026.11.0` (`bw-bit-linux-*`); with 2026.10.23, `bitwarden = "latest"` found no asset and `full-weekly.yaml` failed every week since 2026-11-22.

## 0.0.25 (2026-11-20)

- Workflows: mise-action 5.2.8 (Dependabot, #3).

## 0.0.24 (2026-11-19)

- server: the docker log driver is `local`, which rotates container logs (the default `json-file` never does), and the sshd drop-in turns X11 forwarding off and sets a 60-second keepalive. Measured on a Linode: docker had no log limit, sshd had no keepalive, X11 forwarding was on.
- README: the section on a server over the internet says to exclude the server from Cloudflare WARP on the client (measured: latency under load about halved), and that BBR made no measurable difference.

## 0.0.23 (2026-11-19)

- Workflows: mise-action 5.2.7 and login-action 4.8.0 (Dependabot, #2).

## 0.0.22 (2026-11-19)

- omp: `autolearn.enabled: true`, the key's real name (the `autoLearn` that 0.0.15 removed was never valid). omp 19 turned it on by default, where 18 had it off; it is stated here so that a default that changes again does not change this setup.
- README: a section on a server you reach over the internet (a user with sudo and a key, the installer with `server`, and RDP through an ssh tunnel with a password for the RDP login only), written from a Linode with Ubuntu 26.04 on amd64 where FreeRDP logged in through the tunnel (TLS 1.3, XFCE session).

## 0.0.21 (2026-11-15)

- Docs: the 0.0.19 change of Obsidian, Vicinae and Ferdium to `github:` tools moved their integrity check from a SHA-256 held in the repository to the digest GitHub reports when the file is installed, and that is a weaker guarantee, not the same one: a file re-uploaded under the pinned version passes now. `docs/architecture.md` (the trust-anchor table), `SECURITY.md` and the comment in `config.toml` say so, and name the option that restores it (a `checksum` line per platform, which the backend accepts).

## 0.0.20 (2026-11-15)

- Tests: `tests/desktop-apps.sh` checks that the AppArmor profiles of Obsidian and Ferdium attach to the installed binaries. They match by path, and the path moved with the 0.0.19 change of backend; before, only the profile names were looked for, so a stale path would have protected nothing without any test saying so.
- `bump:apps` writes only a version that looks like one and stops, changing nothing, when mise's output has a different shape or a tool has no table in the config. It is the way to move the pins: `mise up --bump` rewrites the whole table in its own formatting (the 0.0.19 entry named it as an alternative).

## 0.0.19 (2026-11-15)

- Obsidian, Vicinae and Ferdium are `github:` tools pinned to an exact version instead of `http:` tools with a checksum per platform. mise checks the digest that GitHub reports for each file, which is the checksum the config held (the digests are the same), and `mise run bump:apps` moves the pins to the newest eligible releases without installing anything; `mise up --bump <tool>` does it on a Linux machine. Obsidian is 1.15.1. The AppArmor profile of the two Electron apps names the new install directories. HackGen stays an `http:` tool, because its release carries no digest, and `mise up` still warns about that one alone.

## 0.0.18 (2026-11-15)

- Tests: `test:desktop` no longer runs `tests/xsession-audio.sh`, which `test:offline` already runs against the same files in the same image: 30 s of a CI step of about 115 s (84 to 86 s now, on both runners). The stage table of `docs/testing.md` loses its stage 8.
- Docs: `guidance.md` says why `mise up` and `djd update` warn `no latest version found` for the four pinned `http:` tools, and what the `minimum_release_age` warnings mean.

## 0.0.17 (2026-11-15)

- Shell: a `compinit` dump older than a day is refreshed after the full run. `compinit` left it as old as it was, so every later start took the slow branch; `test` now checks it.
- CI: the measured gain of the classic image store is about 87 s per build, with the apt layer about 7 s slower under it (probe with the stores alternating, in `docs/maintenance.md`); the first estimate for 0.0.16 counted the export alone.

## 0.0.16 (2026-11-15)

- CI: the `image` job and the weekly `full` build switch the runner's docker to its classic image store before they build. Loading the image into docker's default store (containerd's) gzipped and unpacked all the layers again, about 115 s of a 260 to 290 s build; with `overlay2` the export takes 18 to 25 s and the whole build is about 87 s shorter (a probe on both runners, uncached builds, the stores alternating; the apt layer was about 7 s slower under `overlay2`). The step is skipped under act.
- Shell: uv's completion is an autoloaded `_uv` file instead of a 569 KB script sourced after every prompt, the cached inits and the `compinit` dump are compiled with `zcompile`, and the `mkdir` fork at start is gone. On a pty in the image, the deferred work (plugins, completions) was done after 330 ms instead of 407 ms.
- `lint:docs` skips the command check for spans that cannot hold a command and computes each file's heading slugs once: 54 to 80 s down to 15 to 20 s on a Mac, with the same messages for broken links, paths and commands.
- SSH: the `server` guard accepts only a key that `ssh-keygen` parses and reads the effective port with `sshd -T`, so a truncated `authorized_keys`, an unreadable drop-in or an `Include` outside `/etc/ssh/sshd_config.d` can no longer let an apply disable password logins for a host with no usable key. `DJD_SKIP_SSH_CHECKS` skips the refusals only when it is exactly `1`, and the drop-in fast path checks its three managed values instead of its existence.
- Desktop: the xrdp hook and `djd doctor` read `security_layer` from `[Globals]` and `AllowRootLogin` from `[Security]`, so a decoy setting in another section no longer hides an insecure value.
- X session: a supervisor that gives up leaves no `pipewire-pulse` behind, so logging out no longer depends on the PID of a loop that has already ended.
- Herdr: Pi's `session_start` no longer waits for a socket that does not answer, and a nested Pi started by an agent shell tool no longer reports over the parent pane's session. A nested session from a user-entered `!` command is still undetectable, and Herdr overwrites the managed extension on update ([problems](docs/problems.md#herdrs-pi-integration-only-detects-tool-spawned-nested-sessions)).
- Release: `push.yaml` builds with `DJD_GITHUB_TOKEN`, a scope-less repository secret, instead of the job's `packages: write` token, and refuses to build before that secret exists.
- CI: `mise run ci` passes an explicit empty `GITHUB_TOKEN=` and gives act a `main` scratch branch, so an anonymous run no longer prompts and the main-only workflows are selected.
- Lint: `lint:secrets` keeps Git mode whenever `.git` exists, `lint:shell` fails on a `find` error, `lint:workflows` refuses a missing credential ignore pattern or a later negation, `lint:config` reads only mise-action steps, `lint:docs` handles duplicate-heading anchors and unknown repository roots, and the runner check reads `runs-on` only.
- Makefile: `make <task>` is gone; `mise run <task>`, `mise tasks ls`, `./install.sh` and `djd` are the only entry points.
- Tests: `test:offline` gains `ci`, `desktop-config`, `herdr-state` and `lint`.

## 0.0.15 (2026-11-10)

- Shell: one `compinit` per shell (mise's hook no longer runs a second), completions of uv, omp and mise load after the prompt, the init cache keys on the command line and forks nothing, and plugins, fzf and atuin are skipped without a terminal (no more `can't change option: zle` for agents). A missing or stale sheldon lock no longer makes every shell try to clone.
- Compose: a healthcheck (xrdp listening), and `mise run up` waits for it, so an empty `PASSWORD` fails the command instead of crash-looping behind a success message.
- Dotfiles: `lazydocker/config.yml` is the name lazydocker reads (it was `config.yaml`), the `web` abbreviation opens a real site, `sec` rejects invalid names and no longer glues a line onto a file without a final newline, fusuma's four-finger swipes use XFCE's Ctrl+Alt+arrow shortcuts, and a few settings that did nothing are gone (ghostty, starship). pi no longer greps a `~/.aliases` that nothing creates, and omp's invalid `autoLearn` key is removed.
- Agents: omp's ponytail is the same npm release as pi's, and the pin rule in `guidance.md` covers git pins. `lint:config` fails when pi's `AGENTS.md` and omp's `RULES.md` differ.
- `full`: entries that installed no tool are gone (pyright, pandas, hacs, bash-completion, cmatrix, four conda libraries, spotify-tui, a second ruby, libstd-rust-dev); 172 tools and 32 apt packages.
- Lint and tests: `lint:workflows` checks the dockerignore's credential patterns and validates `compose.yaml`, `lint:shell` takes any `sh` or `bash` shebang, `test:vm` stops when `cloud-init/vm.yaml` has no install marker, and cloud-init's install fails when the download does. The Docker build no longer reruns its last layers for a change in the docs.
- Docs: the `warp` module, hostnames, the base tool list, HackGen's single checksum, menu entries, tag release steps, wrong links and several counts match the code.

## 0.0.14 (2026-11-10)

- Compose: the RDP port is fixed at 3589 on 127.0.0.1 (`127.0.0.1:3589:3389`); `RDP_PORT` is gone, so a value in your `.devcontainer/.env` is ignored.
- Image build: the apt archives and `~/.cache/mise` are BuildKit cache mounts, so a rebuild of those layers downloads nothing again (the apt download alone took 104 to 270 s cold and 12 s warm); the image is the same. `docker builder prune` clears them.
- Module `warp`: Cloudflare WARP from Cloudflare's apt repository, for VMs and real hosts (`djd module add warp`; register with `warp-cli registration new`). The Docker image does not carry it, and `test:vm` installs it and checks that `warp-svc` is active.
- Image: `freerdp3-x11` (`xfreerdp3`) is in the base, and `git-lfs` with the `[filter "lfs"]` of `git/config`. The `full` module adds `vhs` and `fnox` (183 tools).
- Dotfiles: `cheat` (conf and 16 personal sheets), `gh/config.yml` (https) and `ripgrep/config`, which only the typed `rg` alias reads, so the rg of agents keeps its defaults.
- Shell: autojump and enhancd are sheldon plugins pinned to a commit, next to zoxide; fzf stays a mise tool.
- Docs: Brave keeps `--no-sandbox` in the container, and `problems.md` records why a seccomp profile that allows user namespaces was rejected (it killed the XFCE session).

## 0.0.13 (2026-11-10)

- Compose: the service is `ubuntu`, not `desktop`. Stop it with `docker compose -f .devcontainer/compose.yaml stop ubuntu`; `mise run up` and `mise run down` are unchanged.
- xrdp: `hooks/desktop-final` drops the generic `vnc-any` and `neutrinordp-any` sessions from `xrdp.ini`, and `test:desktop` asserts that none is left.
- Server: `hooks/sshd-keys-only` falls back to `sshd -T` when the `10-djd.conf` drop-in is missing, instead of passing on the stock layout.
- Shell: `chpwd` lists with `command ls`, and the `tree` alias no longer passes `-N`, so the control bytes of a file name are escaped; ghostty asks before a program writes the clipboard (`clipboard-write = ask`).
- Tests: `tests/tree.sh` leaves nested git repositories, worktrees and submodule entries out of the archive, and `tests/tree-check.sh` has a fixture for them.
- Agents: the pi extensions and the omp plugins are pinned to a version or commit, and the pi thinking level `middium` is `medium`. `guidance.md` says how to bump a pin.
- Mise: the npm lock graph lives in `.mise/locks/` only (the copy nested one `.mise/` level deeper is gone), and `cheat` comes from the aqua backend, which ships linux/arm64.
- Docs: claims that had drifted from the code are fixed (push smoke test, `postinstall` scripts, locale, `djd` commands, directory layout), and `djd doctor` points at `mise dot add` for keeping an edit that a program made.

## 0.0.12 (2026-11-10)

- OrbStack is no longer a VM target: the README recipe, the `orb` backend of `test:vm` and the OrbStack guard in `cloud-init/vm.yaml` are gone. Use Docker (OrbStack's Docker works on a Mac) or multipass; the VM tests run on incus and multipass.
- Docs: `references.md`, `tech.md` and `directory.md` replace `reference.md`; `requirements.md` and `problems.md` come out of `architecture.md`; `ROADMAP.md` and this file replace the planned-work section.
- Removed the i-have-adhd agent skill and its lock file; added `.env.example`, which lists variable names and no secret values.

## 0.0.11 (2026-11-09)

- Image: the mise download store is deleted in the tools layer, 7.66 GB down to 6.39 GB. On a machine `cache_prune_age` is one day and `djd apply` runs `mise cache prune`.
- CI: timeouts follow the measured run times.
- Docs: `how-to.md` is `guidance.md`; `ci.md` is split into `maintenance.md` and `testing.md`; the tools, apps and actions are listed with their repositories.

## 0.0.10 (2026-11-09)

- Dependencies: `jdx/mise-action` 5.2.4 to 5.2.6.

## 0.0.9 (2026-11-09)

- One desktop environment: the `desktop` module and `config.desktop.toml` are gone, the desktop is part of the base, and there is one image, `djd:latest`.
- Added Wireshark, Obsidian, Vicinae, Ferdium and fusuma, and the Japanese input and keyboard settings.
- zsh plugins come from sheldon at pinned revisions (zsh-abbr with zsh-job-queue); aliases that replace a command are mise `[shell_alias]`, shortcuts are zsh-abbr abbreviations, and `.functions` is gone. `djd doctor` checks the plugin lock.
- pi and omp configs moved into `home/.config`; `herdr-dev` is the herdr autostart.
- `cloud-init/vm.yaml` replaces the per-tool files, with hostname `vm` and the user `dayjobdoor`; the Docker image uses the same user and hostname.
- The repository's own mise config, lock and tasks moved into `.mise/`.

## 0.0.8 (2026-11-08)

- `djd` and hooks: a refused apply grants nothing, `djd update` survives a branch without an upstream, and the shell init cache is keyed by its arguments.
- `install.sh`, make and CI verify the mise release and stop parsing `ARGS` as shell; the entrypoint rejects passwords with a newline.
- Tests and workflows: assertions that can fail, and cleanup on every exit.
- Removed the agentOS export and what served it.

## 0.0.7 (2026-11-06)

- The server module refuses an apply that would lock the user out of ssh, and warns when its hardening is removed.
- xrdp restarts once per change, the RDP password reaches the entrypoint as a secret, and apt maintainer scripts no longer see the GitHub token.
- Working ghostty shell integration, init cache keyed by the installed binary, quieter login shells.
- `tag.yaml` queues only real releases, and `push.yaml` publishes only commits on `main`.

## 0.0.6 (2026-11-02)

- Pinned zsh plugins, a single mise pin, an offline lock, hardened workflows.
- A per-container xrdp TLS key, audio cleanup at logout, and a supervised wireplumber.
- `djd doctor` checks what the hooks enforce; conflicts move aside only when dotfiles apply.

## 0.0.5 (2026-11-01)

- xrdp is TLS-only and refuses root logins; Zed telemetry and auto-update are off.
- The four desktop apps (ghostty, Brave, Zed, Zen) are required, each with its trust anchor, and tested in the image and the VM.
- PipeWire audio over RDP, and `test:desktop` launches the apps inside an RDP session.

## 0.0.4 (2026-10-31)

- `test:vm` runs on incus and multipass, with OrbStack as a third backend.
- `djd doctor` fails when the secrets module cannot decrypt.

## 0.0.3 (2026-10-31)

- Release notes list the commits and the image pull commands.

## 0.0.2 (2026-10-31)

- npm and bun follow XDG through the agent module's mise env.

## 0.0.1 (2026-10-31)

- First release: Ubuntu 26.04 dotfiles managed entirely by mise.
