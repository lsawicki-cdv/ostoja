#!/usr/bin/env bash
# The wrong start order, as after a reboot of the host; run by run.sh, after 20-sign-in.sh.
set -euo pipefail

. "$(dirname "$TEST_ENV")/owner"

server=$(dc ps -aq supla-server)
cloud=$(dc ps -aq supla-cloud)
db=$(dc ps -aq supla-db)

dc stop supla-server supla-cloud supla-db >/dev/null 2>&1

# docker, because compose would start the dependencies first.
docker start "$server" >/dev/null
docker start "$cloud" >/dev/null
sleep 30
docker start "$db" >/dev/null

end=$((SECONDS + 120))
for service in supla-db supla-cloud supla-server; do
    wait_health healthy $((end - SECONDS)) "$service"
done

credentials=$(jq -nc --arg u "$OWNER_EMAIL" --arg p "$OWNER_PASSWORD" '{username: $u, password: $p}')
status=$(request client-b -H 'Content-Type: application/json' -d "$credentials" -o /dev/null -w '%{http_code}' \
    https://supla.localhost/api/webapp-auth || true)
[ "$status" = 200 ] || { echo "FAIL: after the restart the owner's sign-in answers '$status', not 200" >&2; exit 1; }

# A late database alone only makes the server wait. With one that answers without its tables, it exits at once.
sql() { dc exec -T supla-db sh -c 'mariadb -uroot -p"$MARIADB_ROOT_PASSWORD" supla -e "$1"' sh "$1"; }
dc stop supla-server >/dev/null 2>&1
sql 'RENAME TABLE migration_versions TO migration_versions_held'
since=$(date -u +%Y-%m-%dT%H:%M:%S.%NZ)
docker start "$server" >/dev/null
# At least the first start and as many retries as the image's own file allows in a row.
end=$((SECONDS + 90))
until [ "$(dc logs --no-color --since "$since" supla-server | grep -c 'exited: supla-server ')" -ge 4 ]; do
    [ "$SECONDS" -lt "$end" ] || { echo "FAIL: without its table supla-server did not exit four times" >&2; exit 1; }
    sleep 1
done
sql 'RENAME TABLE migration_versions_held TO migration_versions'
wait_health healthy 60 supla-server
