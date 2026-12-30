# Tech

The stack, the constraints on it, the options that were rejected, and the lookup tables of what each piece declares. [architecture.md](architecture.md) shows how the pieces fit together, [problems.md](problems.md) lists the pitfalls, and [directory.md](directory.md) says where each file lives.

## Stack

| Layer | Choice | Constraint that decided it |
| --- | --- | --- |
| Operating system | Ubuntu 26.04 on amd64 and arm64 | Nothing else is a target ([requirements.md](requirements.md#scope)). |
| Machine state | [mise](https://mise.jdx.dev): `mise bootstrap`, `mise dot`, shims and tasks, from the `min_version` in `mise-config/config.toml` | `[bootstrap]` and the dotfile groups exist only in recent releases. The repository is the global mise config. |
| Command line | `djd`, a wrapper over mise tasks written in bash | It forces `LC_ALL=C.UTF-8` and unsets a `MISE_ENV` of your own. |
| Scripts | bash, checked by shellcheck and `shfmt -i 4`; zsh files checked with `zsh -n` | Every file with a `sh` or `bash` shebang is linted. |
| Shell | zsh as the login shell, bash kept working; plugins by sheldon, shortcuts by zsh-abbr, prompt by starship | `.profile` stays POSIX and starts no program. |
| Desktop | XFCE over xrdp (TLS only, no root login), PipeWire audio, fcitx5 with Mozc | Part of the base, so every machine and the image get it. |
| Containers | One Docker image from `ubuntu:26.04`, built by one Dockerfile and compose | No systemd inside; the desktop entrypoint starts xrdp. |
| VMs | cloud-init (`cloud-init/vm.yaml`) on multipass or incus | The same user `dayjobdoor` as the image; the hostname is `vm` here and `container` in compose. |
| Secrets | age ciphertext in the mise `[env]` table of the `secrets` module | Only ciphertext reaches the repository. |
| Agents | pi and omp, with node, bun, python and uv, in the `agent` module | Their config lives under `home/.config/{pi,omp}`. |
| CI | GitHub Actions, run locally with act; images go to GHCR | Every job runs the mise task that you run locally. |

## Constraints

- Tools track `latest` behind `minimum_release_age = "3d"`; only `pi` and `omp` are exempt. GitHub Actions are pinned to commits and move through Dependabot after a seven-day cooldown.
- The system locale stays `C.UTF-8`; only the RDP session is Japanese.
- No committed secrets: [SECURITY.md](../SECURITY.md) is binding, and `.gitignore` carries the paths it names.
- No desktop app installs through `curl | sh`; each is an apt package or a release with a checksum or an attestation.
- A repository task never applies the dotfiles or bootstraps the host that runs it; tests do that in Docker or a VM. The exceptions are the user-level tools that `lint`, `ci` and `pre-commit` install through mise.

## Rejected options

Each row is something that was tried or weighed and left out, with the reason that still holds. The facts behind a row live in the section it links to.

| Option | Why not |
| --- | --- |
| chezmoi, Ansible or Stow next to mise | One tool is enough: `mise bootstrap` covers packages, files, firewall, dotfiles, login shell and tools, and the repository is the global mise config ([architecture.md](architecture.md#the-checkout-is-the-global-mise-config)). |
| `mise bootstrap --from <url> --from-dir ~/.dotfiles` instead of the hand-made clone in `install.sh` | It bootstraps before `djd module add` has written the module selection, and a checkout that you use in place needs a symlink, not a clone. |
| Native `[bootstrap.users]` and `[bootstrap.groups]` for the docker group | They need a fixed user name, while the install runs as whoever calls it, so `hooks/server-post-packages` stays. |
| `[bootstrap.repos]` for the zsh plugins | It clones no submodules, so zsh-abbr (which needs zsh-job-queue) failed to initialize. sheldon checks submodules out at the commit a plugin pins. |
| `latest` for Obsidian, Vicinae and Ferdium (they are `github:` tools pinned to an exact version) | Obsidian's newest release can be mobile-only (v1.13.8 holds an .apk and nothing else), and `latest` would then fail the install on every fresh machine. `mise run bump:apps` moves the pins instead. They were `http:` tools until 0.0.19; that kept a checksum per platform in the config by hand, and mise could not ask them for a newer version. |
| A seccomp profile that allows user namespaces, instead of `--no-sandbox` in the image | It would keep Brave's sandbox on without `SYS_ADMIN`, but it applies only to containers started with it, so `docker run` of the published image would still abort. The repository ships none. One that added `clone`, `unshare` and `setns` to Docker's default made `unshare -Ur true` work, but it killed the XFCE session about 4 s after login (`xfce4-panel` aborted in libwnck with `default_icon_at_size: assertion failed`), and `test:desktop` failed on it twice out of two; Docker's own profile passes. The cause was not established (a guess: image loading falls back to a sandbox that needs more syscalls once user namespaces work). ([problems.md](problems.md#brave-in-a-container-runs-without-its-sandbox)). |
| `security_layer=hybrid` or NLA for xrdp | This xrdp has no NLA, and `hybrid` is not a valid value; it falls back to `negotiate` and re-enables the legacy RDP layer. |
| A global lockfile for machine tools | The Docker image digest is the reproducible artifact; the plan is in [ROADMAP.md](../ROADMAP.md). |
| `APT::Install-Recommends "false"` | Another 0.46 GB, but 359 packages go ([below](#apt-recommends-stay-on)). |

### Apt Recommends stay on

Dropping the Recommends of the apt packages (`APT::Install-Recommends "false"`) was tried and gives another 0.46 GB, but it removes 359 packages, among them the fcitx5 GTK and Qt frontends that Japanese input needs, `dbus-user-session`, the icon theme and the AT-SPI bridge, so the repository keeps the Recommends.

### Secret features of mise that were rejected

mise has four secret features, and this repository uses one of them.

| mise feature | Fits here? |
| --- | --- |
| `[dotfiles]` `encrypt = true` | No. It works only with `mode = "track"`, which uses the history repository of mise. This repository deploys with symlinks. |
| `[dotfiles]` `mode = "fnox"` | No. [fnox](https://fnox.jdx.dev) is a separate tool. It keeps the encrypted file in its own global config on each machine, and `mise dot apply` writes the file into place. Nothing reaches the repository. |
| `[env]` age values, experimental | Yes. The `secrets` module uses it, and that module is the only one that sets `experimental = true`. |
| `[bootstrap.secrets]` | No. It supplies secret inputs to bootstrap templates from environment variables. |

## Modules

A module is the file `mise-config/config.<module>.toml`. `djd module add` and `djd module remove` write the selection to `~/.config/mise/miserc.local.toml` as `env = [...]`, in the order `agent server full warp secrets`.

| Module | apt packages | mise tools | Runs in |
| --- | --- | --- | --- |
| base, from `config.toml` | `ca-certificates curl git zsh sudo locales tzdata less vim unzip tree sqlite3 openssh-client gnupg fastfetch make`, and for the desktop `xfce4 xfce4-terminal xfce4-screenshooter xfce4-taskmanager xfce4-clipman-plugin xfce4-xkb-plugin xrdp xorgxrdp freerdp3-x11 pipewire pipewire-pulse wireplumber pipewire-module-xrdp pulseaudio-utils dbus-x11 fcitx5-mozc language-pack-ja language-pack-ja-base manpages-ja fonts-noto-cjk fonts-noto-color-emoji ghostty brave-browser libasound2t64 mesa-vulkan-drivers xsel xdotool wireshark apparmor libinput-tools libnss3 libgbm1 libcups2t64 libatk-bridge2.0-0t64 libatspi2.0-0t64 libxkbcommon0 libxss1 libxtst6 libsecret-1-0 libnotify4` | `usage starship zoxide fzf ripgrep fd bat lsd sd jq yq delta gh lazygit git-lfs jj jj-starship bottom micro herdr shellcheck shfmt sheldon`, and `zed` and `zen` from GitHub releases; `obsidian`, `vicinae` and `ferdium`, `github:` tools pinned to an exact version; `hackgen`, the HackGen NF font, an `http:` tool pinned to a version and a SHA-256; `ruby` and the gem `fusuma` | every machine, the Docker image included |
| `agent` | `build-essential pkg-config libssl-dev` | `node` at the lts channel, `bun`, `python`, `uv`, `pi`, `omp`, `skills` | the Docker image, machines for agents |
| `server` | `openssh-server avahi-daemon ufw docker.io docker-compose-v2 docker-buildx` | `lazydocker` | VMs |
| `full`, which requires `agent` | 35 packages, counted in the section below | 171 tools | opt-in, and the weekly CI |
| `warp` | `cloudflare-warp`, from Cloudflare's apt repository | none | VMs and real hosts, never the Docker image |
| `secrets` | none | none | machines you own, never sandboxes |

What each module declares besides packages and tools, by `mise bootstrap` part:

| Module | `files` | `services` and `firewall` | Dotfile group | Login shell | Hooks | `[env]` |
| --- | --- | --- | --- | --- | --- | --- |
| base | `/etc/locale.conf` with `C.UTF-8`, `90djd-conffiles` (`pre-packages`), `djd-electron` (an AppArmor profile) | | `home` | `zsh` | `pre-user`, `pre-dotfiles`, `final` | `ZED_UPDATE_EXPLANATION` |
| `agent` | | | | | | npm and bun locations, `DO_NOT_TRACK`, `PI_CODING_AGENT_DIR`, `OMP_PROFILE`, `PI_CONFIG_DIR`, `PI_NATIVES_DIR` |
| `server` | `10-djd.conf`, `daemon.json` | docker restarts when `daemon.json` changes, ufw rules | | | `post-packages`, `pre-dotfiles` | |
| `full` | | | | | | |
| `warp` | | | | | | |
| `secrets` | | | | | | age ciphertext values, none committed today |

`full` declares only packages, tools, and the cargo and rust `[settings]`. `secrets` sets `experimental`, `age.key_file`, and `age.strict` in `[settings]`. The base also declares the apt source of Brave under `[bootstrap.apt.sources.brave-browser]`. `warp` declares only the apt source of Cloudflare under `[bootstrap.apt.sources.cloudflare-warp]` (suite `resolute`, one pinned key fingerprint) and the package `cloudflare-warp` (77 MB to download, 218 MB installed, 45 packages with its dependencies, WebKitGTK among them). It stays out of the image because a connected client takes over the routes and DNS of the machine, and a tunnel in a container needs `NET_ADMIN` and `/dev/net/tun`, which compose does not grant; `warp-svc` did start in a container, but no tunnel was tried there.

### Files that modules manage

Base:

- The dotfile group `home`.
- The login shell `zsh`.
- `/etc/locale.conf` set to `C.UTF-8`.
- Ten zsh plugins, named in `home/.config/sheldon/plugins.toml` and pinned to a commit each with `rev`: zsh-defer, zsh-completions, fast-syntax-highlighting, zsh-autosuggestions, zsh-autopair, zsh-abbr, forgit, git-open, autojump and enhancd. autojump's `rev` is a master commit, because the release starts with `python`, which Ubuntu does not have. forgit is only its command on `PATH` (`git forgit add`, `git forgit log`), because its plugin file defines about 30 aliases, and git-open is only its command too (`git open`). enhancd replaces `cd` and keeps its history in `$XDG_STATE_HOME/enhancd`; autojump and zoxide both stay. fzf is not a plugin: `fzf --zsh` comes from the mise tool, so the scripts always match the binary. sheldon, a base tool, checks them out under `~/.local/share/sheldon/repos` and writes `plugins.lock` beside them; `hooks/sheldon-lock` runs `sheldon lock` in the `final` hook, and the Dockerfile runs it after its dotfiles pass. zsh-abbr's submodule zsh-job-queue comes with it. To update a plugin, set a newer `rev` and run `djd apply`. The abbreviations are `home/.config/zsh-abbr/user-abbreviations`, and the aliases that replace a command are `[shell_alias]` entries of `config.toml`.

`agent`:

- `~/.config/pi/agent` and `~/.config/omp/profiles/god/agent`, from `home/.config/pi/` and `home/.config/omp/`: the settings, instructions and extensions of pi and omp, and omp's skills, which are [copies](maintenance.md#update-the-omp-skills). The `agent` module points both tools there with `PI_CODING_AGENT_DIR` and `OMP_PROFILE`.
- `[env]` values that every program started through a mise shim sees, in any shell type: the npm and bun locations, and `DO_NOT_TRACK=1`. `sh -c`, `bash -lc`, and `zsh -lc` do not see them, because none of them is a shim. `echo $DO_NOT_TRACK` in `zsh -lc` prints nothing.
- `[env]` wins over `profile.local` for the tools that mise shims start. With `export DO_NOT_TRACK=0` in `~/.config/djd/profile.local`, `zsh -lc` prints `0` and a shimmed tool still sees `1`. The same key in `~/.config/mise/config.local.toml` overrides it.
- `pi` and `omp` are the exception to `minimum_release_age = "3d"` (`minimum_release_age_excludes` in `config.agent.toml`): they install on the day they release, because they release often and the owner wants each release at once.

`server`:

- The sshd drop-in `/etc/ssh/sshd_config.d/10-djd.conf` allows keys only, denies root login and X11 forwarding and sets a 60-second keepalive (`ClientAliveInterval`, three misses drop the session). The `pre-dotfiles` hook `hooks/server-pre-dotfiles` checks it.
- ufw denies incoming traffic, limits 22/tcp, and allows 3389/tcp from private networks only. No mDNS rule exists, because `before.rules` of ufw already accepts multicast.
- `/etc/docker/daemon.json` binds published ports to `127.0.0.1` by default, through `ip` and `default-network-opts`, and sets `log-driver` to `local`, which rotates container logs. docker restarts when the file changes.
- The `post-packages` hook refuses the apply before the drop-in is written when it would lock the user out once passwords and root login are off and the firewall allows port 22 only. The refusals, the `docker` group step and `DJD_SKIP_SSH_CHECKS=1` are in [Bootstrap phases and hooks](#bootstrap-phases-and-hooks), step 2.
- `djd module remove server` deletes the sshd drop-in and `daemon.json`, so password logins and published ports on every address return. It leaves the packages and the ufw rules, so SSH stays reachable, and it prints a warning.

The desktop, which is part of the base:

- The desktop session is Japanese: `~/.xsession` exports `LANG=ja_JP.UTF-8`, and `language-pack-ja-base` generates that locale. `/etc/locale.conf` stays `C.UTF-8`, as the Docker image's `LANG` does, so agents and ssh logins stay English.
- `home/.xsession`, with the fcitx5, ghostty, zed, fusuma and wireshark configs under `home/.config/`. `~/.xsession` starts the audio daemons for the session, as the diagram below shows.
- Japanese input is fcitx5 with Mozc. Ubuntu's fcitx5 ships no XDG autostart entry, and the `final` hook purges im-config, which would otherwise start it, so `home/.config/autostart/org.fcitx.Fcitx5.desktop` starts it with the session. Without a `~/.config/fcitx5/profile`, fcitx5 builds its input method group from `/usr/share/fcitx5/default/ja_JP` (the session's `LANG`), which picks `mozc`, and `ActiveByDefault=True` in `home/.config/fcitx5/config` turns it on in every new window. The profile stays out of `home/`, because fcitx5 saves it through a rename, which would replace a link.
- Audio over RDP comes from the package `pipewire-module-xrdp`. An XDG autostart entry of that package loads `xrdp-sink` and `xrdp-source` into the session's PipeWire and makes them the defaults through `pactl`, from `pulseaudio-utils`.
- The four required apps. `ghostty` comes from the Ubuntu archive. `brave-browser` comes from Brave's apt repository, declared in `[bootstrap.apt.sources.brave-browser]` with `suites = "stable"` and three pinned key fingerprints. `zed` and `zen` are `github:` tools at `latest`, with a per-platform `asset_pattern`. [architecture.md](architecture.md#the-desktop-apps-each-carry-a-trust-anchor) explains what verifies each one.
- The extra apps. `wireshark` comes from the Ubuntu archive, and `hooks/desktop-final` answers its debconf question so that `dumpcap` captures for the group `wireshark`, which the user joins (log in again). `obsidian`, `vicinae` and `ferdium` are `github:` tools pinned to an exact version, with the asset named per platform and no checksum kept in the config (mise checks the digest that GitHub reports for each file, and its attestation where there is one); their postinstalls link one program into the tool's `bin/` and write a menu entry and an icon. Obsidian and Ferdium are Electron apps: `/etc/apparmor.d/djd-electron` lets those two programs use user namespaces, so their Chromium sandbox works under Ubuntu's AppArmor restriction (`hooks/desktop-final` loads it where AppArmor runs; the Docker image has none, so it adds `--no-sandbox` to their entries, as it does for Brave). The `fusuma` gem needs `libinput-tools` and the group `input`; `home/.config/fusuma/config.yml` is its gesture map, started with `fusuma -d`. `home/.config/wireshark/language` sets the Wireshark interface to Japanese.
- Each app has an XFCE menu entry. Brave and ghostty use the entries of their packages. The `postinstall` of `zed` and `zen` writes `~/.local/share/applications/dev.zed.Zed.desktop` and `zen.desktop` with `Exec` on the mise shim, and installs the icon. `filter_bins = "zen"` keeps `zen-bin`, `updater`, `pingsender`, and `gfxtest` off `PATH`.
- The `postinstall` of `zen` also writes `distribution/policies.json` with `DisableAppUpdate` and `DisableTelemetry`, and the module's `[env]` sets `ZED_UPDATE_EXPLANATION` for Zed, so neither app replaces files in the mise install directory ([problems.md](problems.md#the-in-app-updaters-of-zed-and-zen) and [SECURITY.md](../SECURITY.md) give the reasons).
- The Docker image, not the base config, writes user-level `~/.local/share/applications/` entries for Brave, Obsidian and Ferdium that add `--no-sandbox` to every `Exec` line.
- `tests/desktop-apps.sh` checks all four apps, and that the extra apps are on `PATH` with a working menu entry. `.mise/tasks/test/desktop` runs it in the image with `DJD_APPS_LAUNCH=1`, which also starts Brave and Zen headless and opens a new window for ghostty and Zed inside the RDP session, and `tests/vm-checks.sh` runs it in the VM without the variable.
- HackGen NF is the `http:hackgen` tool, pinned to a version and a SHA-256. Its `postinstall` copies the `.ttf` files to `~/.local/share/fonts/HackGen` and runs `fc-cache -f`, and the install fails without `fc-cache`. `ubuntu:26.04` has none, and the base declares no `fontconfig` package: it comes in as a dependency of `libpango-1.0-0` and the Qt GUI libraries (checked in the image, December 2026). `hooks/desktop-final` makes no download, and no `.version` stamp file exists any more.
- The `final` hook purges light-locker, xscreensaver, im-config, and the pulseaudio daemon, which would claim the pulse socket next to pipewire-pulse. It sets `security_layer=tls` in `/etc/xrdp/xrdp.ini` and `AllowRootLogin=false` in `/etc/xrdp/sesman.ini`, and it restarts a running xrdp once per change, because the daemon keeps the values it started with (with an RDP session open it prints the restart command instead, and the next apply tries again; `djd doctor` reads the files, and `tests/vm-checks.sh` compares the daemon's start time). Never write `security_layer=hybrid` there. See [RDP security](problems.md#rdp-security-and-known-limits).
- `/etc/apt/apt.conf.d/90djd-conffiles` sets `--force-confdef` and `--force-confold` for every apt run on the machine, so `djd update` keeps the edited xrdp conffiles and never stops at dpkg's conffile prompt. A new maintainer version lands beside the file as `*.dpkg-dist`.
- The dotfile `home/.config/zed/settings.json` turns Zed's telemetry and auto-update off. Zed may rewrite the file through its symlink.

How `~/.xsession` starts audio, read from `home/.xsession`:

```mermaid
flowchart TD
    X["xrdp login"] --> XS["~/.xsession under dbus-launch"]
    XS --> Q{"pipewire installed and<br>pw-cli info 0 gets no answer?"}
    Q -->|"no, a server already answers"| XF["startxfce4, without exec"]
    Q -->|yes| PW["start pipewire"]
    PW --> XF
    PW --> S["background supervisor"]
    S --> W{"pipewire answers within<br>600 polls, 0.1 s apart?"}
    W -->|no| E["one line to ~/.xsession-errors<br>no wireplumber, no pipewire-pulse"]
    W -->|yes| PP["pipewire-pulse"]
    PP --> WP["wireplumber, started again after it dies,<br>given up after 5 runs in a row under 30 s"]
    XF --> AU["autostart entry of pipewire-module-xrdp<br>xrdp-sink and xrdp-source become the defaults"]
    XF -->|"desktop exits"| K["kill the supervisor and the pipewire it started"]
```

- The desktop does not wait for the audio daemons. The supervisor polls first because wireplumber exits when it starts before the server answers.
- `pw-cli` is asked, and the socket file is not tested. A socket file that a dead server left behind does not count, and a server that already answers is never touched or killed. In a VM, systemd's socket-activated server should answer the check, so that nothing starts twice. That case was not tested in a VM.
- The supervisor ends its own wireplumber and pipewire-pulse when it gets TERM. Logging out would otherwise leave the daemons running, and the supervisor would start a wireplumber against the dead session bus. A session that only disconnects keeps running and loses nothing.
- Two limits remain. `pipewire-module-xrdp` loads its module from a background `pw-cli`, so each login leaves one idle `pw-cli` behind. Nothing restarts `pipewire-pulse` or the pipewire server when either dies, and a `wireplumber` that dies five times in a row within 30 s of starting stays off until the next login.

`secrets`: `[env]` values stored as age ciphertext.

### Size of the full module

The `full` module has 35 apt packages. 23 are CLI packages, such as build libraries and network tools. 12 are GUI libraries and programs that no longer wait for a desktop selection, because the desktop is part of the base. They are GTK and WebKit development libraries, flatpak, and a terminal music stack (`mpd`, `mpc`, `ncmpcpp`). ruby comes from mise only, and sqlite3 and fastfetch come from the base apt list. hurl is compiled with cargo during the install, because its release binary needs a libxml2 that 26.04 does not have. vegeta and taskctl install on amd64 only.

These commands regenerate the counts. They print 171 tools and 35 apt packages.

```sh
awk '/^\[tools\]/{t=1;next} /^\[/{t=0} t&&/^"?[a-z]/' mise-config/config.full.toml | wc -l
awk '/^\[bootstrap.packages\]/{p=1;next} /^\[/{p=0} p&&/^"apt:/' mise-config/config.full.toml | wc -l
```

Plan for at least 10 GB of free disk. That figure is an estimate. One install of 155 of the 181 tools that the module had then (it has 171 now, after `fnox` and `vhs` joined and twelve entries went) used 7.5 GB of installs plus 2.5 GB of cache. It was measured once, in October 2026, on an arm64 Mac running OrbStack. The other 26 tools, and the two added since, were not measured.

## djd commands

`home/.local/bin/herdr-dev` starts herdr with the dev preset (see `~/.config/zsh/.zprofile` below), `home/.local/bin/x` prints an ASCII-art picture, and `home/.local/bin/sec NAME` appends `NAME=<random>` to `$ENV_FILE` (default `.env`), creates a new file private, and refuses a name that is already there. `home/.local/bin/djd` routes `djd <cmd> [args]` to `mise run djd:<cmd> [args]`. It runs from `$HOME` with `MISE_TASK_RUN_AUTO_INSTALL=false` and `LC_ALL=C.UTF-8`. Plain `djd` lists the commands. `install.sh` ends by running this wrapper, so it gets the same environment.

| Command | Does |
| --- | --- |
| `djd apply [flags]` | Runs `mise bootstrap --yes --update`, clears the shell init caches, and runs `mise cache prune`, which deletes the archives that mise has not read within `cache_prune_age` (one day). It moves no file itself. Real files that a dotfile would replace are moved aside by the `pre-dotfiles` hook (see Bootstrap phases and hooks). |
| `djd update` | Runs `git fetch` and `git merge --ff-only @{u}`, then `mise self-update`, then `djd apply --upgrade`. It prints a message and skips the pull when `~/.dotfiles` is not a git checkout, when no branch is checked out (a detached HEAD, which a jj colocated checkout always has), or when the branch has no upstream. A dirty file that the update does not touch stays. |
| `djd status` | Prints the checkout path and commit, the selected modules, and `mise bootstrap status`. |
| `djd doctor` | Checks Ubuntu 26.04 (`VERSION_ID`), the `~/.config/mise` link, the zsh login shell, `bootstrap status --missing`, the sheldon lock (it has to exist, be readable, be newer than `plugins.toml`, and name directories that are there), and `dot status --missing`, and lists each dotfile that is not applied. Hooks are imperative and `bootstrap status` cannot see what they enforce, so it also checks them. With `server` selected, it checks that sshd is keys-only through `hooks/sshd-keys-only`, which evaluates `sshd -T -C` for the current user whenever a `Match` line exists. It always checks `security_layer=tls` in the `[Globals]` section of `xrdp.ini` and `AllowRootLogin=false` in the `[Security]` section of `sesman.ini`, because every machine has xrdp. With the `secrets` module selected, it also checks that `~/.config/djd/age.txt` exists, has no group or other permission bits (mode 0600 and 0400 pass), and decrypts every value. Exits with code 1 on any failure. |
| `djd module list` | Prints each module and whether it is selected. It rejects module names (exit 2). |
| `djd module add <module>...` | Selects the modules (a missing or unknown name exits 2 with a message) and applies the selection. `full` selects `agent` too. Prints a warning when `secrets` and `agent` are both selected, because every agent tool then sees the decrypted values. Prints a warning when `server` is not selected, because every machine runs xrdp and only `server` carries the RDP firewall rules. |
| `djd module remove <module>...` | Unselects the modules, unapplies their files, and applies what remains. A module that was never applied causes no error. It refuses to remove `agent` while `full` is selected (exit 2). The packages stay. |
| `djd secret keygen` | Creates the age key at `~/.config/djd/age.txt`, and refuses to overwrite an existing key. |
| `djd secret set <name>` | Encrypts a prompted value into the secrets module. The task is `raw=true` ([problems.md](problems.md#secrets) says why). |

Only `djd module` and `djd secret` declare arguments, so only their `--help` lists them. `djd apply`, `djd update`, and `djd status` pass extra flags to the mise command they run, as in `djd apply --upgrade`. `djd doctor` ignores them. The `djd` wrapper unsets your own `MISE_ENV`, which would otherwise replace the module selection, and `install.sh` inherits that through the wrapper.

## Repository tasks

Run repository tasks with `mise run <task>` and pass arguments directly, as in `mise run build full`. `mise tasks ls` lists them. Before mise exists, run `./install.sh` directly. Machine operations use `djd apply`, `djd update`, `djd status`, `djd doctor`, `djd module` and `djd secret`, so they keep the wrapper's locale and working directory.

Repository tasks (`.mise/config.toml` and the files of `.mise/tasks/`):

| Task | Does |
| --- | --- |
| `lint` | Runs `lint:shell`, `lint:config`, `lint:workflows`, `lint:design`, `lint:docs` and `lint:secrets` in parallel. |
| `lint:fix` | Rewrites shell and mise TOML formatting. |
| `pre-commit` | Scans staged changes with gitleaks. |
| `build [latest\|full]` | Builds `djd:latest` or `djd:full`; needs `GITHUB_TOKEN` set. |
| `test`, `test:desktop` | Test the image, building it first. |
| `test:offline`, `test:vm` | Offline tests in an existing `djd:latest`; the VM install test. |
| `ci [job]` | Runs the `lint` and `image` jobs of `ci.yaml` with act. |
| `bump:apps` | Pins the newest eligible release of Obsidian, Vicinae and Ferdium. |
| `shell`, `up`, `down` | Open a shell in `djd:latest`; start and stop the desktop container. |

## Bootstrap phases and hooks

`mise bootstrap --help` documents the order (the `min_version` in `mise-config/config.toml` is the release that this repository follows). It applies the parts that the config declares in this order, and the `--only` and `--skip` flags take the part names. The table lists only the parts that this repository uses, with the hooks that run around them. It leaves out `accounts`, `plugins`, `repos`, `compose`, the shell-activation, macOS and systemd-unit parts, and the `bootstrap` task, because the repository declares none of them. The row numbers are this table's own order, not mise's step numbers.

| # | Part | Hook around it | Declared by | The hook does |
| --- | --- | --- | --- | --- |
| 1 | `files` with `phase = "pre-packages"` | | | |
| 2 | `packages` | `post-packages`, right after | `server` | Runs `hooks/server-post-packages`. It refuses the apply, before step 3 writes the sshd drop-in, when the apply runs as root, when `~/.ssh/authorized_keys` (or `authorized_keys2`) holds no key, or when sshd listens on a port other than 22. Only after those checks does it add the user to the `docker` group. `DJD_SKIP_SSH_CHECKS=1` skips the refusals, and the hook still adds the user to the group. |
| 3 | the other `files`, then `services`, then `firewall` | | | |
| 4 | `dotfiles` | `pre-dotfiles`, before | base | Run `hooks/dotfile-conflicts <group>` for the dotfile group `home`. It deletes a real file that equals its `/etc/skel` copy, and moves any other real file that a dotfile would replace to `<file>.djd-backup-<epoch>-<pid>`, where `<epoch>` is the time in seconds and `<pid>` is the process ID of the hook. |
| 4 | `dotfiles` | `pre-dotfiles`, before | `server` | Runs `hooks/server-pre-dotfiles`, which fails the apply unless the sshd drop-in is in effect (`hooks/sshd-keys-only` makes the check, and `djd doctor` shares it). It also reloads sshd once per change of the drop-in. It runs after the base hook, so an apply that fails here can leave files moved aside. |
| 5 | `user` (the login shell) | `pre-user`, before | base | Switches the login shell to zsh through sudo. |
| 6 | `tools` | | | |
| 7 | `final-hook` | `final` | base | Runs `hooks/desktop-final`, then `hooks/sheldon-lock` (`sheldon lock`, which fetches the zsh plugins at their pinned `rev`; it does nothing where sheldon is not installed yet). It purges the packages that break xrdp sessions (it waits up to 120 s for the dpkg lock), sets up the groups and the AppArmor profile of the desktop apps, makes xrdp TLS-only without root logins or generic proxy sessions, and restarts a running xrdp once per change (not while an RDP session is open, when it says so and the next apply tries again). |

A standalone `mise dot apply` also runs the `pre-dotfiles` and `post-dotfiles` hooks. mise runs the hooks of every selected module in order, base first, and only when their part runs, so `djd apply --dry-run`, `--skip dotfiles`, and `--only` without `dotfiles` move no file. mise runs hooks and the `bootstrap` task on every run, so a hook must be safe to repeat. [architecture.md](architecture.md#hooks-live-in-the-module-that-needs-them) gives the reasons for each hook.

The sshd check of `hooks/sshd-keys-only` covers the effective settings of the current user, not every possible login. [problems.md](problems.md#sshd-match-blocks-are-only-partly-covered) gives its scope.

## Shell startup files

| File | Read by | Does |
| --- | --- | --- |
| `~/.profile` | bash login shells and zsh through `.zshenv` | Sets the XDG directories, `DJD_DIR`, `PATH` with the mise shims and `~/.local/bin`, `LANG`, `TZ` with the default `Asia/Tokyo`, `EDITOR`, and the history files `PYTHON_HISTORY` and `NODE_REPL_HISTORY`. less keeps its history under the XDG state directory by its own rule, so `.profile` does not set `LESSHISTFILE`. Then reads `~/.config/djd/profile.local`. It is POSIX and has no side effects. |
| `~/.zshenv` | every zsh | Sets `skip_global_compinit=1`, so that the `compinit` of `/etc/zsh/zshrc` does not drop `.zcompdump` into `ZDOTDIR`. Sets `ZDOTDIR=~/.config/zsh` and sources `.profile`. |
| `~/.config/zsh/.zshenv` | every zsh that starts with `ZDOTDIR` already exported, which is a nested shell | Sources `~/.zshenv`, so nested shells load `.profile` too. |
| `~/.config/zsh/.zprofile` | zsh login shells | Starts herdr on a real terminal, through `herdr-dev` (`~/.local/bin/herdr-dev`), which first ensures the dev preset tabs: 101 (`btm`), 102 (`fastfetch`), Dev, Docs (when `pi` is installed) and lazydocker (when `lazydocker` is installed, which only `server` does, and docker answers). `HERDR_DEV_CWD` (default `~/.dotfiles`) and `HERDR_DEV_DATA` set where the preset starts and looks for `cat.txt`. It does not start herdr when `DJD_NO_MUX` is non-empty (the Docker images set it to 1), nor inside herdr or another shell, nor in an IDE terminal, nor when stdin is no terminal, nor for `zsh -lic cmd`. |
| `~/.config/zsh/.zshrc` | interactive zsh | Sets up history, completion (a dump younger than a day is reused with `compinit -C`), `mise activate` first, so that the tool inits after it find the installed binaries and not the shims, then the zsh plugins through `sheldon source` (before compinit, so zsh-completions' fpath is indexed), then starship, zoxide, fzf, atuin when installed (after fzf, so atuin owns Ctrl-R), and the completions of omp and mise (sourced after the prompt), and reads `$ZDOTDIR/.zshrc.local`. uv's completion (569 KB, 90 ms to source) is a file `_uv` in an fpath directory under `~/.cache/zsh/init`, which zsh autoloads on the first Tab after `uv`; making a new one deletes the compinit dump, so that the next `compinit` scans fpath. After a full `compinit` (a dump older than a day) the dump is touched, because `compinit` re-dumps only when the number of completion files changed and would otherwise leave it old, so that every later start took the full branch. The cached inits and the dump are also compiled with `zcompile`, and zsh sources the `.zwc` when it is newer. On a pty in the image, the deferred work (plugins, completions) was done after 407 ms at the median and 330 ms with these changes (10 runs each, alternating; the first prompt did not change measurably, about 45 ms of `.zshrc`). The cached tool inits are keyed by the tool, its resolved binary path, and the init command line itself (no checksum, so no fork), so an upgrade or an edited argument regenerates them. It exports `DJD_ARCH=x86_64` on x86_64, for the arch badge of starship. Without a terminal on stdin (`zsh -ic cmd` of an agent) it skips the plugins, fzf and atuin, which need a line editor, and defers nothing. Without sheldon, or with a missing or stale lock (older than `plugins.toml`), it loads no plugin and prints nothing. Its `chpwd` hook runs `ls -la` in the top-level shell when stdout is a terminal, and not in a `-c` command. |
| `~/.config/zsh/.zlogin` | zsh login shells | Prints an interactive banner with fortune and cowsay, when installed. fortune is in `/usr/games`, which ssh and RDP logins have on `PATH` and `docker run` does not. Prints a second banner with figlet and lolcat, when installed. A login shell that runs a command (`zsh -lc`, `zsh -lic`) prints nothing. |
| `~/.config/zsh/.zlogout` | interactive zsh login shells, on exit | Runs fastfetch. `zsh -lc` does not read it, and `zsh -lic cmd` reads it but prints nothing. |
| `~/.bash_profile` and `~/.bashrc` | bash | `.bash_profile` sources `.profile` and `.bashrc`; `.bashrc` sources `.profile` only when `DJD_DIR` is unset. They run the interactive-only setup: history (appended, not overwritten), starship, zoxide, omp completions, and `mise activate` before them, then reads `~/.config/djd/bashrc.local`, so that the cached inits are keyed by the installed binary's path. starship's init keeps the `PROMPT_COMMAND` it finds, so mise's hook survives. `.bashrc` exports `DJD_ARCH` like `.zshrc`. |

Three tool configs are linked from `home/.config/` and have no table of their own. `cheat/` holds `conf.yml` and 16 personal sheets (the tools of this repository; `cheat` itself is a `full` tool). `gh/config.yml` sets the git protocol to https (the same path as the gh credential helper in `git/config`, and the sandboxes hold no SSH key for GitHub) and an alias; the login (`gh/hosts.yml`) is gitignored. `ripgrep/config` adds `--hidden` and leaves out `.git` and `vendor`; only the `rg` alias points `RIPGREP_CONFIG_PATH` at it, for what is typed at a prompt. An exported variable would reach every child of a herdr pane, the rg of pi and omp included, and `--hidden` would make their searches cover dotfiles. `git/config` has the `[filter "lfs"]` of `git-lfs`, a base tool, with `required = true`.

## Environment variables

The tables group the variables by where they matter. The scope names are install (`install.sh` and the djd tasks), login (login shells and anything that sources `.profile`), shim (a program started through a mise shim), image (the Docker image environment), build (a Docker build), tasks (the repo tasks), and compose (`.devcontainer/compose.yaml`).

### Install and djd

| Variable | Scope | Default | Effect |
| --- | --- | --- | --- |
| `DJD_DIR` | login | `~/.dotfiles` | Path of the checkout, which `.profile` always exports as `$HOME/.dotfiles`. It is not an override: `install.sh` and the djd tasks always use `~/.dotfiles`, because mise reads `~/.config/mise` and `dotfiles.root` there. |
| `DJD_REPO` | install | the GitHub URL of this repository | Repository that `install.sh` clones. |
| `DJD_SKIP_SSH_CHECKS` | install, tasks | unset | When exactly `1`, the server module's `post-packages` hook skips its refusals (no authorized key, root, a port other than 22). For a machine that is reached through a console, `incus exec` or `multipass exec`. `test:vm` sets it. |
| `MISE_VERSION` | install | the `min_version` of `mise-config/config.toml`, with a `v` prefix | mise release that `install.sh` installs when mise is missing or older than `min_version`. A value in the environment overrides the release to install, with or without the `v`. Without a `min_version`, `install.sh` stops. |
| `DJD_BOOTSTRAP_FLAGS` | install | empty | Extra flags that `djd apply` passes to `mise bootstrap`. The Docker build passes `--skip tools,dotfiles`, `--only tools`, and `--only dotfiles`. |
| `MISE_ENV` | install, shim | unset | The module selection, which mise reads from `miserc.local.toml`. The `djd` wrapper, and so `install.sh`, and `djd module` unset a value of your own. A shimmed process passes it to its children, where it outranks a project's `.miserc.toml` (see [the module selection](problems.md#a-project-that-selects-its-own-mise-environment-hides-the-modules)). |
| `LC_ALL` | install | `C.UTF-8` | The `djd` wrapper forces it, because mise matches the English ufw output. `tests/vm-checks.sh` sets it too. |

### Login shells

| Variable | Scope | Default | Effect |
| --- | --- | --- | --- |
| `LANG` | login, image | `C.UTF-8` | `.profile` keeps a value that is already set. The images set `LANG=C.UTF-8` themselves, because `docker run` and `docker exec` read no `.profile`. `/etc/locale.conf` sets the system locale to `C.UTF-8` too; only the desktop session switches to `ja_JP.UTF-8`. |
| `TZ` | login | `Asia/Tokyo` | Time zone of login shells. `.profile` keeps a value that is already set. `docker exec` and shims do not read it, so a plain `docker run` of the image reports `UTC`. |
| `DJD_NO_MUX` | login, image | unset | When non-empty, `.zprofile` does not start herdr. The Docker images set it. |
| `DJD_ARCH` | interactive shell | unset | `.zshrc` and `.bashrc` set it to `x86_64` on x86_64 hosts. The `env_var.DJD_ARCH` module of `starship.toml` shows it as the arch badge. |

### Tokens

| Variable | Scope | Default | Effect |
| --- | --- | --- | --- |
| `GITHUB_TOKEN` | tasks, CI | none | A token without scopes, which only lifts the anonymous GitHub rate limit. `mise run build` and `mise run ci` stop when it is unset, and `test` and `test:desktop` build first, so they stop too. An empty `GITHUB_TOKEN=` runs anonymously. Never use `gh auth token`, which carries every scope of your login. `test:vm` hands it to mise in the VM when it is set. Builds pass it to Docker as a BuildKit secret. |
| `MISE_GITHUB_TOKEN` | build, install | none | The name that mise reads. The Dockerfile mounts the secret under it in the second `RUN`, `test` and `full-weekly.yaml` set it from `GITHUB_TOKEN`, and a curl install can pass it. The narrower name keeps gh and other tools from picking the token up inside the build. |

### Docker build and tests

| Variable | Scope | Default | Effect |
| --- | --- | --- | --- |
| `DJD_MODULES` | build | `agent` | Build argument of the Dockerfile. It lists the modules that a flavor installs. |
| `DJD_REVISION` | build, image | `unknown` | Build argument of the Dockerfile. `mise run build` sets it from `git describe --always --dirty` (a build from a modified tree ends in `-dirty`, and it is `unknown` without git), `push.yaml` sets the full commit SHA, and the builds of `compose.yaml` and `devcontainer.json` leave it unset. `djd status` prints it when the checkout has no `.git`. |
| `DJD_KEEP_VM` | tasks | unset | When exactly `1`, `test:vm` keeps its VM after the run. Any other value deletes it. |
| `DJD_APPS_LAUNCH` | tasks | unset | When `1`, `tests/desktop-apps.sh` also starts the four apps. `test:desktop` sets it. |
| `DJD_TEST_VM` | tasks | unset | `tests/vm-checks.sh` refuses to run unless this is `1` and exits 2. Only `test:vm` sets it, inside the VM. The script changes the machine it runs on. |

### Compose

| Variable | Scope | Default | Effect |
| --- | --- | --- | --- |
| `PASSWORD` | compose | required | RDP password of the desktop container. Set it in `.devcontainer/.env`. It must not contain a newline: the entrypoint exits 2 for one, because `chpasswd` reads one `user:password` pair per line. |
| `TUNNEL_TOKEN` | compose | none | Token of the optional cloudflared service, which is commented out in `compose.yaml`. When you enable it, the token goes in `environment` and not on the command line. |

A value that you export in your shell wins over `.devcontainer/.env` for `PASSWORD`. `PASSWORD` feeds the `djd_rdp_password` secret, which `docker compose config` does not render, so this was checked by reading `/run/secrets/djd_rdp_password` in a throwaway compose project whose `.env` held another value: the exported value was the one in the file. The name is generic, so a stray export silently becomes the RDP password. `PASSWORD` and `TUNNEL_TOKEN` are secrets.

Precedence in login shells and tools:

1. `.profile` keeps a value that is already set for the XDG variables, `LANG`, `TZ`, and `EDITOR`. It always sets `DJD_DIR`, `PYTHON_HISTORY`, and `NODE_REPL_HISTORY`. It reads `profile.local` last, so a value there wins in login shells.
2. The `[env]` table of a module reaches programs that start through a mise shim and interactive shells with `mise activate`. It does not reach `sh -c`, `bash -lc`, or `zsh -lc`.
3. For a shimmed program, `[env]` wins over `profile.local`. To override an `[env]` key there, set it in `~/.config/mise/config.local.toml`.

[SECURITY.md](../SECURITY.md#local-overrides) lists the machine-local override files.

## Docker images

[architecture.md](architecture.md#docker-images-are-one-dockerfile-in-two-passes) explains how the Dockerfile builds them.

| Image | Modules | Use |
| --- | --- | --- |
| `ghcr.io/dayjobdoor/dotfiles:latest`, also tagged `X.Y.Z` and `X.Y` | `agent` on the base, which includes the desktop | Agent sandbox, devcontainer and XFCE over RDP. `.devcontainer/compose.yaml` builds the same image locally and publishes RDP on `127.0.0.1:3589`. `mise run up` starts it. |
| `djd:full`, local only and not published | `agent` and `full` | The full toolbox. `mise run build full` builds it. `full-weekly.yaml` builds it weekly, runs `djd doctor` and `hurl --version` in it, and then runs `djd update && djd doctor`. |

Every image sets `DJD_NO_MUX=1`, `DEBIAN_FRONTEND=noninteractive`, and `LANG=C.UTF-8`, and puts the mise shims on `PATH`. The images that `mise run build` and `push.yaml` build also carry the commit in `DJD_REVISION`. Start the containers with `--init`, so that an init process reaps zombies. `compose.yaml` and `devcontainer.json` set it, and `mise run shell` passes it.
