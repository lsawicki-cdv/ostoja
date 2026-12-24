#!/usr/bin/env bash
# Checks new-env.sh in a temporary directory; starts no container.
set -euo pipefail

stack=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# The shell's variables would override the env file under test.
unset SUPLA_HOST_ADDRESS DATABASE_PASSWORD DATABASE_ROOT_PASSWORD APP_SECRET \
    MAILER_DSN SUPLA_MAILER_FROM WEB_SUBNET COMPOSE_FILE COMPOSE_PROJECT_NAME COMPOSE_PROFILES

# The script has to restrict the mode itself.
umask 022

secrets=(DATABASE_PASSWORD DATABASE_ROOT_PASSWORD APP_SECRET)
domain=supla.example.org

failed=0
fail() { echo "FAIL: $*" >&2; failed=1; }

# run ARG...: the script's status; everything it prints is collected.
run() { "$stack/new-env.sh" "$@" >>"$tmp/output" 2>&1; }

# value FILE NAME
value() { sed -n "s/^$2=//p" "$1"; }

mkdir "$tmp/first" "$tmp/second" "$tmp/refused" "$tmp/copy" "$tmp/bin"
first=$tmp/first/env
second=$tmp/second/env

for file in "$first" "$second"; do
    run "$domain" "$file" || { cat "$tmp/output" >&2; fail "new-env.sh failed"; exit 1; }
done

[ "$(stat -c %a "$first")" = 600 ] || fail "mode is $(stat -c %a "$first"), not 600"
[ "$(ls -A "$tmp/first")" = env ] || fail "other files are left beside the settings"
[ "$(value "$first" SUPLA_HOST_ADDRESS)" = "$domain" ] || fail "SUPLA_HOST_ADDRESS is not the domain"
docker compose -f "$stack/compose.yml" --env-file "$first" config --quiet || fail "compose refuses the file"

all=()
for file in "$first" "$second"; do
    for name in "${secrets[@]}"; do
        secret=$(value "$file" "$name")
        [ "${#secret}" -ge 32 ] || fail "$name has fewer than 32 characters"
        ! grep -qF -- "${secret:-missing}" "$tmp/output" || fail "$name is printed"
        all+=("$secret")
    done
done
[ "$(printf '%s\n' "${all[@]}" | sort -u | wc -l)" -eq "${#all[@]}" ] || fail "secrets repeat"

cp "$first" "$tmp/before"
! run "$domain" "$first" || fail "an existing file is not refused"
cmp -s "$tmp/before" "$first" || fail "an existing file is changed"
[ "$(ls -A "$tmp/first")" = env ] || fail "a refusal leaves a file behind"

run supla.localhost "$tmp/refused/env" || fail "supla.localhost is refused"
rm -f "$tmp/refused/env"

for bad in --help - . a..b .example.org example.org. -supla.example.org supla-.example.org \
    "" "https://$domain" "$domain:443" "$domain/path" "supla example.org" "$domain"$'\n'"X=1"; do
    ! run "$bad" "$tmp/refused/env" || fail "domain '$bad' is accepted"
    [ -z "$(ls -A "$tmp/refused")" ] || { fail "domain '$bad' leaves a file"; rm -f "$tmp/refused"/{*,.[!.]*}; }
done

printf '#!/bin/sh\nexit 1\n' > "$tmp/bin/openssl"
chmod +x "$tmp/bin/openssl"
! PATH=$tmp/bin:$PATH run "$domain" "$tmp/refused/env" || fail "a failing openssl is not reported"
[ -z "$(ls -A "$tmp/refused")" ] || fail "a failure leaves a file"

mkdir "$tmp/link"
ln -s "$tmp/nowhere" "$tmp/link/env"
! run "$domain" "$tmp/link/env" || fail "a dangling symlink is not refused"
[ "$(readlink "$tmp/link/env")" = "$tmp/nowhere" ] && [ ! -e "$tmp/nowhere" ] || fail "a dangling symlink is changed"

# No file may grow, so the write fails after the file is created, as on a full disk.
! (trap '' XFSZ; ulimit -f 0; "$stack/new-env.sh" "$domain" "$tmp/refused/env" >/dev/null 2>&1) \
    || fail "a failed write is not reported"
[ -z "$(ls -A "$tmp/refused")" ] || fail "a failed write leaves a file"

# A copy, so that the default path never touches a real .env.
cp "$stack/new-env.sh" "$tmp/copy/"
! "$tmp/copy/new-env.sh" >/dev/null 2>&1 || fail "a missing domain is accepted"
[ "$(ls -A "$tmp/copy")" = new-env.sh ] || fail "a missing domain leaves a file"
"$tmp/copy/new-env.sh" "$domain" >/dev/null || fail "new-env.sh fails without a file argument"
[ -f "$tmp/copy/.env" ] || fail "the default file is not .env beside the script"

[ "$failed" -eq 0 ] && echo "new-env: ok"
exit "$failed"
