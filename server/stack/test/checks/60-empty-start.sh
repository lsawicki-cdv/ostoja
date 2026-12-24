#!/usr/bin/env bash
# A first start as the AWS server's setup makes it: nothing waits for another container; run by run.sh.
set -euo pipefail

dc down --volumes --remove-orphans >/dev/null 2>&1
dc up --no-start >/dev/null 2>&1

# docker, because compose would start the dependencies first.
ids=$(dc ps -aq caddy supla-cloud supla-db supla-server)
start=$SECONDS
# shellcheck disable=SC2086
docker start $ids >/dev/null

for service in supla-db supla-cloud supla-server; do
    wait_health healthy $((start + 600 - SECONDS)) "$service"
done
[ -n "$(dc ps --status running -q caddy)" ] || { echo "FAIL: caddy is not running" >&2; exit 1; }
echo "healthy $((SECONDS - start)) s after the start"
