#!/usr/bin/env bash
# update.sh <commit>: brings the server to a commit of this repository. Take a snapshot first; it is the way back.
# The checkout replaces this file while bash runs it, so nothing is run before the whole of it is read (last line).
set -euo pipefail
export LC_ALL=C

# The tests give the server a root directory and a source of their own.
root=${OSTOJA_ROOT:-}
repo_url=${OSTOJA_REPO_URL:-https://github.com/lsawicki-cdv/ostoja.git}
lock=$root/run/ostoja.lock
units=$root/etc/systemd/system
data=$root/srv/ostoja
repo=$root/opt/ostoja

fail() { echo "update.sh: $*" >&2; exit 1; }

# Everything that can fail without harm comes before the checkout.
fetch_version() {
    # A cut-off run leaves git's lock files; the lock keeps anyone else out.
    find "$repo/.git" -name '*.lock' -delete
    # A hung download ends: below 1000 bytes/s for 60 s.
    git -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=60 -C "$repo" fetch -q --depth 1 "$repo_url" "$commit" ||
        fail "$commit cannot be fetched; nothing was changed"
    # Without these the server would not be watched, or could not be updated again.
    local path
    for path in server/aws/host/{update.sh,watch.py,ostoja-watch.service,ostoja-watch.timer}; do
        git -C "$repo" cat-file -e "$commit:$path" 2>/dev/null || fail "$commit lacks $path; nothing was changed"
    done
    # The new images, while the old version still runs.
    git -C "$repo" show "$commit:server/stack/compose.yml" |
        docker compose --project-directory "$repo/server/stack" -f - pull --quiet ||
        fail "the images of $commit cannot be downloaded; nothing was changed"
}

write_release() {
    # Chained: set -e does not act in a function whose failure the caller handles.
    echo "$commit" >"$data/release.new" && sync "$data/release.new" && mv "$data/release.new" "$data/release"
}

switch_version() {
    git -C "$repo" checkout -q --force --detach "$commit" && write_release ||
        fail "the checkout of $commit or the writing of $data/release failed: the checkout may be new and release" \
            "old, and the stack was not restarted. You can run the same command again."
}

# The longest normal start, one service after another, takes about 8 minutes.
# Under timeout compose cannot read the terminal: a question from it would stop it until the limit.
start_stack() {
    timeout 900 docker compose -f "$repo/server/stack/compose.yml" up -d --force-recreate --wait </dev/null ||
        fail "the stack did not turn healthy with $commit. The database may already be changed, so do not run" \
            "update.sh with the old commit: restore the snapshot taken before the update, as \"Restore\" in" \
            "server/aws/README.md says."
}

# enable --now would leave a running timer with its old settings.
renew_watch() {
    local from=$repo/server/aws/host
    { cp "$from"/ostoja-watch.{service,timer} "$units/" && systemctl daemon-reload &&
        systemctl enable ostoja-watch.timer && systemctl restart ostoja-watch.timer; } ||
        fail "the stack runs $commit, but the watch was not renewed"
}

main() {
    [[ $# == 1 && $1 =~ ^[0-9a-f]{40}$ ]] || fail "give one commit, as 40 hex digits"
    commit=$1
    # Held by setup.sh too.
    exec 9>"$lock"
    flock 9
    [ -e "$data/release" ] || fail "there is no $data/release: setup has not finished"

    fetch_version
    switch_version
    start_stack
    renew_watch
    echo "update.sh: the server runs $commit"
}

main "$@"; exit
