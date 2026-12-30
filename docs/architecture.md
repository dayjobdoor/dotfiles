# Architecture

This page explains how the repository is built and why. [requirements.md](requirements.md) says what it has to deliver, [tech.md](tech.md) holds the stack, the rejected options and the lookup tables, [problems.md](problems.md) lists the pitfalls, [directory.md](directory.md) says where files live, and [maintenance.md](maintenance.md) and [testing.md](testing.md) describe the workflows and the tests with the procedures for each.

These dotfiles bring an Ubuntu 26.04 machine on amd64 or arm64 to a known state. `mise bootstrap` does all of the work: system packages, system files, the firewall, dotfiles, the login shell, and tools. The repository is the global mise config, and `djd` is a thin command-line tool over mise tasks.

## The checkout is the global mise config

`install.sh` links `~/.config/mise` to the `mise-config/` directory of the checkout, so mise reads the repository as its global config. The directory has that name because both `mise/` and `.config/mise/` would make mise treat the checkout itself as a project config.

## Dotfiles are one symlink per file

This repository links dotfiles through the `symlink-each` mode of mise. Every file becomes its own link, such as `~/.config/git/config` pointing to `~/.dotfiles/home/.config/git/config`, and every directory stays real.

Editing a deployed file edits the checkout. Programs that write next to their config, such as fcitx5, write into `~` and never into the repository. A symlink to a whole directory would let them write into the repository.

`~/.dotfiles` can itself be a symlink to a checkout elsewhere, because `install.sh` creates it. Moving the checkout then means relinking one path. The links stay absolute, which is the mise default, because `~` never moves on these machines.

## One install path covers three situations

`install.sh` runs the same steps whether you start from a checkout, from `curl | sh`, or inside the Docker build. The three differ in how `~/.dotfiles` comes to exist.

- From a checkout, `install.sh` makes `~/.dotfiles` a symlink to that checkout, but only when `~/.dotfiles` does not exist yet (a link that points nowhere counts as missing). When `~/.dotfiles` exists, `install.sh` says so and applies that tree, not the checkout it runs from.
- From `curl | sh`, it clones into `~/.dotfiles`.
- In the Docker build, the image first copies `install.sh`, the `djd` wrapper and `mise-config/` to `~/.dotfiles`, and it copies the tree without what `.devcontainer/Dockerfile.dockerignore` excludes (docs, `.github`, the root Markdown files, VCS data and the local and credential files, among others) before its last pass.

```mermaid
flowchart LR
    A[install.sh] --> B[link ~/.dotfiles and ~/.config/mise]
    B --> C[install mise if missing or older<br>release from min_version]
    C --> D{modules given?}
    D -- yes --> E[djd module add]
    D -- no --> F[djd apply]
    E --> F
    F --> H[mise bootstrap]
```

The mise release has one source, the `min_version` line of `mise-config/config.toml`. `install.sh` reads it after it has linked or cloned the checkout. It installs mise when mise is missing or older than `min_version`, and it checks the installed version again afterwards. `MISE_VERSION` overrides the release to install, but `install.sh` refuses a value older than `min_version`. `lint:config` requires that `.mise/config.toml` and every `jdx/mise-action` pin in the workflows name the same release. `install.sh` ends by running the `djd` wrapper, which owns `PATH`, the locale, and `MISE_ENV`, so a curl install and a later `djd apply` run in the same environment. [tech.md](tech.md#bootstrap-phases-and-hooks) lists what `mise bootstrap` does, in order.

## A module is a mise config environment

Each module is a mise config environment, the file `mise-config/config.<module>.toml` ([tech.md](tech.md#modules) lists what each declares). The selection goes to `miserc.local.toml`, which git ignores, in one canonical order, so later modules win key collisions. The only dotfile group is `home`, which holds the pi and omp config as well, so it is always linked; only the `agent` module points the tools at it.

The `server` module owns the sshd hardening. Its `pre-dotfiles` hook fails an apply unless the drop-in `10-djd.conf` is in effect. The check lives in `hooks/sshd-keys-only`, which `djd doctor` runs too. It reads the setting without sudo from the `sshd_config` layout of Ubuntu and falls back to `sudo sshd -T`. After the drop-in changes, `server-pre-dotfiles` (not `sshd-keys-only`) reloads a running sshd once. The check fails with a message when `/etc/ssh/sshd_config.d` does not exist. It also falls back to `sudo sshd -T` when a drop-in contains an `Include` or cannot be read by the user, because the greps cannot see those settings. On 26.04, sshd is socket-activated. `ssh.socket` stays active, and `ssh.service` stays idle until a connection arrives. [SECURITY.md](../SECURITY.md#server-module) lists the rest of the hardening.

`/etc/locale.conf` and the Docker image use `LANG=C.UTF-8`, and the `djd` wrapper sets `LC_ALL=C.UTF-8`, so tool output stays English for agents, ssh logins included. Only the RDP desktop session is Japanese: `~/.xsession` exports `LANG=ja_JP.UTF-8` before it starts XFCE. A selection from your own `MISE_ENV` would replace the module selection, which is why the `djd` wrapper unsets it. [problems.md](problems.md#a-project-that-selects-its-own-mise-environment-hides-the-modules) describes the case of a project that uses mise environments itself.

## The desktop is part of the base

There used to be a `desktop` module and a headless sandbox image next to a desktop image. The two differed in the XFCE and xrdp packages, a few apps, and one dotfile group, so the repository kept two images and two test paths for a small gap. Now the base config holds the desktop, every machine and the one Docker image get it, and a module is a machine role: `agent`, `server`, `full`, `warp` or `secrets`.

GUI packages of `full` carry no `env` gating any more, and its `[tools]` never had one.

## Hooks live in the module that needs them

mise runs the hooks of every selected module in order, base first, so two modules that declare the same hook both run it. [tech.md](tech.md#bootstrap-phases-and-hooks) holds the one table of parts and hooks. This section gives the reasons.

- Base declares `pre-user`. It switches the login shell through sudo, because the plain `chsh` that mise runs asks for a password that cloud users lack.
- Base and `server` each declare `pre-dotfiles`. The base runs `hooks/dotfile-conflicts` for its dotfile group. It moves a real file that a dotfile would replace aside, because symlink entries refuse real files. It is a hook and not part of `djd apply`: mise runs the hooks of a part only when that part runs, so `--dry-run`, `--skip dotfiles`, and a bootstrap that stops earlier leave your files alone. The hooks of all selected modules run in order, base first, so a failing `server` hook still comes after the base hooks have moved files.
- The `server` module declares `post-packages`, which runs `hooks/server-post-packages`: it refuses the apply while sshd is still as it was, and only after its checks pass (also on the `DJD_SKIP_SSH_CHECKS` path, which skips the refusals) does it add the user to the `docker` group. sshd is socket-activated, so the drop-in that the files part writes next turns passwords and root login off from the next connection, whether or not the rest of the apply succeeds. A root apply, a user with no authorized key, or an sshd on another port than the firewall's 22 would be locked out, so those three stop the apply first, in that order. Its `pre-dotfiles` hook runs `hooks/server-pre-dotfiles` after the files part wrote the sshd drop-in, because the drop-in must exist before the check.
- The base declares `final`, which runs `hooks/desktop-final` and then `hooks/sheldon-lock`. `desktop-final` purges the screen lockers, sets the xrdp security values (and drops the generic `vnc-any` and `neutrinordp-any` sessions), adds the `wireshark` and `input` groups, reconfigures `wireshark-common` and loads the AppArmor profile of the Electron apps, after the packages exist. It makes no download. HackGen NF is the `http:hackgen` tool, which mise downloads and checks against a pinned checksum.

## Removal uses mise, and tools track latest

The repository has no migrations framework. Machine tools have no lockfile. Only the dev tools of the repository are locked, in `.mise/mise.lock`.

Removing things uses mise itself: `mode = "absent"` entries, `mise bootstrap --prune-dotfiles`, and `djd module remove`. That command runs `mise bootstrap unapply` for each removed module and then `djd apply`. apt packages stay installed.

Tools track `latest` behind `minimum_release_age = "3d"`, so a release must be three days old before mise installs it. `pi` and `omp` are the exception ([tech.md](tech.md#modules) gives the setting and the reason). The Docker image digest is the reproducible artifact. Bit-for-bit matching of the machines and a runner for imperative steps are open ([ROADMAP.md](../ROADMAP.md)).

## djd forces the C.UTF-8 locale

`home/.local/bin/djd` runs `mise run djd:<cmd>` from `$HOME` with tool auto-install off. The djd tasks are plain bash, and installing tools belongs to `djd apply`. Running from `$HOME` keeps a `.mise/config.toml` in the current directory out of `mise bootstrap`.

`djd module` and `djd secret` declare their arguments as usage specs with `#USAGE`. Mise therefore rejects a bad action or module name before the script runs, and `djd module --help` and `djd secret --help` print the arguments. `djd apply`, `djd update` and `djd status` pass extra flags through to the mise command they run; `djd doctor` ignores them. `mise run lint` validates the specs with `mise-config` as the global config.

## Secrets use the age support of mise

The age support of mise is the one secret feature that fits this repository; [tech.md](tech.md#secret-features-of-mise-that-were-rejected) says why the other three do not.

The flow across two machines:

```mermaid
sequenceDiagram
    participant A as machine A (your fork)
    participant R as GitHub repo
    participant B as machine B
    A->>A: djd secret keygen (~/.config/djd/age.txt, mode 600)
    A->>A: djd secret set NAME (ciphertext into config.secrets.toml)
    A->>R: commit and push config.secrets.toml
    B->>R: djd update
    A-->>B: copy age.txt out of band
    B->>B: djd module add secrets
    B->>B: djd doctor (key present, mode, every value decrypts)
    B->>B: mise activate, mise exec, shims decrypt NAME
```

- `djd secret keygen` creates `~/.config/djd` with mode 700, writes the age identity with mode 600, and refuses to overwrite an existing key.
- `djd secret set NAME` prompts for a value and writes `NAME = { age = "..." }` into `mise-config/config.secrets.toml`. A name that exists is replaced in place. It passes `MISE_EXPERIMENTAL=1`, because mise marks age encryption experimental. Only ciphertext reaches the repository. An empty answer replaces an existing value with an empty one.
- `djd module add secrets` makes the values visible to interactive shells through `mise activate`, to `mise exec` and `mise run`, and to every tool that starts through a mise shim. A program that a shimmed tool starts inherits them. `sh -c`, `bash -lc`, and `zsh -lc` do not see them, so `curl -H "...$TOKEN"` from `zsh -lc` sends an empty secret.
- The key at `~/.config/djd/age.txt` is the only identity that decrypts. `djd secret set` encrypts to that key alone, so an SSH key is never a recipient.

Files such as SSH keys and `rclone.conf` stay out of the repository. You have three options. Put a secret from the file in the secrets module, copy the file by hand, or store the file with `fnox set --file`. For the last option, declare the file with `mode = "fnox"` in a local config.

## Shells share one .profile, and caches keep them fast

`~/.profile` is the file that every login shell and every interactive shell reaches. It stays POSIX and starts no program. `sh -c` and a non-login `bash -c` do not read it. [tech.md](tech.md#shell-startup-files) lists which file each shell reads.

mise shims are on `PATH` from `.profile` and from `ENV PATH` in the images. Non-interactive agent shells such as `sh -c`, `bash -lc`, and `docker exec` therefore find every managed tool without `mise activate`. A shim costs about 50 ms per call, against 3 ms for the real binary. Interactive shells skip the shim, because `mise activate` puts the real tool directories first. Both numbers were measured once, in October 2026, on an arm64 Mac running OrbStack, and cannot be reproduced from this repository. The images also set `LANG=C.UTF-8`, because `docker run` and `docker exec` read no `~/.profile`. Without it, `tree` prints a Japanese file name as octal escapes in a plain `docker run` of the image.

The rc files cache the init script of each tool in `$XDG_CACHE_HOME/{zsh,bash}/init/` and write it atomically. `djd apply` clears the cache after bootstrap. Without the cache, an interactive zsh takes 1.39 s to start. With the cache, it takes 75 ms. Both numbers are hyperfine means of `zsh -i -c exit` in the image, measured once in October 2026 on an arm64 Mac running OrbStack.

One init stays uncached. `mise activate` embeds the current `PATH` in its output, so a cached copy would reset `PATH` for later shells.

The zsh plugins are named in `home/.config/sheldon/plugins.toml` and managed by sheldon, a mise tool. A default branch would put whatever it holds that day into shells that may see secrets, so every plugin is pinned to a commit with `rev`; [maintenance.md](maintenance.md#update-a-pinned-zsh-plugin) says how to update one. `hooks/sheldon-lock` runs `sheldon lock` after the tools, because sheldon has to be installed first, and the Dockerfile runs it after its dotfiles pass. Sheldon checks out submodules at the commit that a plugin pins, so zsh-abbr brings zsh-job-queue with it and needs no entry of its own; mise's `[bootstrap.repos]` clones no submodules, which is why the plugins moved. `.zshrc` runs `sheldon source` through the init cache, before `compinit`, and every plugin but zsh-defer itself and zsh-completions (an `fpath` entry) loads through zsh-defer. A first shell before the first apply has no sheldon, and a shell with a missing or stale lock does not call it (it would clone at every start); both load no plugin and print nothing. Plugin drift shows in `djd doctor`. The median of ten interactive starts with the old plugin set was 102.5 ms, measured once in November 2026 in the sandbox container with a method that differs from the hyperfine runs above; the new set has not been measured.

[SECURITY.md](../SECURITY.md#local-overrides) lists the machine-local overrides.

This repository defines an alias in exactly two places, and two plugins add one each: enhancd replaces `cd`, which is what it is installed for, and fast-syntax-highlighting adds `fsh-alias` for its theme command. A `[shell_alias]` entry of `config.toml` replaces a command: `mv`, `cp`, `rm`, `mkdir`, `ls`, `cat`, `rg`, `ping` and `tree`. `[shell_alias]` works in bash, zsh, and fish, and `mise activate` sets the entries in each interactive shell, so no `command -v` guard is needed. A zsh-abbr abbreviation in `home/.config/zsh-abbr/user-abbreviations` is a shortcut that expands as you type, so the command line shows what runs: `l`, `ll`, `la`, `lt`, `lh`, `ggg`, `web`, `cx`, `cv` and `cb`. Abbreviations exist in zsh only. The old functions are gone: `ping` and `tree` became aliases, which cannot default the host to 1.1.1.1 and cannot skip the color when the output is a pipe, and `sec` became the script `home/.local/bin/sec`. A side effect is that bash now has `rm -i`, `cp -i` and `mv -i` too, which only zsh had before.

## Files follow XDG where the tool allows

`.profile` exports the four XDG variables with the defaults of the specification. The shell files keep history in `$XDG_STATE_HOME`, completion dumps and init scripts in `$XDG_CACHE_HOME`, and configuration in `$XDG_CONFIG_HOME`. Four files stay directly in `~`, because their programs read only that path: `.profile`, `.bash_profile`, `.bashrc`, and `.zshenv`. `.zshenv` then moves zsh to `ZDOTDIR`. The X session reads `~/.xsession`, which x11-common hard-codes.

The repository assumes the default locations. The dotfile deployment, the age key, and the git include path name `~/.config` directly. The `PATH` of the Dockerfile and of `hooks/sheldon-lock`, the gh credential helper in the git config, and the `Exec` lines that the `postinstall` scripts of zed, zen, Obsidian, Vicinae and Ferdium write name `~/.local/share/mise/shims` directly, and the AppArmor profile `djd-electron` names the binaries under `~/.local/share/mise/installs`. The data that stays under `~/.local/share` whatever `XDG_DATA_HOME` says is the Fixed data row of [directory.md](directory.md#xdg-locations). Setting other XDG directories changes what shells and tools resolve themselves, and it would break those fixed paths.

Some programs still write into `~` or into their config directory, and the repository accepts that. Two reasons decide. A variable that `.profile` exports reaches login shells and not `docker exec`, so a tool would keep its state in two places. Some tools have no setting at all. npm and bun are the exception, because mise shims apply the `[env]` table of the `agent` module to every shell type, so those two follow XDG everywhere. gpg is not a mise tool, so it stays. [directory.md](directory.md#xdg-locations) lists what lands where.

## The desktop apps each carry a trust anchor

The desktop requires four apps. A failed install fails `mise bootstrap`, and `tests/desktop-apps.sh` checks each app in the image and in the VM test. The image test also starts Brave and Zen headless and opens a window for ghostty and Zed inside the RDP session. Wireshark, Obsidian, Vicinae, Ferdium and fusuma install as well. A failed install of any of them fails the apply too, so each comes from the Ubuntu archive, from Brave's repository, or from a release that mise verifies in the way the table says, and `tests/desktop-apps.sh` checks it ([test map](testing.md#test-map)). No app installs through `curl | sh`.

| App | Source | What proves the download |
| --- | --- | --- |
| ghostty | `apt:ghostty`, Ubuntu universe | The signed Ubuntu archive. |
| brave | `apt:brave-browser` from Brave's apt repository | The three signing-key fingerprints in `[bootstrap.apt.sources.brave-browser]`. mise keeps only those keys, and a changed key fails the apply. They match brave.com/signing-keys. |
| zed | mise `github:` tool | The asset digest, always, and the GitHub artifact attestation when the release has one. mise does not require one, so a release uploaded with a stolen maintainer token, which carries none, passes like Zen. |
| zen | mise `github:` tool | The asset digest that GitHub reports. Upstream publishes no signature and no attestation, so this shows that the download matches the release listing, not who built it. |
| obsidian, vicinae, ferdium | mise `github:` tools, pinned to an exact version | The asset digest that GitHub reports, fetched when the file is installed. The three upstreams publish no attestation. Since 0.0.19 the config holds no checksum for them, so a file re-uploaded under the pinned version, with a stolen maintainer token say, passes, as it does for Zen; before, the SHA-256 written in the repo failed it. The exact version and the three-day age rule still hold. (`mise lock` records the same digest, taken from mise's own version service, but the global config has no lockfile, so nothing is held between installs.) The backend does accept a `checksum` line per platform, which would restore the repo-held guarantee, at the price of writing the two digests at every bump. |
| hackgen | `http:` tool, pinned to a version | The SHA-256 in the repo. Its release carries no digest on GitHub, so nothing else could check it. |

Brave's repository has no `resolute` suite, so the source sets `suites = "stable"`. Both `github:` tools track `latest` under the 3-day `minimum_release_age`, so mise skips the newest Zen release for three days. mise has no registry entry for either app, and a templated `asset_pattern` made `mise lock` record the aarch64 asset for linux-x64, so each tool names its asset per platform. Zed and Zen ship no menu entry that survives an upgrade. Each `postinstall` writes one with `Exec` on the mise shim and regenerates it on every install.

HackGen NF has no Ubuntu package and no GitHub asset digest, so it is the `http:hackgen` tool with a pinned version and SHA-256, and a wrong checksum fails the install with the expected and the actual value. Its `postinstall` resets `PATH`, because mise puts the tool's own bin directories ahead of it while a `postinstall` runs ([SECURITY.md](../SECURITY.md#the-desktop)), and copies the fonts out of the install directory, because the next upgrade deletes the versioned directory ([tech.md](tech.md#files-that-modules-manage) has the details).

## The RDP service is TLS only and keeps the other xrdp defaults

The image and every machine set `security_layer=tls` and `AllowRootLogin=false`, and `djd doctor` and the image test check both. The values are the hardening that this repository chose. The rest of the xrdp defaults stay as the package ships them, except that the hook drops the generic proxy sessions `vnc-any` and `neutrinordp-any`, which let the login screen name any host and port; the sessions of this repository are `Xorg` and `Xvnc`. Some of the remaining defaults are weak. [problems.md](problems.md#rdp-security-and-known-limits) lists the probe results and the open limits, and [SECURITY.md](../SECURITY.md#known-limits-of-the-rdp-service) summarizes them.

Two facts explain the settings, and the probe results are in [problems.md](problems.md#rdp-security-and-known-limits). `security_layer=hybrid` is not a valid value in this xrdp, so a typo or an upgrade to it silently re-enables the legacy RDP layer. And this xrdp has no NLA at all, so the choice is TLS or negotiate, not TLS or NLA.

## Docker images are one Dockerfile in two passes

`.devcontainer/Dockerfile` builds the image from `ubuntu:26.04`. The modules go in as `DJD_MODULES`: `agent` for the published image, and `agent full` for the `full-weekly.yaml` smoke build. The Dockerfile runs `install.sh` as `dayjobdoor` (the renamed `ubuntu` user) in two passes, and the first pass is two `RUN`s.

| `RUN` of `install.sh` | Sees | `DJD_BOOTSTRAP_FLAGS` | Token | Why |
| --- | --- | --- | --- | --- |
| First, pass one | `install.sh`, the `djd` wrapper, `mise-config/` | `--skip tools,dotfiles` | none | The maintainer scripts of apt packages, and the `apt-get purge` of the desktop final hook, run in the environment of the mise process, so they must not see the token. |
| Second, pass one | the same files | `--only tools` | BuildKit secret `github_token`, as `MISE_GITHUB_TOKEN` | Only tools reach GitHub. |
| Last, pass two, after `COPY . ~/.dotfiles` | the tree without what `Dockerfile.dockerignore` excludes | `--only dotfiles` | none | An edit to dotfiles or tests then reuses the slow layers from the build cache. |

The first `COPY` brings the `djd` wrapper along, because `install.sh` ends by running it.

The layers were measured with `docker history` in November 2026 (arm64): 2.7 GB for the packages and 3.4 GB for the tools. The tools layer was 4.7 GB until `~/.cache/mise/downloads-cas`, the archives that mise keeps beside every unpacked tool, stopped going into it, which took the image from 7.66 GB to 6.39 GB (first the `RUN` deleted the directory, now `~/.cache/mise` is a BuildKit cache mount). The apt archives are a cache mount too, so a rebuild of the two slow layers downloads nothing again, and the image stayed the same (1008 packages, 37 tools, 6.39 GB, before `git-lfs` made it 38 tools):

| Step of a rebuild | Cold cache | Warm cache |
| --- | --- | --- |
| apt download | 104 to 270 s (it depends on the network) | 12 s |
| tools step | 60 to 83 s | 30 to 48 s |

Setting dpkg's `force-unsafe-io` for the apt layer (the layer is committed only when the `RUN` ends, so durability is no concern) was measured on both CI runners, four uncached builds of each variant, and made no difference: 129 and 127 s without it and 127 and 132 s with it on arm64, 138 and 126 s against 130 and 133 s on amd64. A cache mount survives only on a builder that keeps it, so a CI runner starts empty, and `docker build --no-cache` does not use it either. The mounts and the layers of every build stay in the builder's cache (63 GB after about a dozen builds in one afternoon, which filled a disk); `docker builder prune` clears it. On a machine the same store grows by 1.2 GB, so `config.toml` sets `cache_prune_age = "1d"` and `djd apply` runs `mise cache prune`. [tech.md](tech.md#apt-recommends-stay-on) says why the Recommends of the apt packages stay on.

The image environment is `DEBIAN_FRONTEND=noninteractive`, `DJD_NO_MUX=1`, and `LANG=C.UTF-8`, then `PATH` with the mise shims, and `DJD_REVISION` last, so a new commit never invalidates the cached layers. `DJD_NO_MUX` stops `.zprofile` from starting herdr in every `docker run -it` shell. `LANG` is set because `docker run` and `docker exec` read no `~/.profile`. The desktop session sets `ja_JP.UTF-8` itself, in `~/.xsession`, and the image test asserts it ([testing.md](testing.md#the-desktop-in-the-image-on-amd64-and-arm64) describes it). [tech.md](tech.md#docker-images) lists the images.

## A container and a VM differ in three things only

The image and a VM install the same base, with the same user (`dayjobdoor`), the same locales and the same dotfiles. Three differences remain, and each has one cause. (The hostname is `vm` from `cloud-init/vm.yaml` and `container` from `compose.yaml`; a plain `docker run` uses the container ID.)

| | Container (the Docker image) | VM (multipass or incus) | Cause |
| --- | --- | --- | --- |
| Init | none: `djd-desktop-entrypoint` starts xrdp, `~/.xsession` starts PipeWire under its own supervisor, and nothing restarts a service | systemd units for all of that | no systemd in the container |
| Sandboxes | the Dockerfile adds `--no-sandbox` to the menu entries of Brave, Obsidian and Ferdium | Brave and the Electron apps keep their sandboxes; on a kernel with AppArmor, `/etc/apparmor.d/djd-electron` lets the two Electron apps use them | Docker's seccomp policy blocks namespace creation |
| `server` module | not selected: docker publishes RDP on `127.0.0.1` and nothing else is open | selected: sshd, the firewall rules, docker and avahi | those need systemd and a real network |

The published image also boots in a microsandbox microVM (msb 0.8.1 on an arm64 Mac, November 2026) and behaves like the container: PID 1 is `init.krun`, so there is no systemd and the entrypoint starts xrdp, and the guest has no AppArmor. The defaults of that VM (a 3.9 GB root disk and 480 MB of memory) are too small for the image, which needed `--root-disk 20G -m 4G`; with them, `djd doctor`, `tests/desktop-apps.sh` and an RDP login from the host passed.

Two smaller consequences follow from how the image is built. xrdp's TLS key is generated again at every container start (`desktop-entrypoint.sh`), so that no two containers share the key of the image, while a VM keeps one. And the image has no `.git`, so `djd update` skips the pull there.

## CI mirrors local tasks, and releases are safe to repeat

Every CI job runs the mise task that you run locally, so a green CI run and a green local `mise run` of the same task mean the same thing. Each task declares the tools it needs, so a job installs only those. [testing.md](testing.md#jobs-in-ciyaml) lists the jobs.

Four decisions shape the workflows.

- A docs-only change skips `ci.yaml`, so it never releases, and `docs.yaml` runs the link and secret checks on it instead. [maintenance.md](maintenance.md#workflows) has the path filter and its exceptions.
- Releases only move forward and never repeat. `tag.yaml` tags a commit only when it contains the newest `X.Y.Z` tag, and only the newest release moves the floating tags, so a re-run of an older CI run cannot move `latest` backward. A re-run for a commit that already has a release publishes nothing, so a fixed tag is not rebuilt with today's `latest` tools. [maintenance.md](maintenance.md#release-chain) lists the rules.
- `tag.yaml` waits for the `push.yaml` run it dispatched and fails with it. A tag push by the `GITHUB_TOKEN` starts no workflow, and `push.yaml` runs as the bot, so nobody would be notified of a failed publish. The `tag.yaml` run belongs to the person whose push produced the release.
- Release builds use no build cache, so a published image cannot reuse a cache entry that another workflow wrote. `push.yaml` then smoke-tests each pushed image by digest with `djd doctor`, because the published bytes are rebuilt and can differ from the image that CI tested. A red smoke test stops the merge job, so no floating tag moves.

GitHub documents private as the default visibility of a new GHCR package. The first release of this repository came out public, and an anonymous `docker manifest inspect` resolved every tag. After the first release of a fork, check the visibility. [How to publish the first release](maintenance.md#publish-the-first-release) shows how.
