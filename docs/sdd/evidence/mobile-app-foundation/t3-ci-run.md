# T3 CI run — mobile-app-foundation

Workflow `ci` (`.github/workflows/ci.yml`), run 43102783426 on branch `mobile-app-foundation`, commit `7ac1e6d`,
started 2026-11-11T21:24:33Z, finished 21:26:56Z: completed, success.

| Step | Result |
| --- | --- |
| checkout (`fetch-depth: 0`), Flutter from `.flutter-version`, setup-just, `flutter pub get` | success |
| `just ci` | success — `just check took 22 s`; app tests "+2: All tests passed!", fake-cloud tests "+1: All tests passed!" |
| upload JUnit artifacts | success |
| gitleaks | success — "No leaks detected" |
| Trivy (`fs`, HIGH,CRITICAL, exit-code 1) | success |
