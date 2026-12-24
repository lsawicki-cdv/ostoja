#!/usr/bin/env bash
# Tests update.sh, run from a checkout that it replaces: docker, systemctl and timeout are stand-ins on PATH.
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

# The source: the running version, a newer one whose update.sh and units differ, and two odd ones.
git init -q "$tmp/source"
mkdir -p "$tmp/source/server/stack" "$tmp/source/server/aws/host"
from=$tmp/source/server/aws/host
commit() {
    git -C "$tmp/source" add -A
    git -C "$tmp/source" -c user.name=test -c user.email=test@example.org commit -q --allow-empty -m "$1"
    git -C "$tmp/source" rev-parse HEAD
}
cp "$here/update.sh" "$from/update.sh"
chmod +x "$from/update.sh"
echo 'name: old-stack' >"$tmp/source/server/stack/compose.yml"
echo 'old service' >"$from/ostoja-watch.service"
echo 'old timer' >"$from/ostoja-watch.timer"
old=$(commit old)
printf '#!/usr/bin/env bash\nexit 99\n' >"$from/update.sh"
echo 'name: new-stack' >"$tmp/source/server/stack/compose.yml"
echo 'new service' >"$from/ostoja-watch.service"
echo 'new timer' >"$from/ostoja-watch.timer"
new=$(commit new)
rm "$from"/ostoja-watch.*
unwatched=$(commit unwatched)
rm "$tmp/source/server/stack/compose.yml"
no_stack=$(commit no-stack)
git -C "$tmp/source" config uploadpack.allowAnySHA1InWant true

# Each stand-in logs its call to $CASE/log; files in $CASE steer it.
mkdir "$tmp/bin"
stand_in() { { printf '#!/usr/bin/env bash\necho "%s $*" >>"$CASE/log"\n' "$1"; cat; } >"$tmp/bin/$1"; chmod +x "$tmp/bin/$1"; }
# The real git. A checkout can also write into the running script, as a tool without git's care would.
stand_in git <<'END'
if [[ " $* " == *" checkout "* ]] && [ -e "$CASE/in-place" ]; then
    for _ in {1..2000}; do echo 'exit 99'; done >"$OSTOJA_ROOT/opt/ostoja/server/aws/host/update.sh"
fi
PATH=${PATH#*:} exec git "$@"
END
stand_in docker <<'END'
case " $* " in
*' pull '*)
    cat >"$CASE/pulled"
    [ ! -e "$CASE/fail-pull" ] ;;
*' up '*)
    cp "$OSTOJA_ROOT/srv/ostoja/release" "$CASE/release-at-up"
    cp "$OSTOJA_ROOT/opt/ostoja/server/stack/compose.yml" "$CASE/compose-at-up"
    [ ! -e "$CASE/hang-up" ] || exec sleep 30
    [ ! -e "$CASE/fail-up" ] ;;
esac
END
stand_in systemctl <<'END'
[ ! -e "$CASE/fail-watch" ] || [[ $* != restart* ]]
END
# The real timeout, with PATH kept for the docker stand-in; the limit of a hanging start is made short.
stand_in timeout <<'END'
[ ! -e "$CASE/hang-up" ] || set -- 1 "${@:2}"
exec /usr/bin/timeout "$@"
END

# new_server <name>: a server that runs the old version.
new_server() {
    case_name=$1
    export CASE=$tmp/$1
    root=$CASE/root
    data=$root/srv/ostoja
    repo=$root/opt/ostoja
    units=$root/etc/systemd/system
    mkdir -p "$data" "$units" "$root/run"
    git init -q "$repo"
    git -C "$repo" fetch -q --depth 1 "$tmp/source" "$old"
    git -C "$repo" checkout -q --detach "$old"
    echo "$old" >"$data/release"
    cp "$repo"/server/aws/host/ostoja-watch.* "$units/"
}

# update <argument...>: the server's own update.sh; sets status.
update() {
    status=0
    : >"$CASE/log"
    OSTOJA_ROOT=$root OSTOJA_REPO_URL=${source_url:-$tmp/source} PATH=$tmp/bin:$PATH \
        /usr/bin/timeout "${limit:-20}" "$repo/server/aws/host/update.sh" "$@" >"$CASE/out" 2>&1 || status=$?
}
succeeds() {
    [ "$status" = 0 ] && return
    fail "status $status, not 0"
    sed 's/^/    /' "$CASE/out" >&2
}
fails() { [ "$status" != 0 ] && [ "$status" != 124 ] || fail "status $status is no failure"; }
says() { grep -qF -- "$1" "$CASE/out" || fail "it does not say: $1"; }
logged() { grep -qE -- "$1" "$CASE/log"; }
has() { logged "$1" || fail "no call: $1"; }
has_not() { ! logged "$1" || fail "unexpected call: $1"; }
line_of() { grep -nE -m1 -- "$1" "$CASE/log" | cut -d: -f1; }
before() {
    local a b
    a=$(line_of "$1") b=$(line_of "$2")
    [ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ] || fail "'$1' does not come before '$2'"
}
head_of() { git -C "$repo" rev-parse HEAD; }
unchanged() {
    [ "$(cat "$data/release")" = "$old" ] || fail "release is changed"
    [ "$(head_of)" = "$old" ] || fail "the checkout is changed"
    [ "$(cat "$units/ostoja-watch.timer")" = 'old timer' ] || fail "the watch is changed"
    has_not '^docker .* up '
    has_not '^systemctl'
}

up='^docker compose .* up .*--force-recreate .*--wait'

new_server update
update "$new"
succeeds
[ "$(head_of)" = "$new" ] || fail "the commit is not checked out"
[ "$(cat "$repo/server/aws/host/update.sh")" = $'#!/usr/bin/env bash\nexit 99' ] || fail "the script is not replaced"
has '^git -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=60 .* fetch -q --depth 1 '
before '^git .* fetch ' '^docker compose .* -f - pull'
before '^docker compose .* -f - pull' '^git .* checkout '
[ "$(cat "$CASE/pulled" 2>/dev/null)" = 'name: new-stack' ] || fail "the new version's images are not downloaded"
[ "$(cat "$CASE/release-at-up" 2>/dev/null)" = "$new" ] || fail "release is not written before the start"
[ "$(cat "$CASE/compose-at-up" 2>/dev/null)" = 'name: new-stack' ] || fail "the old version is started"
has "$up"
has '^timeout 900 docker compose '
before "$up" '^systemctl daemon-reload'
before '^systemctl daemon-reload' '^systemctl restart ostoja-watch.timer'
has '^systemctl enable ostoja-watch.timer'
[ "$(cat "$units/ostoja-watch.service") $(cat "$units/ostoja-watch.timer")" = 'new service new timer' ] ||
    fail "the watch's units are not renewed"

# The script is read as a whole before the checkout.
new_server in-place
: >"$CASE/in-place"
update "$new"
succeeds
has '^systemctl restart ostoja-watch.timer'

# What setup.sh leaves behind after a cut-off run.
new_server lock-files
touch "$repo/.git/index.lock"
update "$new"
succeeds

new_server arguments
for bad in '' main HEAD "${new:0:39}" "${new}0" "${new^^}" "-${new:1}" "$new"$'\nx'; do
    update "$bad"
    fails
    unchanged
    [ ! -s "$CASE/log" ] || fail "'$bad' is not refused at once"
done
update
fails
update "$new" "$old"
fails
unchanged
[ ! -s "$CASE/log" ] || fail "two commits are not refused at once"

new_server not-set-up
rm "$data/release"
update "$new"
fails
[ ! -e "$data/release" ] && [ "$(head_of)" = "$old" ] || fail "something was written"
has_not '^docker'

# What cannot be fetched or downloaded changes nothing.
new_server no-source
source_url=$tmp/none update "$new"
fails
unchanged
says 'nothing was changed'

new_server wrong-commit
update "$(printf '0%.0s' {1..40})"
fails
unchanged
says 'nothing was changed'

new_server no-stack
update "$no_stack"
fails
unchanged
says 'nothing was changed'

new_server pull
: >"$CASE/fail-pull"
update "$new"
fails
unchanged
says 'nothing was changed'

# A stack that does not turn healthy stays in release: the way back is the snapshot.
for how in fail hang; do
    new_server "up-$how"
    : >"$CASE/$how-up"
    update "$new"
    fails
    says 'restore the snapshot'
    says 'server/aws/README.md'
    [ "$(cat "$data/release")" = "$new" ] || fail "release does not name what was started"
    [ "$(head_of)" = "$new" ] || fail "the checkout is taken back"
    has_not '^systemctl'
done

new_server watch-fails
: >"$CASE/fail-watch"
update "$new"
fails
says 'the watch was not renewed'
! grep -q 'snapshot' "$CASE/out" || fail "a healthy stack is called for a restore"

# A commit from before the watch leaves the watch as it is.
new_server unwatched
update "$unwatched"
succeeds
says 'no watch'
has "$up"
has_not '^systemctl'

# The lock of setup and update.
new_server lock
exec 8>"$root/run/ostoja.lock"
flock 8
limit=2 update "$new"
[ "$status" = 124 ] && [ ! -s "$CASE/log" ] || fail "update does not wait for the lock (status $status)"
exec 8>&-
update "$new"
succeeds

[ "$failed" = 0 ] && echo "test_update.sh: ok"
exit "$failed"
