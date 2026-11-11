# Format, analyze and run the fast test suites; test_args go to flutter test and dart test.
check *test_args="": lint-ci
    dart format --set-exit-if-changed .
    flutter analyze
    cd apps/mobile && dirs=""; for d in test/unit test/widget test/integration; do [ -d "$d" ] && dirs="$dirs $d"; done; flutter test --reporter expanded {{test_args}} $dirs
    cd packages/supla_fake_cloud && dart test --reporter expanded {{test_args}}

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
    cd apps/mobile && flutter test test/live --run-skipped

# Refresh the fake-cloud fixtures from the real cloud (reads OSTOJA_LIVE_TOKEN).
record-fixtures:
    cd packages/supla_fake_cloud && dart run bin/record.dart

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
    for d in apps/mobile packages/supla_fake_cloud; do
        [ -f "$d/build/test-results/results.json" ] && tojunit --input "$d/build/test-results/results.json" --output "$d/build/test-results/junit.xml"
    done
    exit $status
