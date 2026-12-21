# ios-pipeline-starter

A GitHub template for a new iOS game. The sample is **Orbit**, a small full-screen SpriteKit game for iOS 17 and later: drag around a ring to catch sparks, tap to flip direction, and dodge cinders. The rules live in a Swift package with no UI, so they can be unit tested and replaced. XcodeGen generates the project, so pull requests do not carry an `xcodeproj` diff. The bundle id and the Apple team id come from xcconfig and from GitHub configuration, not from Swift source.

| Workflow | When it runs | What it does |
| --- | --- | --- |
| [CI](.github/workflows/ci.yml) | Pull requests and pushes to `main` | Builds and tests on an iOS simulator. No signing secrets. |
| [TestFlight](.github/workflows/testflight.yml) | Tags `v*` and manual dispatch from `main` | Signs with match, archives, and uploads to TestFlight. The `certs` lane creates the certificate and profile. |

Both workflows use GitHub-hosted `macos-26` runners (free for public repositories) and Xcode **26.6**. Ruby is pinned in [`.ruby-version`](.ruby-version) (`3.4.13`). XcodeGen is pinned at `2.49.1`.

## Create a new game from this template

1. On GitHub, choose **Use this template** and create a new repository.
2. Update the app name and the bundle id.
   - Home screen name: `INFOPLIST_KEY_CFBundleDisplayName` in [`project.yml`](project.yml).
   - Bundle id: [`Config/Shared.xcconfig`](Config/Shared.xcconfig), the `BUNDLE_ID` defaults in [`.github/workflows/ci.yml`](.github/workflows/ci.yml) and [`.github/workflows/testflight.yml`](.github/workflows/testflight.yml), [`fastlane/Appfile`](fastlane/Appfile), [`fastlane/Matchfile`](fastlane/Matchfile), and [`scripts/set-secrets.sh`](scripts/set-secrets.sh).
3. Create the App Store Connect app record for that bundle id (step 2 below).
4. Run [`scripts/set-secrets.sh`](scripts/set-secrets.sh).
5. Run the `certs` lane once.
6. Push a `v0.1.0` tag.

```bash
git tag v0.1.0
git push origin v0.1.0
```

The sections below are the same steps with the Apple and GitHub details filled in. Orientation is the two `INFOPLIST_KEY_UISupportedInterfaceOrientations` lines in `project.yml`.

## One-time setup

Do these in order. After step 7, a push of `v0.1.0` uploads the first TestFlight build.

### 1. Apple Developer prerequisites

- An [Apple Developer Program](https://developer.apple.com/programs/) membership.
- The Account Holder or an Admin who can create App Store Connect API keys and manage Certificates, Identifiers & Profiles.
- Your **Team ID**: open [Membership details](https://developer.apple.com/account) and copy the 10-character Team ID. This becomes `APPLE_TEAM_ID`.

You do not need a Mac for the GitHub-hosted builds. You do need one if you prefer to run the `certs` lane locally instead of with a manual workflow dispatch.

### 2. Create the app record in App Store Connect

1. In [Certificates, Identifiers & Profiles](https://developer.apple.com/account/resources/identifiers/list), register an explicit App ID.
   - Bundle ID: `com.eladab.pipelinestarter` (change this everywhere if you are copying the template).
   - Leave extra capabilities off. The app has no entitlements.
2. In [App Store Connect](https://appstoreconnect.apple.com/apps), create a New App.
   - Platform: iOS.
   - Bundle ID: the identifier from the previous step.
   - Name: Orbit, or whatever you will ship.
   - SKU: any unique string, such as `orbit`.

The upload fails if this App Store Connect record does not exist. The `certs` lane can create the Developer portal App ID, but it does not create the App Store Connect app record.

### 3. Create the App Store Connect API key

Use a **Team** key. An individual key cannot call the provisioning API.

1. App Store Connect → **Users and Access** → **Integrations** → **App Store Connect API** → **Team Keys**.
2. The Account Holder must request API access once, if that button is still showing.
3. Generate a key named `game-starter`.
4. Role: **Admin**.

   App Manager can upload a build to TestFlight, which is why that role is often recommended. It cannot create the distribution certificate or the App Store profile. This template's `certs` lane does both, so the key needs **Admin** (access to Certificates, Identifiers & Profiles). You can switch to a separate App Manager key later for uploads only.
5. Download the `.p8` file once. Apple will not offer it again. Store it outside this repository, for example `~/private/AuthKey_XXXXXXXXXX.p8`.
6. Copy the **Key ID** and the **Issuer ID** shown on that page.

### 4. Create the private certificates repository

match stores the distribution certificate and profile, encrypted, in git.

1. Create a **private** repository, for example [`eladab/ios-certificates`](https://github.com/eladab/ios-certificates). An empty repository is fine. Do not make it public.
2. Create a GitHub personal access token that can read and write **only** that repository.
   - Fine-grained PAT: resource owner is the certificates repo owner, repository access is only `ios-certificates`, permission is **Contents: Read and write**.
   - Classic PAT: `repo` scope. Prefer the fine-grained token.
3. The username half of the basic-auth pair is your GitHub username, or the literal `x-access-token` (that works for any PAT).

### 5. Set the GitHub secrets

Run this from a checkout of the **app** repository (`eladab/ios-pipeline-starter`, or your copy). `gh` must already be authenticated (`gh auth login`). The script never prints the values.

```bash
export APPLE_TEAM_ID="YOUR10CHAR"          # Membership details, plain text
export ASC_KEY_ID="YOURKEYID"              # Key ID, plain text
export ASC_ISSUER_ID="YOUR-ISSUER-UUID"    # Issuer ID, plain text
export ASC_KEY_P8_PATH="$HOME/private/AuthKey_XXXXXXXXXX.p8"
export MATCH_PASSWORD="$(openssl rand -base64 32 | tr -d '\n')"
export MATCH_GIT_USERNAME="x-access-token" # or your GitHub username
export MATCH_GIT_TOKEN="github_pat_..."    # token from step 4
export BUNDLE_ID="com.eladab.pipelinestarter"
export MATCH_GIT_URL="https://github.com/eladab/ios-certificates"

# Optional: confirm the files and names without calling GitHub.
scripts/set-secrets.sh --dry-run

scripts/set-secrets.sh
```

Save `MATCH_PASSWORD` in a password manager. match cannot decrypt the certificates repo without it. The script stores it as a secret and does not keep a copy.

Secrets the script sets:

| Secret | How the value is produced |
| --- | --- |
| `APPLE_TEAM_ID` | 10-character Team ID, unchanged. |
| `ASC_KEY_ID` | Key ID, unchanged. |
| `ASC_ISSUER_ID` | Issuer ID, unchanged. |
| `ASC_KEY_P8` | `base64 < "$ASC_KEY_P8_PATH" \| tr -d '\n'` |
| `MATCH_PASSWORD` | `openssl rand -base64 32 \| tr -d '\n'` |
| `MATCH_GIT_BASIC_AUTHORIZATION` | `printf '%s:%s' "$MATCH_GIT_USERNAME" "$MATCH_GIT_TOKEN" \| base64 \| tr -d '\n'` |

Variables the script sets (not secret):

| Variable | Default |
| --- | --- |
| `BUNDLE_ID` | `com.eladab.pipelinestarter` |
| `MATCH_GIT_URL` | `https://github.com/eladab/ios-certificates` |

To set a secret by hand:

```bash
base64 < "$HOME/private/AuthKey_XXXXXXXXXX.p8" | tr -d '\n' | gh secret set ASC_KEY_P8
printf '%s:%s' "$MATCH_GIT_USERNAME" "$MATCH_GIT_TOKEN" | base64 | tr -d '\n' | gh secret set MATCH_GIT_BASIC_AUTHORIZATION
printf '%s' "$APPLE_TEAM_ID" | gh secret set APPLE_TEAM_ID
printf '%s' "$ASC_KEY_ID" | gh secret set ASC_KEY_ID
printf '%s' "$ASC_ISSUER_ID" | gh secret set ASC_ISSUER_ID
printf '%s' "$MATCH_PASSWORD" | gh secret set MATCH_PASSWORD
```

`MATCH_KEYCHAIN_PASSWORD` is not a repository secret. Each signing job generates one, masks it, and deletes the keychain at the end of the lane.

### 6. Run the certs lane once

This creates the Apple Distribution certificate and the App Store provisioning profile, then commits them (encrypted with `MATCH_PASSWORD`) to the private certificates repo. Later TestFlight runs use match in **read-only** mode and will not create new certificates.

From a Mac, in this repository:

```bash
bundle install
bash scripts/install-xcodegen.sh
export PATH="$HOME/.local/bin:$PATH"

export BUNDLE_ID="com.eladab.pipelinestarter"
export MATCH_GIT_URL="https://github.com/eladab/ios-certificates"
export APPLE_TEAM_ID="YOUR10CHAR"
export ASC_KEY_ID="YOURKEYID"
export ASC_ISSUER_ID="YOUR-ISSUER-UUID"
export ASC_KEY_P8="$(base64 < "$HOME/private/AuthKey_XXXXXXXXXX.p8" | tr -d '\n')"
export MATCH_PASSWORD="the passphrase from step 5"
export MATCH_GIT_BASIC_AUTHORIZATION="$(printf '%s:%s' "$MATCH_GIT_USERNAME" "$MATCH_GIT_TOKEN" | base64 | tr -d '\n')"

bundle exec fastlane certs
```

Or, after the secrets exist, from GitHub: **Actions → TestFlight → Run workflow** on `main`, lane `certs`. That job is refused on any branch other than `main`, and it does not run for pull requests.

Confirm the private repo now contains encrypted certificate files. You should not need to run `certs` again unless you revoke the certificate or add a new bundle id.

### 7. Tag v0.1.0 to ship

```bash
git tag v0.1.0
git push origin v0.1.0
```

The tag must point at a commit that is already on `main`. The TestFlight workflow checks that, then:

- sets the marketing version from the tag (`v0.1.0` → `0.1.0`)
- sets the build number from `github.run_number`
- installs the certificate into a temporary keychain
- archives with manual signing
- uploads to TestFlight

The workflow does not wait for Apple to finish processing the build. When processing completes, the build appears under TestFlight for internal testers. `ITSAppUsesNonExemptEncryption` is false, so the export-compliance prompt is skipped.

To ship the same way without a new tag, run the TestFlight workflow on `main` and choose the `beta` lane. Set the marketing version input when it should not stay `0.1.0`.

## Local development

```bash
bundle install
bash scripts/install-xcodegen.sh
export PATH="$HOME/.local/bin:$PATH"
xcodegen generate
open GameStarter.xcodeproj
```

Debug builds are ad-hoc signed so the simulator runs without a team. Orbit is the sample: a SwiftUI HUD over a full-screen `SpriteView`, plus an About sheet that shows the version, build number, and bundle id baked into that build.

Override the simulator when it differs from the CI pin:

```bash
SIMULATOR_DEVICE="iPhone 17" SIMULATOR_OS="26.5" bundle exec fastlane test
```

`scripts/check.sh` runs the checks that do not need a Mac: actionlint, shellcheck, Ruby syntax, `project.yml`, and `swift test` for `GameCore` when a Swift toolchain is installed.

## Replacing the sample game

Orbit is intentionally small. The usual split:

| Piece | Replace it when you want to |
| --- | --- |
| [`Packages/GameCore`](Packages/GameCore) | Change rules, scoring, or the ready / playing / paused / game-over flow. `swift test --package-path Packages/GameCore` covers this without a simulator. |
| [`GameStarter/Scene/GameScene.swift`](GameStarter/Scene/GameScene.swift) | Change drawing, particles, and touch handling. The scene calls `tick(deltaTime:)` and renders the snapshot. |
| [`GameStarter/Features/HUDOverlay.swift`](GameStarter/Features/HUDOverlay.swift) | Change start, pause, score, and restart. |
| [`GameStarter/AppIdentity.swift`](GameStarter/AppIdentity.swift) | Leave this. The About sheet reads the signed build's version, build number, and bundle id. |

`GameCore` does not import SwiftUI, SpriteKit, or UIKit. Haptics are optional and default on; the About sheet can turn them off. The status bar is hidden. To lock orientation, edit the two interface-orientation lines in `project.yml` and regenerate.

Renaming the Xcode target means editing `project.yml` (the `name`, target names, and scheme), the source folder names, `fastlane/Fastfile` (the scheme and the `GameStarter.xcodeproj` paths), `scripts/validate_project_yml.rb`, and the privacy-manifest path in `scripts/check.sh`.

## Security

- CI does not receive signing secrets. Fork pull requests cannot read this repository's secrets, and the CI workflow does not reference them.
- The TestFlight workflow has no `pull_request` or `pull_request_target` trigger. Manual runs are limited to `main`. Tag builds must be commits already on `main`.
- `permissions` are `contents: read` plus `actions: write` on CI (cache and test-result artifacts). The signing workflow is `contents: read` only.
- Actions are pinned to full commit SHAs. Dependabot opens weekly update PRs.
- Secrets are masked. Workflows do not use `set -x` and do not echo secret values. The `.p8`, certificates, profiles, and `Config/Signing.xcconfig` are gitignored.
- match on the `beta` lane is read-only. The token in `MATCH_GIT_BASIC_AUTHORIZATION` should be limited to the private certificates repo.
- Signing uses a temporary keychain created for the job and deleted before the job exits.

## Layout

```text
Config/                         xcconfig; bundle id and team id
Packages/GameCore/              phase, score, and the deterministic loop
GameStarter/                    SpriteKit scene and SwiftUI HUD
GameStarterUITests/             launch, play, pause, restart, and About
fastlane/                       lanes test, beta, and certs
.github/workflows/ci.yml
.github/workflows/testflight.yml
scripts/set-secrets.sh
scripts/install-xcodegen.sh
scripts/check.sh
project.yml                     XcodeGen spec
```

## Changing the Xcode pin

`runs-on` cannot read workflow `env`, so the runner label is written in both places. The first step exits if `MACOS_RUNNER` is not `macos-26`. Change that comparison, `env.MACOS_RUNNER`, and `runs-on` together.

- `env.XCODE_VERSION`, selected with `maxim-lobanov/setup-xcode`
- `SIMULATOR_DEVICE` and `SIMULATOR_OS` in `ci.yml`, using a simulator that image actually has

The current pin is `macos-26` with Xcode `26.6` and an **iPhone 17** simulator on iOS **26.5**.
