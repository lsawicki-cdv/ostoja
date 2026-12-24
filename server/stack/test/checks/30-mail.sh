#!/usr/bin/env bash
# Mail sent in the web request and through the queue and cron; run by run.sh, after 20-sign-in.sh.
set -euo pipefail

failed=0
fail() { echo "FAIL: $*" >&2; failed=1; }

url=https://supla.localhost
. "$(dirname "$TEST_ENV")/owner"

# send METHOD PATH JSON: prints the status.
send() {
    request client-b -X "$1" -H 'Content-Type: application/json' -d "$3" -o /dev/null -w '%{http_code}' "$url$2" || true
}

# Mailpit is reachable from the data network only.
mailpit() { dc exec -T supla-cloud curl -sS --max-time 10 "http://mailpit:8025/api/v1/$1"; }

# expect_mail PATH SECONDS: waits for a mail to the owner with a link under PATH and checks its sender.
# Mails are picked by their link: the earlier checks may have queued others.
expect_mail() {
    local link=$url/$1/ end=$((SECONDS + $2)) id message sender
    while :; do
        for id in $(mailpit messages |
            jq -r --arg to "$OWNER_EMAIL" '.messages[] | select(any(.To[]; .Address == $to)) | .ID'); do
            message=$(mailpit "message/$id")
            if jq -e --arg link "$link" '[.Text, .HTML] | any(contains($link))' <<<"$message" >/dev/null; then
                sender=$(jq -r .From.Address <<<"$message")
                [ "$sender" = supla@example.test ] || fail "the mail with $link comes from '$sender'"
                return
            fi
        done
        [ "$SECONDS" -lt "$end" ] || break
        sleep 2
    done
    fail "no mail with a link to $link within $2 s"
}

status=$(send POST /api/forgotten-password "$(jq -nc --arg e "$OWNER_EMAIL" '{email: $e}')")
[ "$status" = 200 ] || fail "the password reset answers '$status', not 200"
expect_mail reset-password 10

# The deletion is never confirmed.
status=$(send PUT /api/account-deletion \
    "$(jq -nc --arg u "$OWNER_EMAIL" --arg p "$OWNER_PASSWORD" '{username: $u, password: $p}')")
[ "$status" = 204 ] || fail "the account deletion request answers '$status', not 204"
expect_mail account-deletion 90

exit "$failed"
