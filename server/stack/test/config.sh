#!/usr/bin/env bash
# Checks the resolved compose configuration; starts no container.
set -euo pipefail

stack=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

. "$stack/test/unset-settings.sh"

required=(SUPLA_HOST_ADDRESS=supla.example.org DATABASE_PASSWORD=db-marker
    DATABASE_ROOT_PASSWORD=root-marker APP_SECRET=secret-marker)
mail=(MAILER_DSN=smtp://mail-marker@mail.example.org SUPLA_MAILER_FROM=from-marker@example.org)

failed=0
fail() { echo "FAIL: $*" >&2; failed=1; }

# resolve NAME=value...: the configuration as JSON, for exactly these settings.
resolve() {
    printf '%s\n' "$@" > "$tmp/env"
    docker compose -f "$stack/compose.yml" --env-file "$tmp/env" config --format json
}

# expect MESSAGE FILTER: the jq filter must hold for $config.
expect() { jq -e "$2" <<<"$config" >/dev/null || fail "$1"; }

config=$(resolve "${required[@]}" "${mail[@]}")

expect "published ports are not exactly caddy 80 and 443, supla-server 2016" '
    [.services | to_entries[] | .key as $s | .value.ports[]? | "\($s) \(.published):\(.target)/\(.protocol)"] | sort
    == ["caddy 443:443/tcp", "caddy 80:80/tcp", "supla-server 2016:2016/tcp"]'
expect "a service uses another network mode" '[.services[] | has("network_mode")] | any | not'

expect "an image lacks a full version or a digest" '
    (.services | length == 4) and
    all(.services[]; .image | test("^[^@]+:[0-9]+(\\.[0-9]+)+@sha256:[0-9a-f]{64}$"))'

expect "the cloud has sign-up on" \
    '.services["supla-cloud"].environment.SUPLA_ACCOUNTS_REGISTRATION_ENABLED == "false"'
expect "DATABASE_VERSION does not match the database image" '
    .services["supla-cloud"].environment.DATABASE_VERSION
    == "mariadb-" + (.services["supla-db"].image | capture(":(?<v>[^@]+)@").v)'
expect "the cloud has SUPLA_PROTOCOL or SUPLA_URL" \
    '.services["supla-cloud"].environment | has("SUPLA_PROTOCOL") or has("SUPLA_URL") | not'

# holders MARKER: the services whose definition contains the value.
holders() { jq -r --arg m "$1" '[.services | to_entries[] | select(.value | tostring | contains($m)) | .key] | sort | join(" ")' <<<"$config"; }
[ "$(holders mail-marker)" = supla-cloud ] || fail "MAILER_DSN reaches: $(holders mail-marker)"
[ "$(holders from-marker)" = supla-cloud ] || fail "SUPLA_MAILER_FROM reaches: $(holders from-marker)"
[ "$(holders root-marker)" = supla-db ] || fail "the root password reaches: $(holders root-marker)"

expect "named volumes differ from the plan" '
    [.services | to_entries[] | .key as $s | .value.volumes[]? | select(.type == "volume")
        | "\($s) \(.source) \(.target)"] | sort
    == ([
        "caddy caddy-data /data",
        "supla-cloud cloud-files /var/www/cloud/var/local",
        "supla-cloud cloud-logs /var/www/cloud/var/log",
        "supla-cloud supla-socket /var/run/supla",
        "supla-db db-data /var/lib/mysql",
        "supla-server server-cert /etc/supla-server/ssl",
        "supla-server supla-socket /var/run/supla"
    ] | sort)'

expect "a service has no log limit" \
    'all(.services[]; .logging.options | .["max-size"] == "10m" and .["max-file"] == "3")'
expect "a service does not restart unless stopped" 'all(.services[]; .restart == "unless-stopped")'
expect "a service has no health check" '
    all(.services | to_entries[] | select(.key != "caddy"); .value.healthcheck.test | length > 0)'

for setting in "${required[@]}"; do
    name=${setting%%=*}
    rest=()
    for other in "${required[@]}"; do [ "$other" = "$setting" ] || rest+=("$other"); done
    if resolve "${rest[@]}" >/dev/null 2>"$tmp/err"; then
        fail "compose starts without $name"
    elif ! grep -q "$name" "$tmp/err"; then
        fail "compose does not name the missing $name: $(cat "$tmp/err")"
    fi
done

# Compose before January 2026 cannot require the sender only with a mail service, so it may be left out.
if config=$(resolve "${required[@]}" "${mail[0]}" 2>"$tmp/err"); then
    expect "with a mail service and no sender, the sender is not supla@<domain>" \
        '.services["supla-cloud"].environment.SUPLA_MAILER_FROM == "supla@supla.example.org"'
else
    fail "compose does not start with MAILER_DSN and no SUPLA_MAILER_FROM: $(cat "$tmp/err")"
fi

config=$(resolve "${required[@]}")
expect "without mail settings MAILER_DSN is not null://null" \
    '.services["supla-cloud"].environment.MAILER_DSN == "null://null"'
# Supla fails a password reset with 500 on an empty sender, also when nothing is sent.
expect "without mail settings the sender is not supla@<domain>" \
    '.services["supla-cloud"].environment.SUPLA_MAILER_FROM == "supla@supla.example.org"'

git -C "$stack" check-ignore -q .env || fail "server/stack/.env is not ignored by git"

[ "$failed" -eq 0 ] && echo "config: ok"
exit "$failed"
