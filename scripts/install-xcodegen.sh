#!/usr/bin/env bash
# Install the pinned XcodeGen release into ${HOME}/.local.
# The GitHub release is a macOS binary. Linux checks skip this script.

set -euo pipefail

if [[ "$(uname -s)" != "Darwin" ]]; then
  printf 'XcodeGen release binaries are macOS-only.\n' >&2
  exit 1
fi

version="${XCODEGEN_VERSION:-2.49.1}"
if [[ ! "${version}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  printf 'Unexpected XCODEGEN_VERSION\n' >&2
  exit 1
fi

prefix="${HOME}/.local"
tmpdir="$(mktemp -d)"
trap 'rm -rf "${tmpdir}"' EXIT

curl -fsSL \
  -o "${tmpdir}/xcodegen.zip" \
  "https://github.com/yonaskolb/XcodeGen/releases/download/${version}/xcodegen.zip"
unzip -q "${tmpdir}/xcodegen.zip" -d "${tmpdir}/extract"

installer="${tmpdir}/extract/xcodegen/install.sh"
if [[ ! -f "${installer}" ]]; then
  printf 'Unexpected XcodeGen archive layout\n' >&2
  exit 1
fi

mkdir -p "${prefix}"
PREFIX="${prefix}" bash "${installer}"
"${prefix}/bin/xcodegen" --version
