#!/usr/bin/env bash
# Tests setup.sh and its service: the disk is an image file, the tools that change a system are stand-ins on PATH.
set -uo pipefail

here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# A git hook's variables would point git at the real repository.
# shellcheck disable=SC2046
unset $(git rev-parse --local-env-vars)
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
# A real docker, should one ever be reached, finds no daemon.
unset DOCKER_CONTEXT
export DOCKER_HOST=unix://$tmp/no-docker.sock

failed=0
fail() { echo "FAIL: $case_name: $*" >&2; failed=1; }

# The source the server fetches from: this repository's new-env.sh and compose file in two commits.
git init -q "$tmp/source"
mkdir -p "$tmp/source/server/stack"
cp "$here/../../stack/new-env.sh" "$here/../../stack/compose.yml" "$tmp/source/server/stack/"
commit() {
    git -C "$tmp/source" add -A
    git -C "$tmp/source" -c user.name=test -c user.email=test@example.org commit -q --allow-empty -m "$1"
    git -C "$tmp/source" rev-parse HEAD
}
first=$(commit first)
second=$(commit second)
git -C "$tmp/source" config uploadpack.allowAnySHA1InWant true

# Each stand-in logs its call to $CASE/log; files in $CASE steer it.
mkdir "$tmp/bin"
stand_in() { { printf '#!/usr/bin/env bash\necho "%s $*" >>"$CASE/log"\n' "$1"; cat; } >"$tmp/bin/$1"; chmod +x "$tmp/bin/$1"; }
stand_in apt-get <<'END'
if [[ " $* " == *" docker.io "* ]]; then
    cp "$OSTOJA_ROOT/etc/systemd/system/docker.service.d/ostoja.conf" "$CASE/drop-in-at-docker" 2>/dev/null
fi
[ ! -e "$CASE/fail-apt" ] || exit 100
END
stand_in dpkg <<'END'
if [ -e "$CASE/locked" ]; then
    rm "$CASE/locked"
    echo "dpkg: error: dpkg frontend lock was locked by another process" >&2
    exit 2
fi
[ ! -e "$CASE/fail-dpkg" ] || { echo "dpkg: dependency problems prevent configuration of libblockdev3" >&2; exit 1; }
END
# The real git, after the log.
stand_in git <<'END'
PATH=${PATH#*:} exec git "$@"
END
stand_in systemctl <<'END'
[ ! -e "$CASE/fail-watch" ] || [[ $* != *ostoja-watch* ]]
END
stand_in mount <<'END'
[ ! -e "$CASE/fail-mount" ] || exit 32
echo "$1" >>"$CASE/mounted"
END
stand_in mountpoint <<'END'
grep -qsxF -- "${!#}" "$CASE/mounted"
END
stand_in sleep <<'END'
exit 0
END
stand_in docker <<'END'
case "$*" in
'volume ls -q')
    [ ! -e "$CASE/fail-docker" ] || exit 1
    cat "$CASE/volumes" 2>/dev/null || true ;;
*' up '*) [ ! -e "$CASE/fail-up" ] ;;
*' ps -aq') printf '%s\n' c1 c2 c3 c4 ;;
esac
END

# new_server <name> [disk]: a server with a blank data disk, or with a copy of the given image.
new_server() {
    case_name=$1
    export CASE=$tmp/$1
    root=$CASE/root
    data=$root/srv/ostoja
    disk=$root/dev/disk/by-id/nvme-Amazon_Elastic_Block_Store_vol0123456789abcdef0
    mkdir -p "$root"/{etc/ostoja,dev/disk/by-id,run,usr/local/lib/ostoja}
    if [ -n "${2:-}" ]; then cp "$2" "$disk"; else truncate -s 16M "$disk"; fi
    echo 'LABEL=cloudimg-rootfs / ext4 defaults 0 1' >"$root/etc/fstab"
    cat >"$root/etc/ostoja/server.env" <<END
REGION=eu-north-1
DATA_VOLUME_ID=vol-0123456789abcdef0
ADDRESS_ID=eipalloc-0123456789abcdef0
MAIL_PARAMETER=/ostoja/mail
DOMAIN=supla.example.org
FIRST_COMMIT=$first
END
    printf 'MAILER_DSN=smtp://key:first-mail-secret@smtp.example.org:587\nSUPLA_MAILER_FROM=supla@supla.example.org\n' \
        >"$CASE/mail"
    cat >"$root/usr/local/lib/ostoja/claim.py" <<'END'
import os, sys
case = os.environ['CASE']
with open(f'{case}/log', 'a') as log:
    print('claim', sys.argv[1], file=log)
if sys.argv[1] == 'parameter':
    print(open(f'{case}/mail').read(), end='')
END
}

# run <expected status>: setup.sh on the current server; "fails" is any status but 0 and 65.
run() {
    local status=0
    : >"$CASE/log"
    OSTOJA_ROOT=$root OSTOJA_REPO_URL=${source_url:-$tmp/source} PATH=$tmp/bin:$PATH \
        timeout 60 bash "$here/setup.sh" >"$CASE/out" 2>&1 || status=$?
    case $1 in
    fails) [ "$status" != 0 ] && [ "$status" != 65 ] && [ "$status" != 124 ] && return ;;
    *) [ "$status" = "$1" ] && return ;;
    esac
    fail "status $status, not $1"
    sed 's/^/    /' "$CASE/out" >&2
}
logged() { grep -qE -- "$1" "$CASE/log"; }
has() { logged "$1" || fail "no call: $1"; }
has_not() { ! logged "$1" || fail "unexpected call: $1"; }
line_of() { grep -nE -m1 -- "$1" "$CASE/log" | cut -d: -f1; }
# before <first> <second>: both are called, in this order.
before() {
    local a b
    a=$(line_of "$1") b=$(line_of "$2")
    [ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ] || fail "'$1' does not come before '$2'"
}
sum() { sha256sum "$1" | cut -d' ' -f1; }
own_disk() { [ "$(blkid -p -s TYPE -o value "$disk") $(blkid -p -s LABEL -o value "$disk")" = 'ext4 ostoja' ]; }

# A new server with a blank disk, and a second run on it.
new_server blank
run 0
own_disk || fail "no file system on the blank disk"
before '^claim claim' '^apt-get .*install .*docker.io'
before '^dpkg --configure -a' '^apt-get .*install .*python3-boto3'
before '^apt-get .*install .*python3-boto3' '^claim claim'
before '^claim claim' "^mount $data\$"
before "^mount $data\$" "^mount $root/var/lib/docker/volumes\$"
before "^mount $root/var/lib/docker/volumes\$" '^apt-get .*install .*docker.io .*docker-compose-v2'
before '^systemctl start docker' '^docker volume ls'
before '^docker volume ls' '^claim parameter'
has '^git -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=60 .* fetch '
before '^claim parameter' '^docker compose .* up .*--no-start'
before '^docker compose .* up .*--no-start' '^docker start c1 c2 c3 c4$'
has_not '^docker compose .*--wait'
has_not 'ostoja-watch'
grep -q 'DPkg::Lock::Timeout' "$CASE/log" || fail "apt-get does not wait for the package lock"
grep -qx "RequiresMountsFor=$root/var/lib/docker/volumes" "$CASE/drop-in-at-docker" 2>/dev/null &&
    grep -qx "AssertPathIsMountPoint=$root/var/lib/docker/volumes" "$CASE/drop-in-at-docker" ||
    fail "Docker is installed before its mount rule"
grep -q 'Automatic-Reboot "true";' "$root/etc/apt/apt.conf.d/52ostoja" &&
    grep -q 'Automatic-Reboot-Time "03:30";' "$root/etc/apt/apt.conf.d/52ostoja" &&
    grep -q 'Unattended-Upgrade "1";' "$root/etc/apt/apt.conf.d/52ostoja" || fail "no automatic updates"
[ -d "$data/volumes" ] || fail "no volumes directory on the disk"
[ "$(cat "$data/release" 2>/dev/null)" = "$first" ] || fail "release does not name first_commit"
[ "$(git -C "$root/opt/ostoja" rev-parse HEAD)" = "$first" ] || fail "first_commit is not checked out"
[ "$(readlink "$root/opt/ostoja/server/stack/.env")" = "$data/.env" ] || fail ".env is not linked into the stack"
[ "$(stat -c %a "$data/.env")" = 600 ] || fail ".env has mode $(stat -c %a "$data/.env")"
grep -qx 'SUPLA_HOST_ADDRESS=supla.example.org' "$data/.env" || fail ".env lacks the domain"
grep -qx 'MAILER_DSN=smtp://key:first-mail-secret@smtp.example.org:587' "$data/.env" || fail ".env lacks the mail"
secrets=$(grep -E '^(DATABASE_PASSWORD|DATABASE_ROOT_PASSWORD|APP_SECRET)=.' "$data/.env")
[ "$(wc -l <<<"$secrets")" = 3 ] || fail ".env lacks a secret"
no_secret() {
    local value
    while IFS='=' read -r _ value; do
        ! grep -qF -- "$value" "$CASE/out" "$CASE/log" || fail "a secret is printed"
    done <<<"$secrets"
    ! grep -q 'mail-secret' "$CASE/out" "$CASE/log" || fail "the mail secret is printed"
}
no_secret

id=$(sum "$disk")
printf 'MAILER_DSN=smtp://key:second-mail-secret@smtp.example.org:587\nSUPLA_MAILER_FROM=supla@supla.example.org\n' \
    >"$CASE/mail"
run 0
[ "$(sum "$disk")" = "$id" ] || fail "the own file system is changed"
[ "$(grep -E '^(DATABASE_PASSWORD|DATABASE_ROOT_PASSWORD|APP_SECRET)=' "$data/.env")" = "$secrets" ] ||
    fail "the secrets changed"
[ "$(grep -c '^MAILER_DSN=' "$data/.env")" = 1 ] && [ "$(grep -c '^SUPLA_MAILER_FROM=' "$data/.env")" = 1 ] ||
    fail "the mail lines are there twice"
grep -qx 'MAILER_DSN=smtp://key:second-mail-secret@smtp.example.org:587' "$data/.env" || fail "the old mail stays"
[ "$(stat -c %a "$data/.env")" = 600 ] || fail ".env has mode $(stat -c %a "$data/.env") after the second run"
[ "$(wc -l <"$root/etc/fstab")" = 3 ] || fail "fstab grows"
has_not "^mount "
no_secret
own_image=$tmp/own.img
cp "$disk" "$own_image"

new_server fstab "$own_image"
run 0
grep -qx 'LABEL=cloudimg-rootfs / ext4 defaults 0 1' "$root/etc/fstab" || fail "the root's line is gone"
[ "$(sed -n 2p "$root/etc/fstab")" = "$disk $data ext4 defaults,nofail 0 2" ] || fail "the disk's line"
[ "$(sed -n 3p "$root/etc/fstab")" = \
    "$data/volumes $root/var/lib/docker/volumes none bind,nofail,x-systemd.requires-mounts-for=$data 0 0" ] ||
    fail "the volumes' line"
[ "$(sum "$disk")" = "$(sum "$own_image")" ] || fail "the own file system is changed"

# A new encrypted disk of AWS holds random-looking bytes, not zeros; the start is left to blkid.
python3 -c 'import random, sys
random.seed(1)
sys.stdout.buffer.write(bytes(4096) + random.randbytes((16 << 20) - 4096))' >"$tmp/random.img"
truncate -s 16M "$tmp/end.img"
printf x | dd of="$tmp/end.img" bs=1 seek=$((16 * 1024 * 1024 - 1)) conv=notrunc status=none
for kind in random end; do
    new_server "disk-$kind" "$tmp/$kind.img"
    run 0
    own_disk || fail "no file system on the disk"
done

# Disks that must not be touched.
truncate -s 16M "$tmp/foreign.img"
mkfs.ext4 -q -L other "$tmp/foreign.img"
truncate -s 16M "$tmp/swap.img"
mkswap "$tmp/swap.img" >/dev/null 2>&1
# Large enough for ext4 to keep a copy of its header: the second block group starts at 128 MiB.
truncate -s 200M "$tmp/damaged.img"
mkfs.ext4 -q -L ostoja "$tmp/damaged.img"
dd if=/dev/zero of="$tmp/damaged.img" bs=64K count=1 conv=notrunc status=none
# header_copy <image> <offset>: zeros but for the own disk's header, which ext4 starts at byte 1024.
header_copy() {
    truncate -s 16M "$1"
    dd if="$own_image" of="$1" bs=1 skip=1024 count=1024 seek="$2" conv=notrunc status=none
}
header_copy "$tmp/copy.img" $((12 << 20))
# The worst place for a search in 4 MiB chunks: only the last byte of the label, 135 bytes in, is in the second.
header_copy "$tmp/across.img" $(((4 << 20) - 135))
for kind in foreign swap damaged copy across; do
    new_server "disk-$kind" "$tmp/$kind.img"
    run 65
    [ "$(sum "$disk")" = "$(sum "$tmp/$kind.img")" ] || fail "the disk is changed"
    has_not '^mount '
done

new_server disk-missing
rm "$disk"
run fails

new_server disk-unreadable
chmod 0 "$disk"
[ -r "$disk" ] || run fails

# The disk's second read fails: Python loads this file at its start.
new_server disk-read-fails
mkdir "$CASE/python"
cat >"$CASE/python/sitecustomize.py" <<'END'
import builtins, io

class FailingDisk(io.BufferedReader):
    def read(self, size=-1):
        if self.tell():
            raise OSError(5, 'Input/output error')
        return super().read(size)

real_open = builtins.open
builtins.open = lambda path, *args, **kwargs: (
    FailingDisk(io.FileIO(path)) if '/dev/disk/' in str(path) else real_open(path, *args, **kwargs))
END
id=$(sum "$disk")
PYTHONPATH=$CASE/python run fails
grep -q 'Input/output error' "$CASE/out" || fail "the read did not fail"
[ "$(sum "$disk")" = "$id" ] || fail "a file system is made on a disk that was not read"
has_not '^mount '

new_server mount-fails
: >"$CASE/fail-mount"
run fails
has_not 'docker.io'
[ ! -e "$data/release" ] || fail "release is written without the disk"

# Which commit.
new_server release "$own_image"
mkdir -p "$data"
echo "$second" >"$data/release"
echo ostoja-server_db-data >"$CASE/volumes"
run 0
[ "$(git -C "$root/opt/ostoja" rev-parse HEAD)" = "$second" ] || fail "release is not used"
[ "$(cat "$data/release")" = "$second" ] || fail "release is changed"

new_server docker-files
mkdir -p "$root/var/lib/docker/volumes" "$data/volumes"
touch "$root/var/lib/docker/volumes"/{metadata.db,backingFsBlockDev} "$data/volumes"/{metadata.db,backingFsBlockDev}
run 0
[ "$(cat "$data/release" 2>/dev/null)" = "$first" ] || fail "first_commit is not taken"

new_server volumes-without-release "$own_image"
echo ostoja-server_db-data >"$CASE/volumes"
run 65
[ ! -e "$data/release" ] && [ ! -e "$data/.env" ] && [ ! -e "$root/opt/ostoja" ] || fail "something was written"
has_not '^docker (compose|start)'

new_server docker-silent "$own_image"
: >"$CASE/fail-docker"
run fails
[ ! -e "$data/release" ] || fail "release is written"

new_server bad-release "$own_image"
mkdir -p "$data"
echo main >"$data/release"
run fails
[ ! -e "$root/opt/ostoja/server" ] || fail "something is checked out"

new_server no-final-newline
truncate -s -1 "$root/etc/ostoja/server.env"
run 0

# Failures that are repeated.
new_server download
source_url=$tmp/none run fails
[ ! -e "$data/release" ] || fail "release is written before the fetch"
has_not '^docker (compose|start)'
run 0

new_server wrong-commit
sed -i "s/^FIRST_COMMIT=.*/FIRST_COMMIT=$(printf '0%.0s' {1..40})/" "$root/etc/ostoja/server.env"
run fails
[ ! -e "$data/release" ] || fail "a wrong commit stays on the disk"

new_server packages
: >"$CASE/fail-apt"
run fails

new_server dpkg-locked
: >"$CASE/locked"
run 0
[ "$(grep -c '^dpkg --configure -a' "$CASE/log")" = 2 ] || fail "the locked dpkg is not tried again"

# Cut off before a dependency was unpacked: only apt can fetch it.
new_server dpkg-unfinished
: >"$CASE/fail-dpkg"
run 0
before '^dpkg --configure -a' '^apt-get .* update'
before '^apt-get .* update' '^apt-get .*install -y -q -f$'
before '^apt-get .*install -y -q -f$' '^apt-get .*install .*python3-boto3'
grep -q 'libblockdev3' "$CASE/out" || fail "dpkg's output is not shown"

new_server dpkg-broken
: >"$CASE/fail-dpkg"
: >"$CASE/fail-apt"
run fails
has '^apt-get .* update'
has_not 'python3-boto3'
grep -q 'libblockdev3' "$CASE/out" || fail "dpkg's output is not shown"

new_server mail-odd
echo '<html>first-mail-secret' >"$CASE/mail"
run fails
! grep -q 'mail-secret' "$CASE/out" || fail "the parameter is printed"
! grep -q '<html>' "$data/.env" || fail "the odd parameter is written"

new_server stack
: >"$CASE/fail-up"
run fails
has_not '^docker start'

new_server interrupted
run 0
touch "$root/opt/ostoja/.git/index.lock"
: >"$data/.env.new"
run 0
[ "$(stat -c %a "$data/.env")" = 600 ] || fail "a left file gives .env mode $(stat -c %a "$data/.env")"

# The watch comes from the fetched commit; without it, or when it does not start, the stack still does.
mkdir -p "$tmp/source/server/aws/host"
echo service >"$tmp/source/server/aws/host/ostoja-watch.service"
echo timer >"$tmp/source/server/aws/host/ostoja-watch.timer"
watched=$(commit watch)
new_server watch
sed -i "s/^FIRST_COMMIT=.*/FIRST_COMMIT=$watched/" "$root/etc/ostoja/server.env"
run 0
before '^systemctl enable --now ostoja-watch.timer' '^docker compose .* up '
[ -f "$root/etc/systemd/system/ostoja-watch.service" ] && [ -f "$root/etc/systemd/system/ostoja-watch.timer" ] ||
    fail "the watch's units are not installed"
: >"$CASE/fail-watch"
run 0
has '^docker start '

# The lock of setup and update.
new_server lock
exec 8>"$root/run/ostoja.lock"
flock 8
: >"$CASE/log"
status=0
OSTOJA_ROOT=$root OSTOJA_REPO_URL=$tmp/source PATH=$tmp/bin:$PATH timeout 2 bash "$here/setup.sh" >"$CASE/out" 2>&1 ||
    status=$?
[ "$status" = 124 ] && [ ! -s "$CASE/log" ] || fail "setup does not wait for the lock (status $status)"
exec 8>&-

# The service: repeated every 60 s without a limit, except after 65.
case_name=service
unit=$here/ostoja-setup.service
for line in Type=oneshot Restart=on-failure RestartSec=60 RestartPreventExitStatus=65 StartLimitIntervalSec=0 \
    ExecStart=/usr/local/lib/ostoja/setup.sh WantedBy=multi-user.target; do
    grep -qx "$line" "$unit" 2>/dev/null || fail "no line $line"
done
# A copy, whose program exists here. An unknown key is only a warning, so any word about the unit fails.
sed 's|^ExecStart=.*|ExecStart=/bin/true|' "$unit" >"$tmp/ostoja-setup.service"
said=$(systemd-analyze verify "$tmp/ostoja-setup.service" 2>&1) || fail "systemd-analyze refuses it: $said"
! grep -q 'ostoja' <<<"$said" || fail "systemd-analyze: $said"

[ "$failed" = 0 ] && echo "test_setup.sh: ok"
exit "$failed"
