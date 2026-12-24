#!/usr/bin/env bash
# Cold start, https, the redirect and the test's isolation; run by run.sh.
set -euo pipefail

failed=0
fail() { echo "FAIL: $*" >&2; failed=1; }

for service in supla-db supla-cloud supla-server; do
    wait_health healthy 0 "$service" || failed=1
done
[ -n "$(dc ps --status running -q caddy)" ] || fail "caddy is not running"

# Caddy may still be making its certificate.
status=$(request client-a --retry 10 --retry-delay 1 --retry-all-errors -o /dev/null -w '%{http_code}' \
    https://supla.localhost/) || true
[ "$status" = 200 ] || fail "https answers '$status', not 200"
# The front page loads without the https flag; the API redirects to itself.
status=$(request client-a -o /dev/null -w '%{http_code}' https://supla.localhost/api/server-info) || true
[ "$status" = 200 ] || fail "the API over https answers '$status', not 200"
redirect=$(request client-a -o /dev/null -w '%{http_code} %{redirect_url}' http://supla.localhost/) || true
[ "$redirect" = "308 https://supla.localhost/" ] || fail "http answers '$redirect', not a redirect to https"

images=$(dc config --images)
unpinned=$(grep -vE '@sha256:[0-9a-f]{64}$' <<<"$images" || true)
[ -z "$unpinned" ] || fail "images without a digest: $unpinned"

mapfile -t containers < <(docker ps -aq --filter label=com.docker.compose.project=ostoja-server-test)
published=$(docker inspect -f '{{range $port, $_ := .HostConfig.PortBindings}}{{$.Name}} {{$port}} {{end}}' \
    "${containers[@]}")
[ -z "${published//[[:space:]]/}" ] || fail "published ports: $published"

networks=$(docker inspect -f '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' \
    "${containers[@]}" | sort -u | sed '/^$/d')
for network in $networks; do
    [ "$(docker network inspect -f '{{.Internal}}' "$network")" = true ] || fail "network $network is not internal"
done

exit "$failed"
