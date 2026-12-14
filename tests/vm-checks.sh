#!/usr/bin/env bash
# Runs inside the VM after the README's `curl | sh -s -- server` install plus the warp module (see .mise/tasks/test/vm).
set -euo pipefail
# ufw rules, an sshd drop-in and module removals: a developer's own machine must never run this
if [ "${DJD_TEST_VM:-}" != 1 ]; then
    echo "vm-checks: changes the machine it runs on; run it through 'mise run test:vm', which sets DJD_TEST_VM=1 inside a VM" >&2
    exit 2
fi
# set -e alone fails silently; name the check that stopped the run. GitHub lists ::error:: lines as annotations,
# which `gh run view` shows without the log.
on_err() {
    echo "FAIL line $1: $2" >&2
    [ -z "${GITHUB_ACTIONS:-}" ] || printf '::error::vm-checks line %s: %.300s\n' "$1" "${2//$'\n'/ }"
}
trap 'on_err "$LINENO" "$BASH_COMMAND"' ERR
export PATH="$HOME/.local/bin:$PATH"
# mise parses English ufw output (see home/.local/bin/djd)
export LC_ALL=C.UTF-8

ok() { echo "ok $*"; }
ini_value() {
    awk -v section="[$2]" -v key="$3" '
        $0 == section { inside = 1; next }
        /^\[/ { inside = 0 }
        inside && index($0, key "=") == 1 { print substr($0, length(key) + 2); exit }
    ' "$1"
}

for f in ~/.dotfiles/cloud-init/*.yaml; do
    sudo cloud-init schema -c "$f" >/dev/null
done
ok cloud-init schema

# install.sh cloned the repo (the curl | sh path) instead of linking a checkout
test ! -L ~/.dotfiles
git -C ~/.dotfiles rev-parse --verify -q HEAD >/dev/null
ok install.sh cloned the repo

# the Japanese locale is what ssh forwards to such a machine; the djd router has to undo it. Control: under
# this locale ufw does not speak English (mise matches "Status: active"), or the doctor run below would pass even
# without the router. env, because sudo may drop LC_ALL.
ja=$(sudo env LC_ALL=ja_JP.UTF-8 ufw status)
if grep -q '^Status: active' <<<"$ja"; then
    echo "ufw still prints English under ja_JP.UTF-8: the locale check proves nothing" >&2
    exit 1
fi
# doctor prints its FAIL lines on stdout, so they are shown here: set -e would stop at the assignment and drop them
doctor=$(LC_ALL=ja_JP.UTF-8 djd doctor) || {
    echo "djd doctor failed under ja_JP.UTF-8: $doctor" >&2
    exit 1
}
# server is selected, and the desktop is in the base: doctor checks what the hooks enforce (the sheldon lock is the
# final hook's work), and a missing line would mean it skipped them
for check in ubuntu plugins sshd xrdp-tls xrdp-root-login; do
    grep -qx "ok $check" <<<"$doctor" || {
        echo "doctor has no 'ok $check' line: $doctor" >&2
        exit 1
    }
done
ufw=$(sudo ufw status)
grep -qE '^22/tcp +LIMIT +Anywhere' <<<"$ufw"
for net in 10.0.0.0/8 172.16.0.0/12 192.168.0.0/16 fc00::/7 fe80::/10; do
    grep -qE "^3389/tcp +ALLOW +${net//./\\.}( |$)" <<<"$ufw" || {
        echo "firewall: no RDP rule for $net" >&2
        exit 1
    }
done
# RDP only from private networks, and no unicast mDNS rule (ufw's before.rules handles multicast)
if grep -qE '^3389/tcp( \(v6\))? +ALLOW +Anywhere|^5353' <<<"$ufw"; then
    echo "firewall: RDP or mDNS open to everyone" >&2
    exit 1
fi
# `verbose` prints the default policy but also rewrites the rule lines, so it is a separate call
grep -q '^Default: deny (incoming)' <<<"$(sudo ufw status verbose)"
ok firewall
# A login attempt starts the socket-activated sshd, and the denial lists the methods it offers
denied=$(ssh -o BatchMode=yes -o PubkeyAuthentication=no -o StrictHostKeyChecking=no \
    -o UserKnownHostsFile=/dev/null localhost true 2>&1 || true)
grep -q 'Permission denied (publickey)\.' <<<"$denied" || {
    echo "sshd offers more than public keys: $denied" >&2
    exit 1
}
# sshd -T needs /run/sshd, which the started ssh.service now provides. Cloud images already turn passwords
# off and Ubuntu's sshd_config already sets keyboard-interactive to no; only root login (prohibit-password
# by default) proves our drop-in is the one in effect.
sshd=$(sudo sshd -T)
grep -qx 'passwordauthentication no' <<<"$sshd"
grep -qx 'kbdinteractiveauthentication no' <<<"$sshd"
grep -qx 'permitrootlogin no' <<<"$sshd"
ok sshd keys only
# Published ports bypass ufw: the default bridge and new networks (compose's) bind them to 127.0.0.1. Checked
# by publishing one and reading the listening socket, not the network's option. One EXIT trap for the whole run:
# it removes the container and network when an assertion fails, and the sshd guard drop-in (below) when the run
# fails or is interrupted while it exists.
guard=/etc/ssh/sshd_config.d/00-djd-test.conf
cleanup() {
    sudo docker rm -f djd-check >/dev/null 2>&1 || true
    sudo docker network rm djd-net >/dev/null 2>&1 || true
    sudo rm -f "$guard"
}
trap cleanup EXIT
sudo docker network create djd-net >/dev/null
for net in bridge djd-net; do
    sudo docker run -d --rm --name djd-check --network "$net" -p 80 busybox sleep 600 >/dev/null
    ports=$(sudo docker port djd-check 80/tcp)
    port=${ports%%$'\n'*}
    port=${port##*:}
    listeners=$(ss -ltn)
    grep -qE "[[:space:]]127\.0\.0\.1:${port}[[:space:]]" <<<"$listeners" || {
        echo "network $net: nothing listens on 127.0.0.1:$port: $listeners" >&2
        exit 1
    }
    if grep -qE "[[:space:]](0\.0\.0\.0|\*|\[::\]):${port}[[:space:]]" <<<"$listeners"; then
        echo "network $net publishes port $port on every interface: $listeners" >&2
        exit 1
    fi
    sudo docker rm -f djd-check >/dev/null
done
sudo docker network rm djd-net >/dev/null
ok docker publishes on 127.0.0.1
# sshd is socket-activated on 26.04: ssh.service stays idle until a connection
for unit in ssh.socket avahi-daemon xrdp docker; do
    systemctl is-active --quiet "$unit" || {
        echo "$unit is not active" >&2
        exit 1
    }
done
ok services
grep -qw docker <<<"$(id -nG "$USER")"
ok docker group
# the system locale stays English (pam_env reads /etc/default/locale, which 26.04 links to /etc/locale.conf); the
# desktop session sets ja_JP.UTF-8 in ~/.xsession, and that locale has to exist
grep -qx 'LANG=C.UTF-8' /etc/default/locale
grep -qi '^ja_JP.utf8$' <<<"$(locale -a)"
# a here-string, not a pipe: grep -q exiting early would SIGPIPE fc-list under pipefail
grep -q 'HackGen35 Console NF' <<<"$(fc-list : family)"
ok desktop locale and font
[ "$(ini_value /etc/xrdp/xrdp.ini Globals security_layer)" = tls ]
[ "$(ini_value /etc/xrdp/sesman.ini Security AllowRootLogin)" = false ]
# the files are not the daemon: xrdp started when its package was installed, before the final hook set these, so the
# running one must have been (re)started after the last change to either file
started=$(date -d "$(systemctl show -p ActiveEnterTimestamp --value xrdp)" +%s)
for ini in /etc/xrdp/xrdp.ini /etc/xrdp/sesman.ini; do
    [ "$started" -ge "$(stat -c %Y "$ini")" ] || {
        echo "xrdp has run since before $ini last changed: the hardening is in the file, not in the daemon" >&2
        exit 1
    }
done
ok xrdp runs with the hardened settings
bash ~/.dotfiles/tests/desktop-apps.sh
# plan covers packages, files, services and the firewall; doctor (above) covers the rest
plan=$(mise bootstrap plan --detailed-exitcode 2>&1) || {
    printf '%s\n' "$plan" >&2
    exit 1
}
ok converged

# warp: the package starts its own systemd unit, and the daemon answers before anyone registers a device (a
# registration creates one on Cloudflare's side, so this test never makes it). The status goes through a variable:
# a failing warp-cli would otherwise vanish behind grep
systemctl is-active --quiet warp-svc
warp_status=$(warp-cli --accept-tos status 2>&1)
grep -q 'Registration Missing' <<<"$warp_status" || {
    printf '%s\n' "$warp_status" >&2
    exit 1
}
ok warp-svc runs and waits for a registration

# sshd keeps the first value it reads, so a drop-in that sorts before ours can turn passwords back on. apply
# and doctor must both refuse that. The drop-in goes in with the EXIT trap (cleanup) already set, so a red or
# interrupted run does not leave it behind; the VM is only kept with DJD_KEEP_VM=1. The running daemon is not
# asserted: the hook does not restart it.
echo 'PasswordAuthentication yes' | sudo tee "$guard" >/dev/null
apply_rc=0
apply_out=$(djd apply 2>&1) || apply_rc=$?
doctor_rc=0
doctor_out=$(djd doctor 2>&1) || doctor_rc=$?
sudo rm -f "$guard"
trap - EXIT
if [ "$apply_rc" = 0 ]; then
    echo "djd apply accepted a drop-in that turns passwords on" >&2
    exit 1
fi
grep -q 'keys-only' <<<"$apply_out" || {
    echo "djd apply failed, but not on sshd: $apply_out" >&2
    exit 1
}
if [ "$doctor_rc" = 0 ]; then
    echo "djd doctor accepted a drop-in that turns passwords on" >&2
    exit 1
fi
grep -q '^FAIL sshd' <<<"$doctor_out" || {
    echo "djd doctor failed, but not on sshd: $doctor_out" >&2
    exit 1
}
# without the drop-in the same apply succeeds, so the refusal was the drop-in's doing
djd apply >/dev/null
doctor=$(djd doctor 2>&1) || {
    echo "djd doctor failed once the drop-in was removed: $doctor" >&2
    exit 1
}
ok sshd override refused by apply and doctor

# the desktop never adds --no-sandbox to Brave (only the Docker image does). Control: the file the grep would
# read is there, or the grep below would find nothing in a missing file.
test -f /usr/share/applications/brave-browser.desktop
if grep -rq -- --no-sandbox ~/.local/share/applications /usr/share/applications/brave-browser.desktop 2>/dev/null; then
    echo "Brave is launched with --no-sandbox" >&2
    exit 1
fi
ok brave keeps its sandbox

# desktop-final puts the user in the groups that Wireshark captures through and fusuma reads input through. The Electron
# profile (Obsidian, Ferdium) is loaded where AppArmor runs, and only that is checked: a kernel without it has nothing to load.
grep -qw "$(id -un)" <<<"$(getent group wireshark)"
grep -qw "$(id -un)" <<<"$(getent group input)"
if [ -d /sys/kernel/security/apparmor ]; then
    sudo grep -q '^djd-obsidian ' /sys/kernel/security/apparmor/profiles
    sudo grep -q '^djd-ferdium ' /sys/kernel/security/apparmor/profiles
fi
ok wireshark and input groups, electron apparmor profiles

# unapply deletes the files a module wrote and leaves its packages and firewall rules, so SSH stays reachable
djd module remove server >/dev/null
test ! -e /etc/ssh/sshd_config.d/10-djd.conf
test ! -e /etc/docker/daemon.json
grep -qE '^22/tcp +LIMIT +Anywhere' <<<"$(sudo ufw status)"
# the desktop is in the base, so removing a module leaves it in place
test -e ~/.xsession
grep -qx 'LANG=C.UTF-8' /etc/default/locale
djd doctor
ok module remove server
