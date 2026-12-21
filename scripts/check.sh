#!/usr/bin/env bash
# Local checks that do not need macOS or Apple credentials.

set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${root}"

printf 'Checking shell scripts\n'
bash -n scripts/set-secrets.sh
bash -n scripts/install-xcodegen.sh
bash -n scripts/check.sh

if command -v shellcheck >/dev/null 2>&1; then
  shellcheck scripts/set-secrets.sh scripts/install-xcodegen.sh scripts/check.sh
else
  printf 'shellcheck not installed; skipped\n'
fi

printf 'Checking workflow syntax\n'
if command -v actionlint >/dev/null 2>&1; then
  actionlint
else
  printf 'actionlint not installed; skipped\n'
fi

python3 -m py_compile scripts/generate-app-icon.py
python3 - <<'PY'
import plistlib
from pathlib import Path
plistlib.loads(Path("GameStarter/PrivacyInfo.xcprivacy").read_bytes())
print("Privacy manifest parses")
PY

if command -v ruby >/dev/null 2>&1; then
  ruby -c fastlane/Fastfile
  ruby -c fastlane/Appfile
  ruby -c fastlane/Matchfile
  ruby scripts/validate_project_yml.rb
else
  printf 'ruby not installed; skipped Fastfile and project.yml checks\n'
fi

printf 'Checking secret handling\n'
if grep -R -n -E "^[[:space:]]*pull_request_target:" .github/workflows; then
  printf 'pull_request_target is not allowed\n' >&2
  exit 1
fi
if grep -R -n -E "set -x|echo .*secrets\\." .github/workflows; then
  printf 'workflow would trace or echo secrets\n' >&2
  exit 1
fi

uses_lines="$(grep -R -n -E "^[[:space:]]*uses:" .github/workflows || true)"
if [[ -z "${uses_lines}" ]]; then
  printf 'no actions found\n' >&2
  exit 1
fi
unpinned="$(printf '%s\n' "${uses_lines}" | grep -v -E "@[0-9a-f]{40}" || true)"
if [[ -n "${unpinned}" ]]; then
  printf 'an action is not pinned to a full SHA:\n%s\n' "${unpinned}" >&2
  exit 1
fi

if grep -R -n "com.eladab.pipelinestarter" --include '*.swift' .; then
  printf 'Swift sources must not hardcode the bundle id\n' >&2
  exit 1
fi

if grep -R -n -E "DEVELOPMENT_TEAM" --include '*.swift' .; then
  printf 'Swift sources must not hardcode a development team\n' >&2
  exit 1
fi

if grep -R -n -E "^import (SpriteKit|SwiftUI|UIKit)$" Packages/GameCore/Sources; then
  printf 'GameCore must stay free of UI frameworks\n' >&2
  exit 1
fi

if command -v swift >/dev/null 2>&1; then
  printf 'Running Swift package tests\n'
  swift test --package-path Packages/GameCore
else
  printf 'swift not installed; skipped package tests\n'
fi

printf 'Checks completed\n'
