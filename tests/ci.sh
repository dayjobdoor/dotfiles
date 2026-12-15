#!/usr/bin/env bash
# The real local-act task with an act stub: no workflow step, Docker container, network or token is used. Run this
# through test:offline, which streams the tree into a disposable container without its .git directory.
#
# Contract
#   - GITHUB_TOKEN= is passed as the explicit empty assignment to the dry-run call of each workflow and to a normal job call;
#     a bare `-s GITHUB_TOKEN` is rejected by the stub just as act rejects it for an empty environment value.
#   - A set GITHUB_TOKEN goes to act by name only (`-s GITHUB_TOKEN`), so its value never appears in act's arguments.
#   - Every scratch repository handed to act has main as its current branch, even under a host Git config that signs
#     commits with a failing program.
set -euo pipefail

cd "$(dirname "$0")/.."
fail() {
    echo "ci: $1" >&2
    exit 1
}
[ ! -e .git ] || fail "run through test:offline, not in a real checkout"

git init -q -b main
git add -A
git -c user.name=test -c user.email=test@localhost commit -qm fixture

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/bin"
cat >"$work/bin/act" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
git branch --show-current >>"$ACT_BRANCHES"
printf '%s\n' "$*" >>"$ACT_ARGV"
while [ "$#" -gt 0 ]; do
    if [ "$1" = -s ]; then
        shift
        [ "$#" -gt 0 ] || exit 2
        printf '%s\n' "$1" >>"$ACT_LOG"
        if [ "$1" = GITHUB_TOKEN ] && [ -z "${GITHUB_TOKEN:-}" ]; then
            echo "Provide value for 'GITHUB_TOKEN':" >&2
            echo "failed to read input: operation not supported by device" >&2
            exit 1
        fi
    fi
    shift
done
EOF
chmod +x "$work/bin/act"
# a host config that would break the scratch commit if it leaked through
printf '[commit]\n\tgpgsign = true\n[gpg]\n\tprogram = false\n[init]\n\tdefaultBranch = trunk\n' >"$work/hostile.gitconfig"

# run_ci <dry-run|normal> <act calls> <token> <the only -s argument expected>
run_ci() {
    local mode=$1 calls=$2 token=$3 secret=$4
    : >"$work/act.log"
    : >"$work/branches"
    : >"$work/argv"
    rc=0
    env PATH="$work/bin:$PATH" ACT_LOG="$work/act.log" ACT_BRANCHES="$work/branches" ACT_ARGV="$work/argv" \
        GIT_CONFIG_GLOBAL="$work/hostile.gitconfig" GITHUB_TOKEN="$token" \
        usage_dry_run="$([ "$mode" = dry-run ] && echo true || echo false)" \
        usage_job="$([ "$mode" = dry-run ] || echo lint)" \
        bash .mise/tasks/ci >"$work/out" 2>"$work/err" || rc=$?
    [ "$rc" = 0 ] || fail "$mode exited $rc: $(cat "$work/err")"
    [ "$(wc -l <"$work/act.log")" = "$calls" ] || fail "$mode did not make $calls act calls"
    bad=$(grep -v -Fx "$secret" "$work/act.log" || true)
    [ -z "$bad" ] || fail "$mode passed a secret other than $secret: $bad"
    if [ -n "$token" ] && grep -qF -- "$token" "$work/argv"; then
        fail "$mode put the token value in act's arguments"
    fi
    bad=$(grep -v -Fx main "$work/branches" || true)
    [ -z "$bad" ] || fail "$mode ran act on a non-main scratch branch: $bad"
}

workflows=(.github/workflows/*.yaml)
run_ci dry-run "${#workflows[@]}" "" GITHUB_TOKEN=
run_ci normal 1 "" GITHUB_TOKEN=
run_ci normal 1 dummy-token-value GITHUB_TOKEN

echo "ci: ok"
