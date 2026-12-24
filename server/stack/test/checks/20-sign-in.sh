#!/usr/bin/env bash
# Sign-up, sign-in and the lock after three wrong passwords; run by run.sh.
set -euo pipefail

failed=0
fail() { echo "FAIL: $*" >&2; failed=1; }

url=https://supla.localhost

# post CLIENT PATH JSON [CURL_ARG...]: prints the body and, on the last line, the status.
post() {
    local client=$1 path=$2 json=$3
    shift 3
    request "$client" -H 'Content-Type: application/json' -d "$json" -w '\n%{http_code}' "$@" "$url$path" || true
}

# credentials KEY PASSWORD: the owner's sign-in as JSON.
credentials() { jq -nc --arg u "$OWNER_EMAIL" --arg k "$1" --arg p "$2" '{($k): $u, password: $p}'; }

# sign_in CLIENT PASSWORD [CURL_ARG...]: prints the status of a sign-in.
sign_in() {
    local client=$1 password=$2
    shift 2
    post "$client" /api/webapp-auth "$(credentials username "$password")" "$@" | tail -n 1
}

# The later checks sign in with the same account.
owner=$(dirname "$TEST_ENV")/owner
printf 'OWNER_EMAIL=owner@example.test\nOWNER_PASSWORD=%s\n' "$(openssl rand -hex 16)" >"$owner"
. "$owner"

answer=$(post client-b /api/register "$(credentials email "$OWNER_PASSWORD" | jq -c '. + {regulationsAgreed: true}')")
[ "${answer##*$'\n'}" = 423 ] || fail "sign-up answers '${answer##*$'\n'}', not 423"

# As www-data, so that the web server can still write what the command leaves under var/.
dc exec -T -u www-data supla-cloud php bin/console supla:user:create "$OWNER_EMAIL" "$OWNER_PASSWORD" >/dev/null

answer=$(post client-b /api/webapp-auth "$(credentials username "$OWNER_PASSWORD")")
[ "${answer##*$'\n'}" = 200 ] || fail "the new account's sign-in answers '${answer##*$'\n'}', not 200"
body=${answer%$'\n'*}
target=$(jq -r .target_url <<<"$body") || target=
[ "$target" = "$url" ] || fail "target_url is '$target', not $url"

bearer=$(jq -r .access_token <<<"$body") || bearer=
answer=$(post client-b /api/3/oauth-personal-tokens '{"name": "server-test", "scope": "channels_r"}' \
    -H "Authorization: Bearer $bearer")
token=$(jq -r .token <<<"${answer%$'\n'*}") || token=
# The last part is the cloud's address in base64, possibly without its padding.
address=${token##*.}
while [ $((${#address} % 4)) -ne 0 ]; do address+==; done
address=$(base64 -d <<<"$address" 2>/dev/null) || address=
[ "$address" = "$url" ] || fail "a new token (status ${answer##*$'\n'}) names '$address', not $url"

# Supla shows the sign-in page only to a registered OAuth app; -b keeps its cookie over the redirects.
callback=https://example.test/callback
answer=$(post client-b /api/3/oauth-clients \
    "$(jq -nc --arg u "$callback" '{name: "server-test", description: "server-test", redirectUris: [$u]}')" \
    -H "Authorization: Bearer $bearer")
app=$(jq -r .publicId <<<"${answer%$'\n'*}") || app=
headers=$(request client-b -b /dev/null -L -D - -o /dev/null -G "$url/oauth/v2/auth" -d response_type=code \
    --data-urlencode "client_id=$app" --data-urlencode "redirect_uri=$callback") || true
page=$(grep -i '^HTTP/' <<<"$headers" | tail -n 1 | tr -d '\r' || true)
[[ $page == *' 200'* ]] || fail "the sign-in page (app status ${answer##*$'\n'}) answers '$page'"
cookies=$(grep -i '^set-cookie: SUPLA_SESSION=' <<<"$headers" || true)
if [ -z "$cookies" ]; then
    fail "the sign-in page sets no session cookie"
elif grep -qvi '; *secure' <<<"$cookies"; then
    fail "the session cookie is not marked secure"
fi

address_a=$(dc exec -T client-a hostname -i)
address_b=$(dc exec -T client-b hostname -i)

# Supla already answers 429 to the third wrong password.
for attempt in 1 2 3; do status=$(sign_in client-a wrong-password); done
[ "$status" = 429 ] || fail "the third wrong password answers '$status', not 429"
status=$(sign_in client-a "$OWNER_PASSWORD")
[ "$status" = 429 ] || fail "the locked address signs in with '$status', not 429"
status=$(sign_in client-b "$OWNER_PASSWORD")
[ "$status" = 200 ] || fail "the owner at another address gets '$status', not 200"

status=$(sign_in client-a "$OWNER_PASSWORD" -H "X-Forwarded-For: $address_b")
[ "$status" = 429 ] || fail "a made-up X-Forwarded-For unlocks: '$status', not 429"
status=$(sign_in client-b "$OWNER_PASSWORD" -H "X-Forwarded-For: $address_a")
[ "$status" = 200 ] || fail "a made-up X-Forwarded-For locks: '$status', not 200"

exit "$failed"
