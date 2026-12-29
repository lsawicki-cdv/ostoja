# Development setup

How to prepare a Linux machine to build and test Ostoja. Verified on Ubuntu 24.04 x86_64 on 2026-11-11 with the
versions in the table at the end; web UI labels and download pages may have changed since. iOS cannot be built on
Linux and is not covered.

`just ux` drives the app on an emulator; run it before merging and put its result in the pull request. CI does not
run it.

## 1. KVM for the Android emulator

```bash
sudo apt install -y cpu-checker && kvm-ok     # expect "KVM acceleration can be used"
sudo usermod -aG kvm "$USER"                  # log out and back in afterwards
```

## 2. Base packages

```bash
sudo apt install -y curl git unzip xz-utils zip libglu1-mesa openjdk-21-jdk-headless pipx openssl
pipx ensurepath
mkdir -p ~/.local/bin ~/.config
```

The JDK is needed by `sdkmanager`, `avdmanager` and the Gradle build; Java 21 is what was verified.

`openssl` is needed by the tests: the fake cloud's test certificates and the Supla CA asset test.

## 3. PATH for every shell

Put the exports in `~/.profile`, not only in `~/.bashrc`: non-interactive shells (Claude Code, `just` recipes, IDE
tasks) do not read `~/.bashrc`, and the tools then look missing.

```bash
cat >> ~/.profile <<'EOF'
export PATH="$HOME/development/flutter/bin:$PATH"
export ANDROID_HOME="$HOME/Android/Sdk"
export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$HOME/.local/bin:$PATH"
EOF
```

Adjust the Flutter path if you clone it elsewhere in section 4, then log out and back in (or `source ~/.profile`
in the current terminal).

## 4. Flutter SDK

Use a git clone of the stable channel. `.flutter-version` in the repository pins the version CI
uses; check out that tag if your clone differs.

```bash
mkdir -p ~/development && cd ~/development
git clone -b stable --depth 1 https://github.com/flutter/flutter.git
flutter --version        # downloads the Dart SDK on first run
```

## 5. Android SDK without Android Studio

1. Download "Command line tools only" for Linux from <https://developer.android.com/studio#command-line-tools-only>
   and unpack it so that the tools end up in `~/Android/Sdk/cmdline-tools/latest/`:

   ```bash
   mkdir -p ~/Android/Sdk/cmdline-tools
   unzip commandlinetools-linux-*_latest.zip -d ~/Android/Sdk/cmdline-tools
   mv ~/Android/Sdk/cmdline-tools/cmdline-tools ~/Android/Sdk/cmdline-tools/latest
   ```

2. Install the packages. Flutter 3.47 asks for platform 36 and build-tools 28.0.3 in `flutter doctor`; platform 35
   is kept for older plugins.

   ```bash
   sdkmanager "platform-tools" "emulator" \
              "platforms;android-36" "platforms;android-35" \
              "build-tools;36.0.0" "build-tools;28.0.3" \
              "system-images;android-34;google_apis;x86_64"
   flutter config --android-sdk "$ANDROID_HOME"
   flutter doctor --android-licenses      # accept all
   ```

   `sdkmanager` prints a deprecation notice pointing to `android sdk`; it still works.

3. Create the emulator used by the UX tests:

   ```bash
   avdmanager create avd -n ostoja_api34 -k "system-images;android-34;google_apis;x86_64" -d pixel_6
   ```

   For Google APIs images `avdmanager` prints `Error: Could not load devices from …/devices.xml`. The AVD is still
   created; check with `avdmanager list avd`.

## 6. Starting the emulator

```bash
adb start-server                                  # avoids "Unable to connect to adb daemon"
emulator -avd ostoja_api34 -gpu swiftshader &
adb devices                                       # emulator-5554 once booted (about 40 s)
```

GPU modes in emulator 37 (`emulator -help-gpu`) are `auto`, `host`, `software`, `lavapipe`, `swiftshader` and
`swangle`. `swiftshader_indirect` from older guides is rejected with "Selected GPU option 'swiftshader_indirect' is
not valid, switching to 'auto' mode".

On laptops with hybrid graphics (Intel + NVIDIA), `-gpu host` can segfault right after the window opens. Use
`swiftshader` (or `swangle`), or try rendering on the NVIDIA GPU:

```bash
__NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia emulator -avd ostoja_api34 -gpu host &
```

To make the software renderer the AVD default:

```bash
sed -i 's/^hw.gpu.enabled=.*/hw.gpu.enabled=yes/; s/^hw.gpu.mode=.*/hw.gpu.mode=swiftshader/' \
    ~/.android/avd/ostoja_api34.avd/config.ini
```

## 7. Command-line tools

| Tool | Install | Used by |
| --- | --- | --- |
| `just` | release binary from <https://github.com/casey/just/releases> (`x86_64-unknown-linux-musl`), checked against `SHA256SUMS`, into `~/.local/bin` | every check (`just check`, `just ux`, `just live`) |
| gitleaks | release binary from <https://github.com/gitleaks/gitleaks/releases> (`linux_x64`), checked against the release `checksums.txt`, into `~/.local/bin` | pre-commit hook, CI |
| Trivy | release binary from <https://github.com/aquasecurity/trivy/releases> (`Linux-64bit`), checked against the release `checksums.txt`, into `~/.local/bin` | CI dependency scan |
| pre-commit | `pipx install pre-commit` | gitleaks hook (`just setup-hooks`) |
| patrol_cli | `just setup-patrol` (pinned version) | `just ux` |
| librsvg (`rsvg-convert`) | `sudo apt install -y librsvg2-bin` | only `just icons`, when the mark changes |

Ubuntu's `apt` packages of gitleaks and `just` are older; the release binaries avoid that. Example for gitleaks,
pinned to the verified version (the same pattern works for `just` and Trivy with their file names):

```bash
V=8.30.1
cd "$(mktemp -d)"
curl -LO "https://github.com/gitleaks/gitleaks/releases/download/v${V}/gitleaks_${V}_linux_x64.tar.gz"
curl -LO "https://github.com/gitleaks/gitleaks/releases/download/v${V}/gitleaks_${V}_checksums.txt"
grep " gitleaks_${V}_linux_x64.tar.gz" "gitleaks_${V}_checksums.txt" | sha256sum -c -
tar -xzf "gitleaks_${V}_linux_x64.tar.gz" gitleaks && install -m755 gitleaks ~/.local/bin/
```

After cloning the repository, run `just setup-hooks` once. gitleaks blocks commits containing secrets only
after that.

## 8. Supla Cloud token for live tests and fixture recording

Only `just live` and `just record-fixtures` talk to the real cloud; `just check` and `just ux` use the fake cloud and
need no token.

1. In the Supla Cloud web UI open **Security** (shield icon in the top menu) → **Personal access tokens** →
   **Generate new token**.
2. Name it, for example `ostoja-dev`, and tick only:
   - **Channels:** Read, Modification and Action execution (`channels_r`, `channels_rw`, `channels_ea`)
   - **Locations:** Read (`locations_r`)
   - **Scenes:** Read and Action execution
   - **Channel groups:** Read and Action execution
   - **Schedules:** Read and Modification (`schedules_r`, `schedules_rw`)
   - **I/O Devices:** Read (`iodevices_r`)
   - **Client’s Apps:** Read (`clientapps_r`)
   - **Access Identifiers:** Read (`accessids_r`)
   - **Account:** Read (`account_r`)

   Fourteen scopes in all. The live suite only reads scenes, groups and schedules; it never runs a scene, sends a group
   action or turns a schedule on or off. It also reads devices, locations, client apps, access identifiers,
   notifications and the account, with their IP addresses and the e-mail, and prints none of them. An older token, with ten scopes or fewer, must be regenerated; the live
   `token-info` test fails until then.

   Leave everything else unticked, in particular Offline access and MQTT Broker.
3. Copy the token at once; it is shown only once and never expires. Revoke it on the same page when it is no
   longer needed or may have leaked.
4. Pick the **safe channel** the live suite may act on and note its ID from the channel page URL. The live suite
   sends only `STOP` to it, so a roller shutter is fine; never pick heating.
5. Keep both values in a file only you can read, outside the repository, and source it before working:

   ```bash
   install -m 600 /dev/null ~/.config/ostoja.env
   cat > ~/.config/ostoja.env <<'EOF'
   export OSTOJA_LIVE_TOKEN='<token>'
   export OSTOJA_LIVE_SAFE_CHANNEL_ID=<channel id>
   EOF
   source ~/.config/ostoja.env
   ```

   Never commit the token, paste it into issues or chats, or put it in any shell startup file or dotfiles
   repository; anyone who can read your home directory can read this file.

6. Optional: to run the e-mail sign-in and unlock live tests, also add your Supla Cloud e-mail and password to the same
   file (mode 600). Both tests are skipped unless both are set:

   ```bash
   export OSTOJA_LIVE_EMAIL='<e-mail>'
   export OSTOJA_LIVE_PASSWORD='<password>'
   ```

   Each live run signs in five times (three sign-in steps, a cleanup and, fifth, the unlock test). It creates
   `Ostoja · live-test` tokens and deletes them again, the unlock test revokes its own session, and no action is sent.
   The file then holds your account password, so keep it at mode 600. Three wrong passwords lock e-mail sign-in for
   20 minutes. With a wrong `OSTOJA_LIVE_PASSWORD`, one live run now sends enough wrong passwords (three) to lock
   sign-in for 20 minutes.

## 9. Web proxy

A browser cannot call Supla Cloud directly (CORS), so the web build goes through the local proxy in `apps/proxy`
(ADR-0022). It needs only the Dart SDK that Flutter brings.

```bash
just proxy                 # serves apps/mobile/build/web on http://127.0.0.1:8080
```

Build the web app first with `just web` (output in `apps/mobile/build/web`); if that directory does not exist the
proxy stops with "web dir not found". Open `http://127.0.0.1:8080` (or `http://localhost:8080`; any other host name is refused).
For another port or directory run `dart run apps/proxy/bin/proxy.dart --port <p> --web-dir <dir>`. To try the web
build against the fake cloud, start `packages/supla_fake_cloud/bin/serve.dart` and add
`--dev-upstream http://127.0.0.1:<fake port>`; no Supla host is contacted then. `just check` tests the proxy and
`just live` adds one read-only live request through it.

To build, serve and try the web app against the fake cloud in one step, run `just web-fake`: it prints the fake's
token, e-mail and password and the URL to open (`http://127.0.0.1:8080`), and stops the fake and the proxy when you
press Ctrl-C. The web app offers e-mail sign-in and the access-token form ("Sign in with an access token instead"),
but no "Other server"; it keeps the session in the tab and does not use live updates.

`just check-web` runs the web build and then the Chrome tests in `apps/mobile/test/web`, so it needs Chrome (set
`CHROME_EXECUTABLE` if Flutter does not find it; `flutter doctor` shows whether it does). `just ci` runs it too.

## 10. Server stack

Only `just server-check`, `just server-test` and `just server-aws-check` need what this section lists; no other recipe
or test uses Docker or Terraform. The first two check the own Supla server's configuration in
[`server/stack/`](../server/stack/README.md). Install:

- Docker Engine with the compose plugin ([docs.docker.com](https://docs.docker.com/engine/install/)), 2.24 or newer
  (the test's override uses `!reset`), usable without `sudo`;
- `jq` (`sudo apt install -y jq`), besides `openssl` from section 2 and `setsid` from util-linux (part of Ubuntu, not
  of macOS).

```bash
just server-check          # the compose file and the Caddyfile
just server-test           # starts the stack with made-up data, checks it and removes it
```

The first run downloads about 2 GB of images. After that `just server-test` takes about three minutes.

`just server-aws-check` checks [`server/aws/`](../server/aws/README.md) and needs no Docker and no AWS account. It needs
Terraform 1.16 ([install](https://developer.hashicorp.com/terraform/install)), Python 3, git and `systemd-analyze`
(part of Ubuntu). Its first run downloads Terraform's AWS provider.

```bash
just server-aws-check
```

Only the work on a real server needs the AWS CLI and a sign-in, as that README says.

## 11. Verify

```bash
groups | grep -qw kvm && echo "kvm ok"
java -version
flutter doctor            # Flutter and Android toolchain must be ✓
just --version; pre-commit --version; gitleaks version; trivy --version
adb devices               # with the emulator running
```

Versions verified on 2026-11-11:

| Component | Version |
| --- | --- |
| Flutter / Dart | 3.47.9 / 3.13.7 |
| OpenJDK | 21 |
| Android SDK command-line tools | 22.0 |
| Android emulator | 37.2.13 |
| Android platforms / build-tools | 36, 35 / 36.0.0, 28.0.3 |
| System image | android-34 google_apis x86_64 |
| just | 1.59.0 |
| gitleaks | 8.30.1 |
| Trivy | 0.76.2 |
| pre-commit | 4.7.0 |
