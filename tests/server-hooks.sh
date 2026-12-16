#!/usr/bin/env bash
# The server module's post-packages hook, which refuses an apply that would lock the user out of ssh, and the
# sshd-keys-only check that server-pre-dotfiles and djd doctor run. Run it inside the image; it needs sudo (the
# image's dayjobdoor user has it without a password) and bash.
# usage: mise run test:offline server-hooks
#
# Contract
#   - No valid key in ~/.ssh/authorized_keys (missing file, empty file, only comments, malformed or truncated) exits 1.
#   - A Port other than 22 in the effective sshd configuration, including an unreadable drop-in, exits 1. An sshd -T
#     failure, or an sshd -T output with no port line, also exits 1 instead of being taken as port 22.
#   - Running as root exits 1: the module turns root login off.
#   - None of those refusals adds the user to the docker group (the hook grants it only after its checks).
#   - A valid key in authorized_keys or authorized_keys2, Port 22, and DJD_SKIP_SSH_CHECKS=1 without a key all exit 0,
#     and each leaves the user in the docker group, also a user already in a group whose name only starts with
#     docker (docker-users).
#   - The caller's DJD_SKIP_SSH_CHECKS is dropped from every run but the one that sets it: left in, it would make
#     every "must refuse" case pass without the checks running.
#   - The shared keys-only check accepts the three managed drop-in directives without running sshd, but rejects a
#     corrupted drop-in when sshd -T reports that passwords are enabled.
#
# The hook is run for real, so it refuses a real checkout (run it through test:offline). It changes the container:
# the docker and docker-users groups (created if missing) and the sshd_config.d directory stay; the docker and
# docker-users memberships, the test drop-in and the sshd stub are removed, and sshd_config and the managed drop-in
# are restored or removed. The sshd stub reads Port from the drop-ins itself, so the hook must run it with sudo to
# see an unreadable one.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
hook=$here/../mise-config/hooks/server-post-packages
keys_only=$here/../mise-config/hooks/sshd-keys-only
dropin=/etc/ssh/sshd_config.d/99-djd-test.conf
managed_dropin=/etc/ssh/sshd_config.d/10-djd.conf
sshd_config=/etc/ssh/sshd_config
sshd_stub=/usr/local/sbin/sshd
config_saved=
config_written=
managed_dropin_saved=
stub_created=
me=$(id -un)
cleanup() {
    sudo rm -f "$dropin" "$managed_dropin"
    if [ -n "$managed_dropin_saved" ]; then sudo cp "$work/managed_dropin.orig" "$managed_dropin"; fi
    if [ -n "$config_saved" ]; then
        sudo cp "$work/sshd_config.orig" "$sshd_config"
    elif [ -n "$config_written" ]; then
        sudo rm -f "$sshd_config"
    fi
    if [ -n "$stub_created" ]; then sudo rm -f "$sshd_stub"; fi
    sudo gpasswd -d "$me" docker >/dev/null 2>&1 || true
    sudo gpasswd -d "$me" docker-users >/dev/null 2>&1 || true
    rm -rf "$work"
}

fail() {
    echo "server-hooks: $1" >&2
    exit 1
}
[ ! -e "$here/../.git" ] || fail "run through test:offline, not in a real checkout"

in_docker_group() { [[ " $(id -nG "${1:-$me}") " == *" docker "* ]]; }
want_docker_group() { in_docker_group || fail "$1: the hook succeeded but $me is not in the docker group"; }
want_no_docker_group() {
    if in_docker_group; then fail "$1: the hook refused but $me is in the docker group"; fi
}

# the hook adds the user to docker, which a machine with the server module has (docker.io creates the group)
if ! getent group docker >/dev/null; then sudo groupadd docker; fi
sudo install -d /etc/ssh/sshd_config.d
# the membership checks below mean nothing for a user who is in the group already (the image has none)
if in_docker_group; then fail "$me is already in the docker group; run this in the image (mise run test:offline)"; fi
work=$(mktemp -d)
trap cleanup EXIT
if sudo test -f "$managed_dropin"; then
    sudo cp "$managed_dropin" "$work/managed_dropin.orig"
    managed_dropin_saved=1
fi

# run [VAR=value...]: sets rc and $work/err; $HOME is $work/home. -u: see the contract.
rc=0
run() {
    rc=0
    env -u DJD_SKIP_SSH_CHECKS HOME="$work/home" "$@" bash "$hook" >"$work/out" 2>"$work/err" || rc=$?
}
want_rc() { [ "$rc" = "$2" ] || fail "$1: exit $rc, want $2: $(cat "$work/err")"; }
want_err() { grep -q -- "$2" "$work/err" || fail "$1: stderr lacks '$2': $(cat "$work/err")"; }
# refused "label" "message": exit 1, the message, and no docker group
refused() {
    want_rc "$1" 1
    want_err "$1" "$2"
    want_no_docker_group "$1"
}
# accepted "label": exit 0 and the docker group, which is then taken away again for the next case
accepted() {
    want_rc "$1" 0
    want_docker_group "$1"
    sudo gpasswd -d "$me" docker >/dev/null
}

mkdir -p "$work/home/.ssh"
run
refused "no authorized_keys" "authorized_keys holds no key"
: >"$work/home/.ssh/authorized_keys"
run
refused "empty authorized_keys" "authorized_keys holds no key"
printf '# a comment\n\n' >"$work/home/.ssh/authorized_keys"
run
refused "only comments" "authorized_keys holds no key"
run DJD_SKIP_SSH_CHECKS=0
refused "DJD_SKIP_SSH_CHECKS=0" "authorized_keys holds no key"
run DJD_SKIP_SSH_CHECKS=1
accepted "check skipped"

printf 'not a public key\n' >"$work/home/.ssh/authorized_keys"
run
refused "malformed authorized_keys" "authorized_keys holds no key"
printf 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIK test@example\n' >"$work/home/.ssh/authorized_keys"
run
refused "truncated authorized_keys" "authorized_keys holds no key"

key='ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAII3MCP/ibmJg9+H5UXDmNo7tNylEqMB91lcKfpoqXEO9 test@example'
printf '%s\n' "$key" >"$work/home/.ssh/authorized_keys"
sudo tee "$sshd_stub" >/dev/null <<EOF
#!/bin/sh
[ ! -e "$work/sshd-fail" ] || exit 1
[ ! -e "$work/sshd-noport" ] || exit 0
port=\$(cat /etc/ssh/sshd_config.d/*.conf 2>/dev/null | awk 'tolower(\$1) == "port" { print \$2; exit }')
echo "port \${port:-22}"
EOF
sudo chmod +x "$sshd_stub"
stub_created=1
printf 'Port 2222\n' | sudo tee "$dropin" >/dev/null
run
refused "Port 2222" "other than 22"
sudo chmod 0600 "$dropin"
run
refused "unreadable Port 2222" "other than 22"
sudo rm -f "$dropin"
: >"$work/sshd-fail"
run
refused "sshd -T failure" "sshd -T failed"
rm "$work/sshd-fail"
: >"$work/sshd-noport"
run
refused "no port in sshd -T" "no listening port"
rm "$work/sshd-noport"

# as root, with a key: the root-login rule alone refuses it
rc=0
# shellcheck disable=SC2024 # sudo runs the hook only; the redirects are meant to write as this user
sudo env -u DJD_SKIP_SSH_CHECKS HOME="$work/home" bash "$hook" >"$work/out" 2>"$work/err" || rc=$?
want_rc root 1
want_err root "normal user"
if in_docker_group root; then fail "root: the hook refused but root is in the docker group"; fi

# a group whose name only starts with docker is not the docker group
sudo groupadd -f docker-users
sudo usermod -aG docker-users "$me"
run
accepted "a key in authorized_keys, the user in docker-users"
sudo gpasswd -d "$me" docker-users >/dev/null
run
accepted "a key in authorized_keys"
rm "$work/home/.ssh/authorized_keys"
printf '%s\n' "$key" >"$work/home/.ssh/authorized_keys2"
run
accepted "a key in authorized_keys2"
mv "$work/home/.ssh/authorized_keys2" "$work/home/.ssh/authorized_keys"

printf 'Port 22\n' | sudo tee "$dropin" >/dev/null
run
accepted "Port 22"

sudo rm -f "$dropin"
if sudo test -f "$sshd_config"; then
    sudo cp "$sshd_config" "$work/sshd_config.orig"
    config_saved=1
fi
config_written=1
printf 'Include /etc/ssh/sshd_config.d/*.conf\n' | sudo tee "$sshd_config" >/dev/null
printf 'PasswordAuthentication no\nKbdInteractiveAuthentication no\nPermitRootLogin no\n' | sudo tee "$managed_dropin" >/dev/null
sudo tee "$sshd_stub" >/dev/null <<'EOF'
#!/bin/sh
echo passwordauthentication yes
echo kbdinteractiveauthentication no
echo permitrootlogin no
EOF
sudo chmod +x "$sshd_stub"
run_keys_only() {
    rc=0
    bash "$keys_only" >"$work/out" 2>"$work/err" || rc=$?
}
run_keys_only
want_rc "managed sshd drop-in" 0
printf 'PasswordAuthentication yes\nKbdInteractiveAuthentication no\nPermitRootLogin no\n' | sudo tee "$managed_dropin" >/dev/null
run_keys_only
want_rc "corrupted sshd drop-in" 1
want_err "corrupted sshd drop-in" "not keys-only"

echo "server-hooks: ok"
