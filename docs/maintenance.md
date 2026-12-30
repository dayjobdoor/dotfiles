# Maintenance reference

Facts and procedures for the person who maintains the repository: the GitHub Actions workflows, the release chain, the timeouts, the repo tasks, and the steps to bump pins, publish and harden the repository. [testing.md](testing.md) holds what the tests prove and how to run them, and [architecture.md](architecture.md#ci-mirrors-local-tasks-and-releases-are-safe-to-repeat) explains the decisions behind the workflows.

## Workflows

| File | Runs on | Permissions | Does |
| --- | --- | --- | --- |
| `ci.yaml` | Pushes to `main`, pull requests, a weekly schedule, and `workflow_dispatch` | `contents: read` | Runs the jobs that [testing.md](testing.md#jobs-in-ciyaml) describes. |
| `docs.yaml` | Pushes to `main` and pull requests that touch `docs/**`, `**/*.md`, or `llms.txt`, except `home/.config/pi/**` and `home/.config/omp/**` | `contents: read` | Runs two jobs. `lint-docs` runs `mise run lint:docs`, and `secrets` runs `mise run lint:secrets` (gitleaks over the whole history). Both check out with `fetch-depth: 0`, and `mise-action` installs only mise (`install: false`). `secrets` sets `MISE_LOCKED` and passes no token to its `run` step. It never releases. |
| `tag.yaml` | A completed `ci.yaml` run on `main` | none at the top. The job has `contents: write`, `actions: write`, and `checks: read`. | Tags and releases a commit that passed, dispatches `push.yaml`, and waits for it. |
| `push.yaml` | A semver tag push, or a dispatch on a tag (by `tag.yaml`, or by hand to retry a publish) | none at the top. `build-images` has `contents: read` and `packages: write`, and `merge` has `packages: write`. | Publishes the image to GHCR. |
| `full-weekly.yaml` | A weekly schedule and `workflow_dispatch` | `contents: read` | Builds the `full` image (the base with the desktop, plus `agent` and `full`; it ran out of runner disk once, so the first step prints `df -h /`), runs `djd doctor` in it, starts `hurl` (compiled in the install, against Ubuntu's libxml2), then runs `djd update` and `djd doctor` in it. It sits outside the release chain, so a red run never blocks a release. |

`ci.yaml` skips a push or pull request that touches only `docs/**`, Markdown files, or `llms.txt`, except `DESIGN.md`, `home/.config/pi/**` and `home/.config/omp/**`. The instructions in those two trees (`AGENTS.md` and `RULES.md`) ship in the image and the image test checks them, so a change there runs CI, tags, and releases. `lint` checks `DESIGN.md`, so a change to it runs both `ci.yaml` and `docs.yaml`. `docs.yaml` takes the other side of the filter for everything else, so a docs-only change still gets `lint:docs`, which checks links, anchors, repo paths, commands, `DJD_` variables, and the test list, and a gitleaks scan, because a Markdown file can hold a key as well as any other.

The `image` job of `ci.yaml` and the build of `full-weekly.yaml` first switch the runner's docker to its classic image store (`overlay2`; the step is skipped under act, which has no systemd). `docker build` loads its result into that docker, and with the runner's default image store, containerd's, the load gzips all 6.4 GB of layers and unpacks them again. A probe on both runners in November 2026 timed uncached builds of the same Dockerfile, the two stores alternating, two builds each (seconds):

| Step | amd64, containerd | amd64, `overlay2` | arm64, containerd | arm64, `overlay2` |
| --- | --- | --- | --- | --- |
| Export into docker | 112, 119 | 25, 21 | 111, 118 | 18, 23 |
| apt layer | 122, 118 | 122, 131 | 105, 109 | 121, 108 |
| Whole build | 289, 290 | 198, 204 | 258, 267 | 179, 174 |

`overlay2` gains about 87 s per build, not the whole export, because the apt layer was about 7 s slower under it; part of that is a slower download, and four builds cannot separate it from the runners' own variation. The release build in `push.yaml` does not load an image, it pushes, so it is not affected.

The weekly schedule catches upstream breakage, because tools track `latest`. Scheduled runs never release, because `tag.yaml` accepts push runs only. Each event has its own concurrency group, so a scheduled run never cancels the push run that a release waits for.

GitHub disables scheduled workflows in a public repository after 60 days without repository activity. That stops the weekly `ci.yaml` run and `full-weekly.yaml` without a message. Enable them again in the Actions tab.

## CI and release chain

```mermaid
flowchart LR
    push[push to main] --> ci
    pr[pull request] --> ci
    cron[weekly schedule] --> ci
    ci["ci.yaml<br>lint, image, vm"] -->|push run passed| tag["tag.yaml<br>X.Y.Z tag and release"]
    tag -->|dispatch, then wait| pub["push.yaml<br>build, smoke test, merge tags"]
    manual[manual X.Y.0 tag] --> pub
    pub --> ghcr[(GHCR image)]
    docsonly[docs-only push or pull request] --> docs["docs.yaml<br>lint:docs, lint:secrets"]
    cron2[weekly schedule] --> full["full-weekly.yaml<br>outside the release chain"]
```

## Timeouts

| Job | Timeout | Measured |
| --- | --- | --- |
| `ci.yaml` `lint` | 15 min | 24 s |
| `ci.yaml` `image` | 30 min | 657 s on amd64 and 514 s on arm64, of which `test:desktop` took 115 s and 111 s |
| `ci.yaml` `vm` | 25 min | 212 s on amd64 and 204 s on arm64; `test:vm` itself waits up to 900 s for cloud-init and prints why it failed, so the job limit has to stay above that |
| `docs.yaml` `lint-docs` and `secrets` | 10 min each | 15 s and 8 s |
| `push.yaml` `build-images` | 30 min | 449 s on amd64 and 514 s on arm64 |
| `push.yaml` `merge` | 10 min | 14 s |
| `tag.yaml` release job | 60 min | 574 s for the run that published release 0.0.9, which waits for `push.yaml` |
| `full-weekly.yaml` | 60 min | 820 s on 7 December and 526 s on 8 December, with the desktop in the base (1277 s on 8 November, before it moved) |

The measured values are single runs from 9 November 2026 (the CI run of commit 8e257db and the release that followed it), except the `full-weekly.yaml` row. For a job with two architectures the chart shows the slower one. A timeout covers the slowest expected case with room, and it also limits how long a hung job holds its token.

```mermaid
xychart-beta
    title "Timeout (bars) and measured run (line), seconds"
    x-axis ["lint", "image", "vm", "lint-docs", "build-images", "merge", "tag", "full-weekly"]
    y-axis "seconds" 0 --> 3600
    bar [900, 1800, 1500, 600, 1800, 600, 3600, 3600]
    line [24, 657, 212, 15, 514, 14, 574, 820]
```

## Release chain

`tag.yaml` runs after a CI run from a push to the `main` branch of this repository passes.

```mermaid
sequenceDiagram
    participant CI as ci.yaml (push run on main)
    participant T as tag.yaml
    participant P as push.yaml
    participant R as GHCR
    CI->>T: workflow_run, completed with success
    T->>T: commit holds the newest X.Y.Z tag? (else ::warning::, green)
    T->>T: push the next patch tag, create the release
    T->>P: workflow_dispatch on the tag
    T->>T: find the run (gh run list, 12 polls 5 s apart)
    P->>P: compare API: is the commit on main?
    P->>R: build each platform without cache, push by digest
    P->>R: smoke test: djd doctor in image@digest
    P->>R: merge: X.Y.Z, and latest and X.Y when newest
    P-->>T: result of gh run watch --exit-status
    Note over T: a failed publish turns tag.yaml red
```

- It reuses a tag that already points at the commit. Otherwise it releases a commit only when the commit contains the newest `X.Y.Z` tag. For any other commit it prints a `::warning::` and ends green, so a release that was held back shows in the run summary.
- It bumps the patch number only. A minor or major bump is a manually pushed `X.Y.0` tag, and `push.yaml` builds images for it. If that tag already points at the commit that CI on `main` just finished, `tag.yaml` reuses it. It creates the release if none exists, and it dispatches `push.yaml` again. The dispatch is in the concurrency group of `push.yaml`. If the run that the tag push started is still going, the dispatch cancels it. If that run has finished, the dispatch rebuilds the images and overwrites them.
- It stops with an error that says to run it again when the patch tag it computed appears on the remote between its fetch and its check. A minor or major tag pushed in that window is not detected. It never cancels a release that is running. The concurrency group sits on the release job, so only runs that pass the job's `if` (a green push run of this repository) queue. One run waits per group, and a newer waiting run replaces an older one. The commits of the replaced run are inside the tag of the newer run.
- Tags are strict SemVer without leading zeros (`1.2.08` is not a release tag), because a leading zero breaks the patch arithmetic.
- It marks a GitHub release `latest` only when its tag is the newest.
- It writes the release notes itself. They list the commits since the previous `X.Y.Z` tag and the `docker pull` command for the image, because `--generate-notes` lists only pull requests and the pushes to `main` have none.
- It creates the release first. Only a new release goes on to publish. A re-run of CI for a commit that already has a release finds it, prints the retry command, and dispatches nothing.
- It dispatches `push.yaml`, because tags that `GITHUB_TOKEN` pushes start no workflow, and records a UTC timestamp first (30 s in the past, to absorb the clock difference between the runner and GitHub).
- It finds the dispatched run by polling `gh run list` up to 12 times, 5 s apart, for a `workflow_dispatch` run of this tag that is not older than that timestamp. It takes the newest. When none appears within a minute, the step fails.
- It then runs `gh run watch --exit-status --compact --interval 30` on that run, so a failed publish fails `tag.yaml`. The person whose push produced the release gets the notification, because `push.yaml` itself runs as the bot. The job needs `checks: read` for this, because `gh run watch` reads check-run annotations and `GITHUB_TOKEN` lacks that once any permission is set. A newer `gh` may skip a failed annotation fetch, which was not confirmed.
- It holds its concurrency group while it waits. The wait step took 567 s of the 574 s job for release 0.0.9 (see Timeouts). A later release queues behind it, and GitHub keeps only the newest pending run.
- A failed publish leaves the `tag.yaml` run red. Re-running it does not retry the publish, because the release exists. [Retry a failed publish](#retry-a-failed-publish) has the steps.

The wait and the smoke test have run on GitHub: releases 0.0.6 (5 November 2026) and 0.0.7 (6 November 2026) passed the `tag.yaml` step "Trigger GHCR build and wait for it" and the smoke step of every build leg. No failed publish has turned the job red yet.

`push.yaml` builds the image for each platform with no build cache and pushes by digest. Its preflight requires the scope-less `DJD_GITHUB_TOKEN` repository secret for public release downloads; the privileged job token stays with GHCR login. A smoke step then pulls the pushed image by digest and runs `docker run --rm "$REGISTRY_IMAGE@$DIGEST" sh -c "$SMOKE"`. `SMOKE` is `djd doctor`, so each architecture runs it on its own runner. The merge job creates the multi-arch tags only when every leg passed, so a red smoke test moves no tag. The base includes the desktop, so `djd doctor` also checks the `security_layer=tls` value in the `[Globals]` section of `xrdp.ini` and `AllowRootLogin=false` in the `[Security]` section of `sesman.ini`.

| Image | Tags that move with the newest release | Fixed tag |
| --- | --- | --- |
| the image | `latest` and `X.Y` | `X.Y.Z` |

A tag push publishes only a commit that is on `main`: the first job of `push.yaml` asks the GitHub compare API and fails for any other commit, because anyone who can push a tag would otherwise publish an unreviewed commit with a `packages: write` token. A floating tag moves only when the release is the newest `X.Y.Z` tag. A fixed tag is written once per release, because a re-run of CI does not dispatch `push.yaml`. A retry rebuilds and overwrites it on purpose.

- The merge job writes `description`, `source`, `licenses`, and `version` as index annotations, because GHCR reads the description of a multi-arch package from the index. `docker buildx imagetools create` writes no index annotations unless you pass `--annotation`. A test against a local registry with a docker-container builder confirmed both facts, and the first release confirmed them on GHCR for the two images published then.
- The images that `push.yaml` builds carry the commit in `DJD_REVISION`, because `.git` is not copied into them.
- GitHub documents private as the default visibility of a new package. The first release of this repository published it as public.

## Workflow audit

jactionlint audits the workflows, and lint runs it.

- Checkouts drop the token with `persist-credentials: false`, except in `tag.yaml`, which pushes the tag.
- Every `uses:` is pinned to a commit.
- `push.yaml` and `tag.yaml` set `permissions: {}` at the top, and every job sets its own. Values such as `matrix.platform` and the build digest reach scripts through `env:`, not through `${{ }}` in the script.
- Both `setup-buildx` steps in `push.yaml` set `cache-binary: false`. The input has no effect while no buildx version is pinned; it keeps a pinned binary out of the Actions cache if one is added. The release builds use no layer cache because they set no `cache-from` or `cache-to`. The Dockerfile's cache mounts (apt archives, `~/.cache/mise`) start empty on those ephemeral runners, so they only speed up local rebuilds.
- Four findings are ignored inline, each with its reason beside it. One is the guarded `workflow_run` trigger in `tag.yaml`. The other three are the locally built image that three steps of `full-weekly.yaml` run.

[SECURITY.md](../SECURITY.md#github-tokens) lists the token permissions of each workflow.

The repository settings that the YAML cannot hold are a checklist in [Harden the repository settings](#harden-the-repository-settings), with the reasons in [SECURITY.md](../SECURITY.md#workflows-and-releases).

## Repo tasks and the lock

Repo tasks are mise file tasks in `.mise/tasks/`, plus a few in `.mise/config.toml`. Each task declares its description, its arguments with `#USAGE` and `choices`, its dependencies, and the tools it needs with `tools` or a `#MISE tools=` header. `test` depends on `build`, so `mise run test` builds what it tests. `mise tasks validate` checks the definitions, and the file tasks are plain bash that lint checks like every other script.

`.mise/mise.lock` pins tool versions with checksums for the platforms in `lockfile_platforms` in `.mise/config.toml`: `linux-x64`, `linux-arm64`, and `macos-arm64`. `mise lock --bump` moves the pins without installing anything. The npm graph that sits beside the lock is in `.mise/locks/`. `npm.package_manager = "aube"` in `.mise/config.toml` selects it, because the bun of the agent module cannot install a locked aube graph.

The `lint` job of `ci.yaml` and the `secrets` job of `docs.yaml` set `MISE_LOCKED=true`. Their installs use only the URLs and checksums in `.mise/mise.lock`, so they call no GitHub API and need no token, and they fail when the lock lacks a tool. [SECURITY.md](../SECURITY.md#github-tokens) says which token each workflow step receives. `min_version` in `.mise/config.toml` and in `mise-config/config.toml` makes an older mise stop with an error.

## Procedures

Each procedure runs on a machine where you trust the checkout.

| Procedure | When | What changes |
| --- | --- | --- |
| [Update a pinned desktop app](#update-a-pinned-desktop-app) | Obsidian, Vicinae, Ferdium or HackGen has a newer release | `mise-config/config.toml` |
| [Update a pinned zsh plugin](#update-a-pinned-zsh-plugin) | a plugin should move to a newer commit | `home/.config/sheldon/plugins.toml` |
| [Update the pinned agent extensions](#update-the-pinned-agent-extensions) | a pi extension or omp plugin has a newer release | `home/.config/pi/agent/settings.json`, `home/.config/omp/profiles/god/plugins/package.json` |
| [Update the omp skills](#update-the-omp-skills) | a skill changed in budybye/dotfiles | `home/.config/omp/profiles/god/agent/skills/` |
| [Update the pinned tools](#update-the-pinned-tools) | the repo's own tools should move | `.mise/mise.lock`, `.mise/locks/` |
| [Raise the mise release](#raise-the-mise-release) | a newer mise is needed | every `min_version` and `jdx/mise-action` pin |
| [Publish the first release](#publish-the-first-release) | a fork or a new copy | GitHub settings, GHCR |
| [Retry a failed publish](#retry-a-failed-publish) | `tag.yaml` is red after its publish step | GHCR |
| [Harden the repository settings](#harden-the-repository-settings) | not applied yet | GitHub settings |

### Update a pinned desktop app

Obsidian, Vicinae and Ferdium are `github:` tools in `mise-config/config.toml`, pinned to an exact version, with the asset named per platform (`linux-x64` and `linux-arm64`). mise checks the digest that GitHub reports for each file, and the artifact attestation where there is one, so the config holds no checksum.

1. Run `mise run bump:apps`. It asks GitHub for the newest release of each (`mise outdated --bump`, which installs nothing and so also runs on a Mac) under the three-day `minimum_release_age`, and rewrites the `version` line of each tool that has one. Obsidian's newest release can be mobile-only (v1.13.8 is an .apk and nothing else): the install then fails with `No matching asset found`, so check the release page when `bump:apps` proposes a version, and edit the line by hand for an older release if need be.
2. Run `mise run test:desktop` or `mise run test:vm`. They install the new files, and a digest that does not match fails the install; `tests/desktop-apps.sh` also checks that the AppArmor profiles of Obsidian and Ferdium still attach to the installed binaries.
3. Commit the change in `mise-config/config.toml`.

A plain `mise up` leaves an exact pin where it is, and `mise up --bump` followed by a tool name does move it, but it rewrites the whole table of the tool in its own formatting (`strip_components` becomes a string, the platform tables become one inline table), so the diff is noise and `lint:config` may object. `bump:apps` changes the version line and nothing else, and stops without a change when mise prints something it does not expect.

HackGen is the one `http:` tool: its release carries no digest for mise to check, so its `version` and its single `checksum` (`shasum -a 256` of the zip) are changed together by hand.

`mise up` and `djd update` print `Error getting latest version for http:hackgen: no latest version found`. It is not a failure: an `http:` tool has a URL and no release feed, so mise cannot ask it for a newer version. The other warning that `mise up` prints, `newer <tool> release ... ignored by minimum_release_age (3d)`, is the three-day rule at work; the release becomes eligible at the time the message gives.

### Update a pinned zsh plugin

Each plugin in `home/.config/sheldon/plugins.toml` is pinned to a full commit with `rev`, and `lint:config` fails on a plugin without one. Set the newer commit in `rev`, run `mise run test` (the image build runs `sheldon lock`, which fetches the commit, and the test loads the plugins), then commit. On a machine, `djd apply` runs `hooks/sheldon-lock`, which rewrites the lock that `djd doctor` checks.

### Update the pinned agent extensions

The pi extensions are pinned in `home/.config/pi/agent/settings.json` (`npm:<name>@<version>` and `git:<host>/<repo>@<commit>`), and the omp plugins in `home/.config/omp/profiles/god/plugins/package.json` (an exact version, and `#<commit>` on the git URL). Nothing locks them, so a bump is a manual edit. Keep both agents on the same version of an extension that they share (`context-mode`, `ponytail`).

1. For an npm package, run `npm view <name> version time --json` and pick the newest version that is at least three days old, the same age rule as for the mise tools.
2. For a git package, run `git ls-remote <url> HEAD` and take that commit, unless it is younger than three days; then take the newest commit that is not (`git log --before='3 days ago' -1`).
   Use the same package source in both agents: an npm version in pi and a git commit in omp would drift apart.
3. Change the pin in both files, then start pi once with `PI_CODING_AGENT_DIR` set to an empty temporary directory (`pi -p hello`). It prints `installed <name>@<version>` for each package, and an unknown pin form stops it there.

### Update the omp skills

The skills in `home/.config/omp/profiles/god/agent/skills/` are copies. The source is the [skills directory of budybye/dotfiles](https://github.com/budybye/dotfiles/tree/main/home/dot_agents/skills), so change a skill there first: this copy overwrites an edit made here. Run it in this checkout, read the diff, and name the source commit that it prints in the commit message. A new skill needs an empty directory here first. It needs `rsync`, which only `full` installs on Ubuntu. It stops with an error at a skill that the source no longer has: delete or rename the directory here, then run it again.

```sh
(
    set -e
    src=$(mktemp -d)
    git clone -q --depth 1 https://github.com/budybye/dotfiles "$src"
    git -C "$src" log -1 --format=%h
    for s in home/.config/omp/profiles/god/agent/skills/*/; do
        rsync -a --delete "$src/home/dot_agents/skills/$(basename "$s")/" "$s"
    done
)
```

### Update the pinned tools

1. Run `mise lock --bump` with an empty config directory:

   ```sh
   MISE_CONFIG_DIR=$(mktemp -d) MISE_MINIMUM_RELEASE_AGE=3d mise lock --bump
   ```

   The empty directory keeps the tools of your own global config out of the npm graph in `.mise/locks/`, and with it the three-day `minimum_release_age` of `mise-config/config.toml`, so the variable puts it back.

2. Commit `.mise/mise.lock` and the changes under `.mise/locks/`.

Dependabot covers the pinned actions. It does not cover mise tools.

### Raise the mise release

The mise release is pinned in several files, and no bot bumps them.

1. List the pins:

   ```sh
   grep -nE '^min_version|^ +version: [0-9]' .mise/config.toml mise-config/config.toml .github/workflows/*.yaml
   ```

2. Change every pin to the new release. None has a `v` prefix. `install.sh` has no pin of its own: it reads `min_version` ([how](architecture.md#one-install-path-covers-three-situations)).
3. Run `mise run lint:config`. It fails while two pins differ, and while a file has fewer pins than it should.

### Publish the first release

Create `DJD_GITHUB_TOKEN` under Settings → Secrets and variables → Actions before the first push. Use a classic token with no scopes or a fine-grained token with no permissions, as [GitHub tokens](../SECURITY.md#github-tokens) explains. The release stops before its image build when the secret is absent; it never substitutes the job token that can publish packages.

This repository has released since 0.0.1; the steps below are for a fork or a new copy, whose release chain has not run against GHCR yet, so watch its first run.

1. Run `git init` unless the folder is already a repository, then `git add -A`.
2. Run `git status` and `git ls-files`. Check that neither lists `.devcontainer/.env`, `age.txt`, or `miserc.local.toml`. All three are gitignored.
3. Run `mise trust` in the checkout, then `git config core.hooksPath .githooks`, so that gitleaks runs on each commit, and make the first commit. The hook needs mise and the trust: without them every commit fails.
4. Create the repository on GitHub, add it as `origin`, and enable private vulnerability reporting in its settings. In a fork, also change `REGISTRY_IMAGE` in `.github/workflows/push.yaml`, which is hard-coded to `ghcr.io/dayjobdoor/dotfiles`. [SECURITY.md](../SECURITY.md#reporting-a-vulnerability) points reporters to it.
5. Push to `main`. CI runs. When it passes, `tag.yaml` creates the tag `0.0.1` and a GitHub release, and `push.yaml` publishes the GHCR image.
6. Read the logs of the jobs that run only on GitHub: the amd64 run of `image`, the incus path of the `vm` job on both architectures, and the merge job of `push.yaml`. A local act run on an arm64 Mac covers only the arm64 run of `image`.
7. From a machine that is not logged in to GHCR, run `docker manifest inspect ghcr.io/<owner>/dotfiles:latest`, where `<owner>` is the lower-case name of your GitHub user or organization. If it fails with `unauthorized`, set the visibility of the `dotfiles` package to public in its GHCR settings.
8. Inspect the image:

   ```sh
   docker buildx imagetools inspect ghcr.io/<owner>/dotfiles:latest
   ```

   The index must list `linux/amd64` and `linux/arm64`, and two attestation entries that show as `unknown/unknown`. Then print the index annotations. The classic `docker manifest inspect` hides them:

   ```sh
   docker buildx imagetools inspect --raw ghcr.io/<owner>/dotfiles:latest | jq .annotations
   ```

   The output must hold the description, the MIT license, the source, and the version.
9. Open the package page. It must link to this repository.

### Retry a failed publish

When the publish fails, the release exists, no floating tag moved if the smoke test was the cause, and the `tag.yaml` run is red. Re-running `tag.yaml` does not retry the publish ([Release chain](#release-chain) has the rules). Use the release tag in place of `X.Y.Z`:

1. Run `gh workflow run push.yaml --ref X.Y.Z`. The dispatch cancels a tag-push run that is still going.
2. Find the run with `gh run list --workflow push.yaml --limit 1`, then follow it with `gh run watch <id> --exit-status`.

### Harden the repository settings

These settings are not files, so nothing in the repository enforces them, and they are not applied. [SECURITY.md](../SECURITY.md#workflows-and-releases) says why they matter. The steps below were not tested, and GitHub may name the pages differently. The state was read on 2026-11-10 with `gh api repos/dayjobdoor/dotfiles/rulesets` (it returned `[]`) and `gh api repos/dayjobdoor/dotfiles/branches/main` (`"protected": false`). In a fork, use your own owner and name.

- [ ] Add a tag ruleset for the pattern `refs/tags/[0-9]*` that restricts updates and deletions. Do not restrict creations, because `tag.yaml` pushes the tag; `push.yaml` itself refuses a tagged commit that is not on `main`.
- [ ] Block force pushes and deletions on `main`, with a ruleset or a branch protection rule.
- [ ] In the Actions settings, require actions to be pinned to a full-length commit SHA. Every `uses:` in the workflows is pinned that way, so none should be refused (inference, not tested).
- [ ] Turn on immutable releases. Not tested against the release flow of `tag.yaml`.
- [ ] In the Actions settings, set the default workflow token to read-only. The endpoint for this setting answered 403 to the investigation token, so the current value is unknown.
