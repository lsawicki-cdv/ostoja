# Format, analyze and run the fast test suites; test_args go to flutter test and dart test.
check *test_args="": lint-ci
    git ls-files -z '*.dart' | xargs -0 -r dart format --set-exit-if-changed
    flutter analyze
    cd apps/mobile && dirs=""; for d in test/unit test/widget test/integration test/goldens; do [ -d "$d" ] && dirs="$dirs $d"; done; TZ=Europe/Warsaw flutter test --reporter expanded {{test_args}} $dirs
    cd packages/supla_fake_cloud && dart test --reporter expanded {{test_args}}
    cd apps/proxy && dart test --reporter expanded {{test_args}}

# Build the web app (CanvasKit bundled, one origin).
web:
    cd apps/mobile && flutter build web -t lib/main_web.dart --no-web-resources-cdn --release

# Build the web app, then run its Chrome tests; test_args go to flutter test.
check-web *test_args="": web
    cd apps/mobile && flutter test --platform chrome --reporter expanded {{test_args}} test/web

# Run the local proxy for the web build, serving apps/mobile/build/web.
proxy:
    dart run apps/proxy/bin/proxy.dart --web-dir apps/mobile/build/web

# Regenerate the golden images (commit them with the code that changed them).
goldens:
    cd apps/mobile && TZ=Europe/Warsaw flutter test --update-goldens test/goldens

# Check the server stack's compose file (with the example settings) and Caddyfile.
server-check:
    #!/usr/bin/env bash
    set -euo pipefail
    cd server/stack
    . test/unset-settings.sh
    docker compose --env-file .env.example config --quiet
    image=$(docker compose --env-file .env.example config --images caddy)
    docker run --rm --network none --env-file .env.example -v "$PWD/Caddyfile:/etc/caddy/Caddyfile:ro" \
        "$image" caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile

# Start the server stack with made-up data, check it and remove it (about three minutes).
server-test:
    server/stack/test/run.sh

# Check the AWS configuration and host programs without an AWS account: format, validate, tests and the source.
server-aws-check:
    #!/usr/bin/env bash
    set -euo pipefail
    for v in $(compgen -e); do case $v in AWS_*|TF_VAR_*) unset "$v" ;; esac; done
    # Its own data directory: a real setup's .terraform/ is never touched.
    export TF_DATA_DIR=.terraform-check
    cd server/aws
    terraform fmt -check -recursive
    # state/ is a configuration of its own, for the bucket of the state.
    for dir in . state; do
        terraform -chdir="$dir" init -backend=false -lockfile=readonly -input=false
        terraform -chdir="$dir" validate
        terraform -chdir="$dir" test
    done
    (cd host && python3 -m unittest)
    host/test_setup.sh
    host/test_update.sh
    tests/source.sh

# Fail when a workflow action is not pinned to a 40-character commit SHA.
lint-ci:
    #!/usr/bin/env bash
    set -euo pipefail
    bad=$(grep -nE '^\s*-?\s*uses:' .github/workflows/*.yml | grep -vE 'uses:\s*\./' | grep -vE 'uses:\s*[^@[:space:]]+@[0-9a-f]{40}(\s|$)' || true)
    if [ -n "$bad" ]; then echo "Actions not pinned to a commit SHA:"; echo "$bad"; exit 1; fi

# Run the live contract tests against the real cloud (sends only STOP to the safe roller shutter).
live:
    #!/usr/bin/env bash
    set -euo pipefail
    if [ -z "${OSTOJA_LIVE_TOKEN:-}" ]; then echo "OSTOJA_LIVE_TOKEN is not set; see docs/development-setup.md section 8." >&2; exit 1; fi
    (cd apps/mobile && flutter test test/live --run-skipped)
    (cd apps/proxy && dart test test/live --run-skipped)

# Refresh the fake-cloud fixtures from the real cloud (reads OSTOJA_LIVE_TOKEN).
record-fixtures:
    cd packages/supla_fake_cloud && dart run bin/record.dart

# Pinned patrol_cli; CI (.github/workflows/ux.yml) calls `just setup-patrol`.
patrol_cli_version := "4.9.0"

# Install the pinned patrol_cli.
setup-patrol:
    dart pub global activate patrol_cli {{patrol_cli_version}}

# Run the Patrol UX suite against the fake cloud. Needs a running emulator or device
# (and `just setup-patrol`); the fake cloud is started on a free port and always stopped.
ux:
    #!/usr/bin/env bash
    set -euo pipefail
    export PATH="$PATH:$HOME/.pub-cache/bin"
    port=$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')
    log=$(mktemp)
    pid=""
    root=$PWD
    trap '[ -n "$pid" ] && { kill "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; } || true; rm -f "$log" "$root/apps/mobile/patrol_test/test_bundle.dart"' EXIT
    dart run packages/supla_fake_cloud/bin/serve.dart --port "$port" --advertise-url "http://10.0.2.2:$port" > "$log" &
    pid=$!
    for _ in $(seq 60); do grep -q '^listening:' "$log" && break; sleep 0.5; done
    token=$(sed -n 's/^token: //p' "$log")
    [ -n "$token" ] || { echo "fake cloud did not start" >&2; cat "$log" >&2; exit 1; }
    email=$(sed -n 's/^email: //p' "$log")
    password=$(sed -n 's/^password: //p' "$log")
    [ -n "$email" ] && [ -n "$password" ] || { echo "fake cloud printed no e-mail and password" >&2; exit 1; }
    device=${ANDROID_SERIAL:-$(adb devices | awk '$2 == "device" {print $1; exit}')}
    [ -n "$device" ] || { echo "no running emulator or device (adb devices)" >&2; exit 1; }
    cd apps/mobile
    patrol test --device "$device" </dev/null \
        --dart-define=FAKE_CLOUD_TOKEN="$token" \
        --dart-define=FAKE_CLOUD_EMAIL="$email" \
        --dart-define=FAKE_CLOUD_PASSWORD="$password" \
        --dart-define=FAKE_CLOUD_CONTROL_URL="http://10.0.2.2:$port"

# Build the web app and run it through the proxy against the fake cloud (fake token, e-mail and
# password are printed); runs until Ctrl-C, then stops both.
web-fake: web
    #!/usr/bin/env bash
    set -euo pipefail
    port=$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')
    fake_log=$(mktemp)
    proxy_log=$(mktemp)
    fake_pid=""
    proxy_pid=""
    trap 'for p in $proxy_pid $fake_pid; do [ -n "$p" ] && { kill "$p" 2>/dev/null; wait "$p" 2>/dev/null; } || true; done; rm -f "$fake_log" "$proxy_log"' EXIT
    trap 'exit 0' INT TERM
    dart run packages/supla_fake_cloud/bin/serve.dart --port "$port" --advertise-url https://fake.supla.org > "$fake_log" &
    fake_pid=$!
    for _ in $(seq 60); do grep -q '^listening:' "$fake_log" && break; sleep 0.5; done
    token=$(sed -n 's/^token: //p' "$fake_log")
    email=$(sed -n 's/^email: //p' "$fake_log")
    password=$(sed -n 's/^password: //p' "$fake_log")
    [ -n "$token" ] && [ -n "$email" ] && [ -n "$password" ] || { echo "fake cloud did not start" >&2; cat "$fake_log" >&2; exit 1; }
    dart run apps/proxy/bin/proxy.dart --port 8080 --web-dir apps/mobile/build/web --dev-upstream "http://127.0.0.1:$port" > "$proxy_log" &
    proxy_pid=$!
    for _ in $(seq 60); do grep -q '^listening:' "$proxy_log" && break; sleep 0.5; done
    grep -q '^listening:' "$proxy_log" || { echo "proxy did not start" >&2; cat "$proxy_log" >&2; exit 1; }
    echo "token: $token"
    echo "email: $email"
    echo "password: $password"
    echo "open: http://127.0.0.1:8080"
    wait "$proxy_pid"

# Install the gitleaks pre-commit hook.
setup-hooks:
    pre-commit install

# CI entry: check with JSON reports per package, converted to JUnit.
ci:
    #!/usr/bin/env bash
    set -euo pipefail
    dart pub global activate junitreport 2.0.2
    export PATH="$PATH:$HOME/.pub-cache/bin"
    start=$(date +%s)
    status=0
    just check --file-reporter json:build/test-results/results.json || status=$?
    echo "just check took $(( $(date +%s) - start )) s"
    just check-web --file-reporter json:build/test-results/results-web.json || { s=$?; [ "$status" -ne 0 ] || status=$s; }
    for d in apps/mobile packages/supla_fake_cloud apps/proxy; do
        [ -f "$d/build/test-results/results.json" ] && tojunit --input "$d/build/test-results/results.json" --output "$d/build/test-results/junit.xml"
    done
    [ -f apps/mobile/build/test-results/results-web.json ] && tojunit --input apps/mobile/build/test-results/results-web.json --output apps/mobile/build/test-results/junit-web.xml
    exit $status

# Make the app's and the web's pictures from apps/mobile/branding/mark.svg (needs rsvg-convert).
icons:
    apps/mobile/branding/icons.sh
