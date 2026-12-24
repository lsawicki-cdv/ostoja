#!/usr/bin/env bash
# Starts the stack with made-up data, runs checks/*.sh in order and removes it again.
set -euo pipefail

test_dir=$(cd "$(dirname "$0")" && pwd)

# The shell's variables would override the env file written below.
unset SUPLA_HOST_ADDRESS DATABASE_PASSWORD DATABASE_ROOT_PASSWORD APP_SECRET \
    MAILER_DSN SUPLA_MAILER_FROM WEB_SUBNET COMPOSE_FILE COMPOSE_PROJECT_NAME COMPOSE_PROFILES

"$test_dir/config.sh"
"$test_dir/new-env.sh"

tmp=$(mktemp -d)
export TEST_DIR=$test_dir TEST_ENV=$tmp/env

# dc, request and wait_health are shared with the checks.
dc() {
    docker compose -p ostoja-server-test -f "$TEST_DIR/../compose.yml" -f "$TEST_DIR/compose.test.yml" \
        --env-file "$TEST_ENV" "$@"
}

# request CLIENT CURL_ARG...: curl in client-a or client-b, trusting only Caddy's local authority.
request() {
    local client=$1
    shift
    # curl takes a .localhost name as itself, hence --resolve.
    dc exec -T "$client" sh -c 'ip=$(getent hosts caddy); ip=${ip%% *}
        exec curl -sS --max-time 30 --capath /dev/null \
            --cacert /caddy-data/caddy/pki/authorities/local/root.crt \
            --resolve "supla.localhost:443:$ip" --resolve "supla.localhost:80:$ip" "$@"' curl "$@"
}

# wait_health STATUS SECONDS SERVICE: waits until the service's container reports the health status.
wait_health() {
    local end=$((SECONDS + $2))
    until [ "$(docker inspect -f '{{.State.Health.Status}}' "$(dc ps -aq "$3")")" = "$1" ]; do
        [ "$SECONDS" -lt "$end" ] || { echo "$3 is not $1" >&2; return 1; }
        sleep 1
    done
}
export -f dc request wait_health

down() { dc down --volumes --remove-orphans >"$tmp/down" 2>&1 || { cat "$tmp/down" >&2; return 1; }; }

cleanup() {
    local status=$?
    # A second Ctrl-C must not leave the stack behind.
    trap '' INT TERM
    if [ -f "$TEST_ENV" ] && ! down; then status=1; fi
    rm -rf "$tmp"
    exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

"$test_dir/../new-env.sh" supla.localhost "$TEST_ENV" >/dev/null
cat >>"$TEST_ENV" <<SETTINGS
MAILER_DSN=smtp://mailpit:1025
SUPLA_MAILER_FROM=supla@example.test
WEB_SUBNET=10.231.41.0/24
SETTINGS

failure() {
    dc logs --no-color --tail 200 >&2 || true
    echo "FAIL: $1" >&2
    exit 1
}

# Leftovers of a killed run would spoil the cold start.
down
dc up --wait --wait-timeout 300 >"$tmp/up" 2>&1 || { cat "$tmp/up" >&2; failure "start"; }

for check in "$test_dir"/checks/*.sh; do
    name=$(basename "$check" .sh)
    bash "$check" || failure "$name"
    echo "$name: ok"
done
