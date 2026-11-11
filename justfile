# Format, analyze and run the fast test suites.
check:
    dart format --set-exit-if-changed .
    flutter analyze
    cd apps/mobile && dirs=""; for d in test/unit test/widget test/integration; do [ -d "$d" ] && dirs="$dirs $d"; done; flutter test --reporter expanded $dirs
    cd packages/supla_fake_cloud && dart test --reporter expanded
