#!/usr/bin/env bash
# Prepares a new server; ostoja-setup.service runs it at every boot, so every step can be repeated.
# Exit 65 stops the repeating: a disk that holds something else, or volumes without the file release.
set -euo pipefail
export LC_ALL=C DEBIAN_FRONTEND=noninteractive

# The tests give the server a root directory and a source of their own.
root=${OSTOJA_ROOT:-}
repo_url=${OSTOJA_REPO_URL:-https://github.com/lsawicki-cdv/ostoja.git}
settings=$root/etc/ostoja/server.env
claim=$root/usr/local/lib/ostoja/claim.py
lock=$root/run/ostoja.lock
fstab=$root/etc/fstab
units=$root/etc/systemd/system
apt_conf=$root/etc/apt/apt.conf.d/52ostoja
data=$root/srv/ostoja
volumes=$root/var/lib/docker/volumes
repo=$root/opt/ostoja

fail() { echo "setup.sh: $*" >&2; exit 1; }
refuse() { echo "setup.sh: $*; nothing was changed, and setup is not repeated" >&2; exit 65; }

read_settings() {
    local key value
    volume='' domain='' first_commit=''
    # The second test reads a last line without a newline.
    while IFS='=' read -r key value || [ -n "$key" ]; do
        case $key in
        DATA_VOLUME_ID) volume=$value ;;
        DOMAIN) domain=$value ;;
        FIRST_COMMIT) first_commit=$value ;;
        esac
    done <"$settings"
    [[ $volume =~ ^vol-[0-9a-f]+$ && -n $domain && $first_commit =~ ^[0-9a-f]{40}$ ]] || fail "$settings is incomplete"
}

# Waits while another program, such as the first boot's, holds the package lock, and finishes what was cut off.
finish_packages() {
    local said
    until said=$(dpkg --configure -a 2>&1); do
        if [[ $said != *'locked by another process'* ]]; then
            echo "setup.sh: dpkg: $said" >&2
            # A dependency that was not yet unpacked: only apt can fetch it.
            install_packages -f
            return
        fi
        sleep 10
    done
}

install_packages() {
    apt-get -o DPkg::Lock::Timeout=-1 update -q
    apt-get -o DPkg::Lock::Timeout=-1 install -y -q "$@"
}

# Makes a file system on a blank disk only. blkid also finds what is not a file system, such as a partition table.
prepare_disk() {
    local found status=0
    found=$(blkid -p -o export "$disk") || status=$?
    if [ "$status" = 0 ]; then
        grep -qx TYPE=ext4 <<<"$found" && grep -qx LABEL=ostoja <<<"$found" && return
        refuse "the data disk holds something else"
    fi
    # 8: more than one kind of content. 2: none that blkid knows.
    [ "$status" != 8 ] || refuse "the data disk holds something else"
    [ "$status" = 2 ] || fail "blkid ended with $status"
    # A new encrypted disk is full of random-looking bytes. A damaged own one still has copies of its header, anywhere
    # on the disk: the magic number at byte 56 of it, the label at byte 120. A failed read ends with 1.
    status=0
    python3 - "$disk" <<'PY' || status=$?
import sys
label = b'ostoja'.ljust(16, b'\0')
tail = b''
with open(sys.argv[1], 'rb') as disk:
    while chunk := disk.read(1 << 22):
        data = tail + chunk
        at = data.find(label)
        while at >= 0:
            if at >= 64 and data[at - 64:at - 62] == b'\x53\xef':
                sys.exit(3)
            at = data.find(label, at + 1)
        # One byte less than from the magic number to the label's end.
        tail = data[-79:]
PY
    [ "$status" != 3 ] || refuse "the data disk holds a copy of an ostoja file system's header"
    [ "$status" = 0 ] || fail "the data disk cannot be read"
    mkfs.ext4 -q -L ostoja "$disk"
}

# The mounts, and the rule that Docker starts only with them.
mount_disk() {
    mkdir -p "$data" "$volumes" "$units/docker.service.d" "$(dirname "$fstab")"
    {
        awk -v a="$data" -v b="$volumes" '$2 != a && $2 != b' "$fstab"
        echo "$disk $data ext4 defaults,nofail 0 2"
        echo "$data/volumes $volumes none bind,nofail,x-systemd.requires-mounts-for=$data 0 0"
    } >"$fstab.new"
    mv "$fstab.new" "$fstab"
    printf '[Unit]\nRequiresMountsFor=%s\nAssertPathIsMountPoint=%s\n' "$volumes" "$volumes" \
        >"$units/docker.service.d/ostoja.conf"
    systemctl daemon-reload
    mountpoint -q "$data" || mount "$data"
    mkdir -p "$data/volumes"
    mountpoint -q "$volumes" || mount "$volumes"
}

automatic_updates() {
    mkdir -p "$(dirname "$apt_conf")"
    cat >"$apt_conf" <<'END'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
Unattended-Upgrade::Automatic-Reboot "true";
Unattended-Upgrade::Automatic-Reboot-Time "03:30";
END
}

# The commit in release; first_commit for a new disk, which has neither release nor volumes.
choose_commit() {
    local found
    new_disk=''
    if [ -e "$data/release" ]; then
        commit=$(<"$data/release")
    else
        found=$(docker volume ls -q)
        [ -z "$found" ] || refuse "there are volumes but no $data/release"
        commit=$first_commit new_disk=1
    fi
    [[ $commit =~ ^[0-9a-f]{40}$ ]] || fail "$data/release holds no commit id"
}

fetch_commit() {
    git init -q "$repo"
    # A cut-off run leaves git's lock files; setup's own lock keeps anyone else out.
    find "$repo/.git" -name '*.lock' -delete
    # A hung download ends, so that it is repeated: below 1000 bytes/s for 60 s.
    git -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=60 -C "$repo" fetch -q --depth 1 "$repo_url" "$commit"
    git -C "$repo" checkout -q --force --detach "$commit"
    # Only after the fetch, so that a wrong commit never stays on the disk.
    if [ -n "$new_disk" ]; then
        echo "$commit" >"$data/release.new"
        sync "$data/release.new"
        mv "$data/release.new" "$data/release"
    fi
}

# .env stays on the data disk. Its secrets are made once, the mail lines are written on every run.
write_env() {
    local mail line
    if [ ! -e "$data/.env" ]; then
        rm -f "$data/.env.new"
        bash "$repo/server/stack/new-env.sh" "$domain" "$data/.env.new" >/dev/null
        sync "$data/.env.new"
        mv "$data/.env.new" "$data/.env"
    fi
    mail=$(python3 "$claim" parameter)
    while IFS= read -r line; do
        [[ $line == MAILER_DSN=?* || $line == SUPLA_MAILER_FROM=?* ]] || fail "the mail parameter has another form"
    done <<<"$mail"
    rm -f "$data/.env.new"
    (
        umask 077
        {
            grep -vE '^(MAILER_DSN|SUPLA_MAILER_FROM)=' "$data/.env"
            printf '%s\n' "$mail"
        } >"$data/.env.new"
    )
    sync "$data/.env.new"
    mv "$data/.env.new" "$data/.env"
    ln -sfn "$data/.env" "$repo/server/stack/.env"
}

# A watch that does not start raises its own alarm, so it never stops the setup.
start_watch() {
    local from=$repo/server/aws/host
    [ -f "$from/ostoja-watch.timer" ] || { echo "setup.sh: this commit has no watch" >&2; return 0; }
    { cp "$from"/ostoja-watch.{service,timer} "$units/" && systemctl daemon-reload &&
        systemctl enable --now ostoja-watch.timer; } || echo "setup.sh: the watch did not start" >&2
}

# Without waiting for health: that is the watch's concern. docker start, so that no container waits for another.
start_stack() {
    local compose=(docker compose -f "$repo/server/stack/compose.yml") ids
    "${compose[@]}" up --no-start --quiet-pull
    ids=$("${compose[@]}" ps -aq)
    # shellcheck disable=SC2086
    docker start $ids >/dev/null
}

main() {
    # Held by update.sh too.
    exec 9>"$lock"
    flock 9
    read_settings
    # The name of an EBS disk on Ubuntu: its id without the hyphen.
    disk=$root/dev/disk/by-id/nvme-Amazon_Elastic_Block_Store_${volume/-/}

    finish_packages
    install_packages python3-boto3
    python3 "$claim" claim
    # The system names an attached disk a moment later.
    for _ in {1..60}; do
        [ -e "$disk" ] && break
        sleep 1
    done
    [ -e "$disk" ] || fail "the data disk is missing"
    prepare_disk
    mount_disk

    install_packages docker.io docker-compose-v2 git openssl unattended-upgrades
    automatic_updates
    systemctl start docker

    choose_commit
    fetch_commit
    write_env
    start_watch
    start_stack
}

main "$@"
