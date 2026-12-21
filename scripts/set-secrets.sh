#!/usr/bin/env bash
# Set the GitHub Actions secrets and variables this pipeline reads.
# Values are passed to `gh secret set` on stdin and are never printed.
#
# Required environment:
#   APPLE_TEAM_ID          10-character Apple Team ID
#   ASC_KEY_ID             App Store Connect API key id
#   ASC_ISSUER_ID          App Store Connect issuer id
#   ASC_KEY_P8_PATH        Path to the downloaded AuthKey_XXXXXXXXXX.p8 (outside this repo)
#   MATCH_PASSWORD         Passphrase that encrypts the match repository
#   MATCH_GIT_USERNAME     GitHub username, or x-access-token
#   MATCH_GIT_TOKEN        PAT that can read and write the private certificates repo
#
# Optional environment:
#   BUNDLE_ID              Default: com.eladab.pipelinestarter (stored as a variable)
#   MATCH_GIT_URL          Default: https://github.com/eladab/ios-certificates (stored as a variable)
#
# Usage:
#   scripts/set-secrets.sh --dry-run
#   scripts/set-secrets.sh
#   scripts/set-secrets.sh --repo owner/ios-pipeline-starter

set -euo pipefail

usage() {
  cat <<'EOF'
Usage: scripts/set-secrets.sh [--dry-run] [--repo owner/name]

Reads secrets from the environment and from ASC_KEY_P8_PATH.
Does not print secret values. Run --help for the variable list in the script header.
EOF
}

dry_run=0
repo=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run)
      dry_run=1
      ;;
    --repo)
      shift
      if [[ $# -lt 1 ]]; then
        printf 'Missing value for --repo\n' >&2
        exit 1
      fi
      repo="$1"
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      printf 'Unknown argument: %s\n' "$1" >&2
      usage >&2
      exit 1
      ;;
  esac
  shift
done

require_env() {
  local name="$1"
  if [[ -z "${!name:-}" ]]; then
    printf 'Missing environment variable: %s\n' "${name}" >&2
    exit 1
  fi
}

require_env APPLE_TEAM_ID
require_env ASC_KEY_ID
require_env ASC_ISSUER_ID
require_env MATCH_PASSWORD
require_env MATCH_GIT_USERNAME
require_env MATCH_GIT_TOKEN

if [[ ! "${APPLE_TEAM_ID}" =~ ^[A-Z0-9]{10}$ ]]; then
  printf 'APPLE_TEAM_ID must be a 10-character Apple Team ID\n' >&2
  exit 1
fi

if [[ ! "${ASC_KEY_ID}" =~ ^[A-Za-z0-9]{8,32}$ ]]; then
  printf 'ASC_KEY_ID does not look like an App Store Connect key id\n' >&2
  exit 1
fi

if [[ ! "${ASC_ISSUER_ID}" =~ ^[0-9a-fA-F-]{32,36}$ ]]; then
  printf 'ASC_ISSUER_ID does not look like a UUID\n' >&2
  exit 1
fi

case "${MATCH_GIT_USERNAME}" in
  *:*|*$'\n'*|*" "*)
    printf 'MATCH_GIT_USERNAME must not contain a colon, space, or newline\n' >&2
    exit 1
    ;;
esac

case "${MATCH_GIT_TOKEN}" in
  *$'\n'*)
    printf 'MATCH_GIT_TOKEN must not contain a newline\n' >&2
    exit 1
    ;;
esac

case "${MATCH_PASSWORD}" in
  *$'\n'*)
    printf 'MATCH_PASSWORD must not contain a newline\n' >&2
    exit 1
    ;;
esac

p8_path="${ASC_KEY_P8_PATH:-}"
if [[ -z "${p8_path}" || ! -f "${p8_path}" ]]; then
  printf 'Set ASC_KEY_P8_PATH to the downloaded AuthKey .p8 file\n' >&2
  exit 1
fi

header="$(head -n 1 "${p8_path}" || true)"
case "${header}" in
  *"PRIVATE KEY"*) ;;
  *)
    printf 'ASC_KEY_P8_PATH does not look like a .p8 PEM file\n' >&2
    exit 1
    ;;
esac

repo_root="$(git rev-parse --show-toplevel 2>/dev/null || true)"
resolved="$(cd "$(dirname "${p8_path}")" && pwd)/$(basename "${p8_path}")"
if [[ -n "${repo_root}" ]]; then
  case "${resolved}" in
    "${repo_root}"/*)
      printf 'Refusing to read a .p8 from inside the git checkout\n' >&2
      exit 1
      ;;
  esac
fi

bundle_id="${BUNDLE_ID:-com.eladab.pipelinestarter}"
match_url="${MATCH_GIT_URL:-https://github.com/eladab/ios-certificates}"

if [[ ! "${bundle_id}" =~ ^[A-Za-z][A-Za-z0-9]*(\.[A-Za-z][A-Za-z0-9-]*)+$ ]]; then
  printf 'BUNDLE_ID is not a reverse-DNS identifier\n' >&2
  exit 1
fi

if [[ ! "${match_url}" =~ ^https://github\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+(\.git)?$ ]]; then
  printf 'MATCH_GIT_URL must be an https://github.com repository URL\n' >&2
  exit 1
fi

if [[ -z "${repo}" ]]; then
  if [[ "${dry_run}" -eq 1 ]]; then
    repo="${GITHUB_REPOSITORY:-owner/name}"
  else
    repo="$(gh repo view --json nameWithOwner --jq .nameWithOwner)"
  fi
fi

if [[ ! "${repo}" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]]; then
  printf 'Repository must look like owner/name\n' >&2
  exit 1
fi

set_secret() {
  local name="$1"
  if [[ "${dry_run}" -eq 1 ]]; then
    printf 'dry-run: would set secret %s\n' "${name}"
    cat >/dev/null
    return
  fi
  gh secret set "${name}" --repo "${repo}"
}

printf '%s' "${APPLE_TEAM_ID}" | set_secret APPLE_TEAM_ID
printf '%s' "${ASC_KEY_ID}" | set_secret ASC_KEY_ID
printf '%s' "${ASC_ISSUER_ID}" | set_secret ASC_ISSUER_ID
printf '%s' "${MATCH_PASSWORD}" | set_secret MATCH_PASSWORD

# base64 of the .p8, one line, no trailing newline.
base64 < "${p8_path}" | tr -d '\n' | set_secret ASC_KEY_P8

auth="$(printf '%s:%s' "${MATCH_GIT_USERNAME}" "${MATCH_GIT_TOKEN}" | base64 | tr -d '\n')"
printf '%s' "${auth}" | set_secret MATCH_GIT_BASIC_AUTHORIZATION
unset auth

if [[ "${dry_run}" -eq 1 ]]; then
  printf 'dry-run: would set variable BUNDLE_ID\n'
  printf 'dry-run: would set variable MATCH_GIT_URL\n'
else
  gh variable set BUNDLE_ID --repo "${repo}" --body "${bundle_id}"
  gh variable set MATCH_GIT_URL --repo "${repo}" --body "${match_url}"
fi

unset APPLE_TEAM_ID ASC_KEY_ID ASC_ISSUER_ID MATCH_PASSWORD MATCH_GIT_TOKEN MATCH_GIT_USERNAME

if [[ "${dry_run}" -eq 1 ]]; then
  printf 'Dry run complete for %s. No values were sent.\n' "${repo}"
else
  printf 'Secrets set on %s: APPLE_TEAM_ID ASC_KEY_ID ASC_ISSUER_ID ASC_KEY_P8 MATCH_PASSWORD MATCH_GIT_BASIC_AUTHORIZATION\n' "${repo}"
  printf 'Variables set on %s: BUNDLE_ID MATCH_GIT_URL\n' "${repo}"
fi
