#!/usr/bin/env bash
# Real lint tasks against stubbed external linters. Run through test:offline: the streamed tree is disposable and has
# no .git, and no linter, network, Docker daemon or repository history is needed.
#
# Contract
#   - lint:secrets uses Git mode whenever .git exists, a worktree's .git file included, so a Git error cannot
#     silently reduce the scan to files; a history-free copy still uses directory mode.
#   - lint:config reads mise pins from action steps, whether `uses:` follows the dash or the step's name and whether
#     the action is quoted, not a dash-less `uses:` printed by a run block, and refuses an action pin that differs from min_version. It accepts an omp plugin
#     that pi does not load, and refuses an omp plugin whose version differs from pi's, also when pi's entry has
#     another form than name@version (no version, or the object form), accepts an object-form entry with the same
#     version, and refuses a pi settings.json with no npm: package. It refuses a sheldon plugin, the first or the
#     last, without a full 40-character commit rev, a mise-action pin in another form (quoted), which would drop
#     out of the comparison, and a file in .mise/tasks/lint/ that [tasks.lint] does not list.
#   - lint:workflows rejects a privileged release-installer token, also on a second release step, and a push.yaml
#     with no installer token, reads runner labels only from runner settings (a matrix `- runs-on:` included) and
#     not from a comment after one, rejects a workflow named *.yml, and rejects a missing credential ignore pattern
#     or a later negation that re-includes a secret, also one indented with blanks or a form feed.
#   - lint:shell propagates a file-enumeration error instead of checking a partial list and succeeding.
#   - lint:docs handles duplicate heading anchors, does not treat every http-prefixed path as a URL, checks
#     path-like spans whose first directory is not in the checkout, and refuses a DJD_ variable that only the docs
#     name, one that only the code names, a `mise run` or `djd` command that does not exist, and a test script
#     that no doc names, no task runs and the default list of test:offline misses, each reported on its own.
set -euo pipefail

cd "$(dirname "$0")/.."
fail() {
    echo "lint: $1" >&2
    exit 1
}
[ ! -e .git ] || fail "run through test:offline, not in a real checkout"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

mkdir "$work/secrets-bin"
cat >"$work/secrets-bin/gitleaks" <<'EOF'
#!/bin/sh
[ "$1" = "$GITLEAKS_ALLOW" ]
EOF
chmod +x "$work/secrets-bin"/*
run_secrets() {
    rc=0
    env PATH="$work/secrets-bin:/usr/bin:/bin" GITLEAKS_ALLOW="$1" \
        bash .mise/tasks/lint/secrets >"$work/out" 2>"$work/err" || rc=$?
}
touch .git
run_secrets git
[ "$rc" = 0 ] || fail "a worktree's .git file did not select the history scan: $(cat "$work/err")"
rm .git
run_secrets dir
[ "$rc" = 0 ] || fail "a history-free copy did not use directory mode: $(cat "$work/err")"

mkdir "$work/config-bin"
cat >"$work/config-bin/mise" <<'EOF'
#!/bin/sh
if [ "$1" = fmt ]; then cat; fi
exit 0
EOF
chmod +x "$work/config-bin/mise"
run_config() {
    rc=0
    env PATH="$work/config-bin:/usr/bin:/bin" bash .mise/tasks/lint/config >"$work/out" 2>"$work/err" || rc=$?
}
run_config
[ "$rc" = 0 ] || fail "the intact config lint failed: $(cat "$work/err")"
ci=.github/workflows/ci.yaml
cp "$ci" "$work/ci.yaml"
cat >>"$ci" <<'EOF'
      - name: Print action YAML without configuring an action
        run: |
          cat <<'TEXT'
          uses: jdx/mise-action@not-a-pin
          version: 2000.1.1
          TEXT
EOF
run_config
[ "$rc" = 0 ] || fail "a run block was parsed as a mise action version"
cp "$work/ci.yaml" "$ci"
docs_wf=.github/workflows/docs.yaml
cp "$docs_wf" "$work/docs.yaml"
sed -i '0,/^\( *\)version: [0-9].*/s//\1version: 2000.1.1/' "$docs_wf"
run_config
[ "$rc" -ne 0 ] || fail "a mise-action pin that differs from min_version was accepted"
cp "$work/docs.yaml" "$docs_wf"
sed -i '0,/^\( *\)version: \([0-9].*\)/s//\1version: "\2"/' "$docs_wf"
run_config
[ "$rc" -ne 0 ] || fail "a quoted mise-action pin dropped out of the comparison"
cp "$work/docs.yaml" "$docs_wf"
cat >>"$ci" <<'EOF'
      - name: Set up mise with the name first
        uses: jdx/mise-action@0000000000000000000000000000000000000000
        with:
          version: 2000.1.1
EOF
run_config
[ "$rc" -ne 0 ] || fail "a mise-action step that names itself first dropped out of the comparison"
cp "$work/ci.yaml" "$ci"
sed -i '0,/^\( *\)- uses: jdx\/mise-action@\([^ ]*\)/s//\1- uses: "jdx\/mise-action@\2"/' "$docs_wf"
sed -i '0,/^\( *\)version: [0-9].*/s//\1version: 2000.1.1/' "$docs_wf"
run_config
[ "$rc" -ne 0 ] || fail "a quoted mise-action step dropped out of the comparison"
cp "$work/docs.yaml" "$docs_wf"
omp=home/.config/omp/profiles/god/plugins/package.json
cp "$omp" "$work/package.json"
sed -i 's/"dependencies": {/"dependencies": {\n    "omp-only-plugin": "1.0.0",/' "$omp"
run_config
[ "$rc" = 0 ] || fail "an omp plugin that pi does not load was refused: $(cat "$work/err")"
cp "$work/package.json" "$omp"
sed -i 's/"context-mode": "[^"]*"/"context-mode": "0.0.1"/' "$omp"
run_config
[ "$rc" -ne 0 ] || fail "an omp plugin pinned to another version than pi's was accepted"
cp "$work/package.json" "$omp"
settings=home/.config/pi/agent/settings.json
cp "$settings" "$work/settings.json"
sed -i 's/"npm:context-mode@[^"]*"/"npm:context-mode"/' "$settings"
run_config
[ "$rc" -ne 0 ] || fail "a pi package that the pin parser skips was left out of the comparison"
cp "$work/settings.json" "$settings"
sed -i 's/"npm:context-mode@[^"]*"/{ "source": "npm:context-mode@0.0.1", "skills": [] }/' "$settings"
run_config
[ "$rc" -ne 0 ] || fail "a pi package in the object form was left out of the comparison"
cp "$work/settings.json" "$settings"
sed -i 's/"npm:context-mode@\([^"]*\)"/{ "source": "npm:context-mode@\1", "skills": [] }/' "$settings"
run_config
[ "$rc" = 0 ] || fail "an object-form pi package with the same version was refused: $(cat "$work/err")"
cp "$work/settings.json" "$settings"
sed -i 's/^\( *\)"npm:/\1"git:/' "$settings"
run_config
[ "$rc" -ne 0 ] || fail "a pi settings.json without npm: packages was accepted"
grep -q 'no npm: packages' "$work/err" || fail "a pi settings.json without npm: packages failed for another reason: $(cat "$work/err")"
cp "$work/settings.json" "$settings"
plugins=home/.config/sheldon/plugins.toml
cp "$plugins" "$work/plugins.toml"
sed -i '0,/^rev = /{/^rev = /d}' "$plugins"
run_config
[ "$rc" -ne 0 ] || fail "a zsh plugin without a rev was accepted"
cp "$work/plugins.toml" "$plugins"
sed -i '0,/^rev = "\([0-9a-f]\{12\}\)[0-9a-f]*"/s//rev = "\1"/' "$plugins"
run_config
[ "$rc" -ne 0 ] || fail "a zsh plugin pinned to a short commit was accepted"
cp "$work/plugins.toml" "$plugins"
sed -i "$(grep -n '^rev = ' "$plugins" | tail -n1 | cut -d: -f1)d" "$plugins"
run_config
[ "$rc" -ne 0 ] || fail "the last zsh plugin without a rev was accepted"
cp "$work/plugins.toml" "$plugins"
touch .mise/tasks/lint/extra
run_config
[ "$rc" -ne 0 ] || fail "a lint task that [tasks.lint] does not list was accepted"
rm .mise/tasks/lint/extra

mkdir "$work/workflow-bin"
for tool in jactionlint hadolint shellcheck; do
    printf '#!/bin/sh\nexit 0\n' >"$work/workflow-bin/$tool"
done
printf '#!/bin/sh\nexit 1\n' >"$work/workflow-bin/docker"
chmod +x "$work/workflow-bin"/*
ignore=.devcontainer/Dockerfile.dockerignore
cp "$ignore" "$work/dockerignore"
run_workflows() {
    rc=0
    env PATH="$work/workflow-bin:/usr/bin:/bin" bash .mise/tasks/lint/workflows >"$work/out" 2>"$work/err" || rc=$?
}
run_workflows
[ "$rc" = 0 ] || fail "the intact workflow lint failed: $(cat "$work/err")"
cat >>"$ci" <<'EOF'
      - name: Print a runner label without selecting a runner
        run: echo ubuntu-24.04
EOF
run_workflows
[ "$rc" = 0 ] || fail "a run command was parsed as a runner label"
cp "$work/ci.yaml" "$ci"
sed -i 's/runs-on: ubuntu-26\.04/runs-on: ubuntu-24.04/' "$ci"
run_workflows
[ "$rc" -ne 0 ] || fail "an unmapped runs-on label was accepted"
cp "$work/ci.yaml" "$ci"
sed -i '0,/runs-on: ubuntu-26\.04$/s//runs-on: ubuntu-26.04 # not ubuntu-24.04/' "$ci"
run_workflows
[ "$rc" = 0 ] || fail "a label in a comment after runs-on was read as a runner: $(cat "$work/err")"
cp "$work/ci.yaml" "$ci"
sed -i 's/runner: \[ubuntu-26\.04,/runner: [ubuntu-24.04,/' "$ci"
run_workflows
[ "$rc" -ne 0 ] || fail "an unmapped matrix runner label was accepted"
cp "$work/ci.yaml" "$ci"
sed -i '0,/runner: \[ubuntu-26\.04, ubuntu-26\.04-arm\]/s//&\n        include:\n          - runs-on: ubuntu-24.04/' "$ci"
run_workflows
[ "$rc" -ne 0 ] || fail "an unmapped matrix include runs-on label was accepted"
cp "$work/ci.yaml" "$ci"
push=.github/workflows/push.yaml
cp "$push" "$work/push.yaml"
sed -i 's/secrets\.DJD_GITHUB_TOKEN/secrets.GITHUB_TOKEN/g' "$push"
run_workflows
[ "$rc" -ne 0 ] || fail "the release installer accepted the job's packages:write token"
cp "$work/push.yaml" "$push"
sed -i '/github_token=.*secrets\.DJD_GITHUB_TOKEN/{p;s/DJD_GITHUB_TOKEN/GITHUB_TOKEN/}' "$push"
run_workflows
[ "$rc" -ne 0 ] || fail "a second release step with the job's packages:write token was accepted"
cp "$work/push.yaml" "$push"
sed -i '/github_token=/d' "$push"
run_workflows
[ "$rc" -ne 0 ] || fail "a push.yaml without an installer token was accepted"
cp "$work/push.yaml" "$push"
touch .github/workflows/stray.yml
run_workflows
[ "$rc" -ne 0 ] || fail "a workflow named *.yml was accepted"
rm .github/workflows/stray.yml
grep -vxF '**/auth.json' "$work/dockerignore" >"$ignore"
run_workflows
[ "$rc" -ne 0 ] || fail "removing the auth.json ignore pattern was accepted"
cp "$work/dockerignore" "$ignore"
printf '!**/age.txt\n' >>"$ignore"
run_workflows
[ "$rc" -ne 0 ] || fail "a later negation re-included age.txt without failing"
cp "$work/dockerignore" "$ignore"
for indent in '  ' '\f'; do
    printf '%b!**/age.txt\n' "$indent" >>"$ignore"
    run_workflows
    [ "$rc" -ne 0 ] || fail "an indented negation ($indent) re-included age.txt without failing"
    cp "$work/dockerignore" "$ignore"
done

mkdir "$work/shell-bin"
for tool in shellcheck shfmt; do
    printf '#!/bin/sh\nexit 0\n' >"$work/shell-bin/$tool"
done
printf '#!/bin/sh\nprintf "home/.profile\\0"\necho "find: unreadable directory" >&2\nexit 1\n' >"$work/shell-bin/find"
chmod +x "$work/shell-bin"/*
rc=0
env PATH="$work/shell-bin:/usr/bin:/bin" bash .mise/tasks/lint/shell >"$work/out" 2>"$work/err" || rc=$?
[ "$rc" -ne 0 ] || fail "shell lint ignored a find failure and checked a partial tree"
[ "$(cat "$work/err")" = "find: unreadable directory" ] || fail "shell lint failed for another reason than find: $(cat "$work/err")"

run_docs() {
    rc=0
    bash .mise/tasks/lint/docs >"$work/out" 2>"$work/err" || rc=$?
}
run_docs
[ "$rc" = 0 ] || fail "the intact docs lint failed: $(cat "$work/err")"
testing=docs/testing.md
cp "$testing" "$work/testing.md"
cat >>"$testing" <<'EOF'

## Test map

[The duplicate heading](testing.md#test-map-1) is a valid GitHub anchor.
EOF
run_docs
[ "$rc" = 0 ] || fail "a duplicate heading's GitHub anchor was rejected: $(cat "$work/err")"
printf '[A third heading does not exist](#test-map-2).\n' >>"$testing"
run_docs
[ "$rc" -ne 0 ] || fail "an anchor beyond the duplicate headings was accepted"
cp "$work/testing.md" "$testing"
printf '[A local path is not a URL](http-file).\n' >>"$testing"
run_docs
[ "$rc" -ne 0 ] || fail "a missing local path beginning with http was ignored"
cp "$work/testing.md" "$testing"
# shellcheck disable=SC2016 # backticks in this fixture are Markdown, not command substitution
printf 'A missing repository path: `definitely-missing/file`.\n' >>"$testing"
run_docs
[ "$rc" -ne 0 ] || fail "a path with an unknown top-level directory was ignored"
cp "$work/testing.md" "$testing"
# the variable names are assembled at run time, so this file does not name them in code
printf 'DJD_%s\n' NOT_IN_CODE >>"$testing"
run_docs
[ "$rc" -ne 0 ] || fail "a DJD_ variable that only the docs name was accepted"
cp "$work/testing.md" "$testing"
# shellcheck disable=SC2016 # backticks in this fixture are Markdown, not command substitution
printf 'Run `mise run no-such-task`.\n' >>"$testing"
run_docs
[ "$rc" -ne 0 ] || fail "a mise run command that names no task was accepted"
grep -qF 'unknown command' "$work/err" || fail "an unknown command failed for another reason: $(cat "$work/err")"
cp "$work/testing.md" "$testing"
# shellcheck disable=SC2016 # backticks in this fixture are Markdown, not command substitution
printf 'Run `djd no-such-cmd`.\n' >>"$testing"
run_docs
[ "$rc" -ne 0 ] || fail "a djd command that does not exist was accepted"
grep -qF 'unknown command' "$work/err" || fail "an unknown djd command failed for another reason: $(cat "$work/err")"
cp "$work/testing.md" "$testing"
# shellcheck disable=SC2016 # a literal shell line for the fixture file
printf ': "${DJD_%s:-}"\n' UNDOCUMENTED >mise-config/hooks/lint-fixture
run_docs
[ "$rc" -ne 0 ] || fail "a DJD_ variable that no doc names was accepted"
rm mise-config/hooks/lint-fixture
touch tests/lint-fixture.sh
run_docs
[ "$rc" -ne 0 ] || fail "a test script that no doc names and no task runs was accepted"
# the fixture trips all three checks at once, so each must say so on its own
for msg in 'docs/directory.md does not name tests/lint-fixture.sh' 'no task in .mise/tasks/ runs tests/lint-fixture.sh' 'the default list of .mise/tasks/test/offline misses tests/lint-fixture.sh'; do
    grep -qF -- "$msg" "$work/err" || fail "lint:docs did not say: $msg"
done
# named in the layout and a choice of test:offline, but left out of its default list: only that check may fire
cp docs/directory.md .mise/tasks/test/offline "$work/"
echo 'tests/lint-fixture.sh' >>docs/directory.md
sed -i 's/{ choices "/{ choices "lint-fixture" "/' .mise/tasks/test/offline
run_docs
[ "$rc" -ne 0 ] || fail "a test left out of the default list of test:offline was accepted"
grep -qF 'the default list of .mise/tasks/test/offline misses tests/lint-fixture.sh' "$work/err" ||
    fail "lint:docs did not name the missing default: $(cat "$work/err")"
if grep -qE 'does not name tests/lint-fixture.sh|no task in .mise/tasks/ runs tests/lint-fixture.sh' "$work/err"; then
    fail "lint:docs blamed a check that holds: $(cat "$work/err")"
fi
cp "$work/directory.md" docs/directory.md
cp "$work/offline" .mise/tasks/test/offline
rm tests/lint-fixture.sh

echo "lint: ok"
