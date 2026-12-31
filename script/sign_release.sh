#!/usr/bin/env bash
# Signs release/KeepAwake-macOS.zip and writes release/appcast.xml.
# Key: $SPARKLE_PRIVATE_KEY in CI, else the "keepawake" item in your keychain.
set -euo pipefail

TAG="${1:?usage: $0 <tag, for example v1.0.0>}"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RELEASE_DIR="$ROOT_DIR/release"
BIN="${SPARKLE_BIN:-$ROOT_DIR/.derived-data-release/SourcePackages/artifacts/sparkle/Sparkle/bin}"
ZIP="$RELEASE_DIR/KeepAwake-macOS.zip"

if [[ -n "${CI:-}" && -z "${SPARKLE_PRIVATE_KEY:-}" ]]; then
  echo "The SPARKLE_PRIVATE_KEY secret is missing." >&2
  exit 1
fi

run() {
  local tool="$1"
  shift
  if [[ -n "${SPARKLE_PRIVATE_KEY:-}" ]]; then
    printf '%s' "$SPARKLE_PRIVATE_KEY" | "$BIN/$tool" --ed-key-file - "$@"
  else
    "$BIN/$tool" --account keepawake "$@"
  fi
}

run sign_update -p "$ZIP" >"$ZIP.sig"

# generate_appcast reads every archive in a folder, so give it the zip alone.
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
cp "$ZIP" "$STAGE/"
run generate_appcast \
  --download-url-prefix "${DOWNLOAD_URL_PREFIX:-https://github.com/adhamhaithameid/KeepAwake/releases/download/$TAG/}" \
  -o "$RELEASE_DIR/appcast.xml" "$STAGE"

grep -q 'sparkle:edSignature' "$RELEASE_DIR/appcast.xml" || { echo "Appcast has no signature." >&2; exit 1; }
