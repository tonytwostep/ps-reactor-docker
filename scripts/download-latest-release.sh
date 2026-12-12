#!/usr/bin/env bash

set -Eeuo pipefail

# --------------------------------------------------
# Configuration
# --------------------------------------------------

PROJECT_ID="88982436"
API_URL="https://gitlab.com/api/v4/projects/${PROJECT_ID}/releases/permalink/latest"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
ARTIFACT_DIR="$PROJECT_ROOT/artifacts"

# --------------------------------------------------
# Dependencies
# --------------------------------------------------

for cmd in curl jq sha256sum; do
  command -v "$cmd" >/dev/null 2>&1 || {
    echo "ERROR: Required command not found: $cmd" >&2
    exit 1
  }
done

# --------------------------------------------------
# Temporary directory
# --------------------------------------------------

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

mkdir -p "$ARTIFACT_DIR"

# --------------------------------------------------
# Fetch latest release metadata
# --------------------------------------------------

echo "Fetching latest PSReactor release..."

curl -fsSL "$API_URL" -o "$TMP_DIR/release.json"

VERSION="$(jq -er '.tag_name' "$TMP_DIR/release.json")"

TARBALL_NAME="reactor-${VERSION}-linux-x86_64.tar.gz"
CHECKSUM_NAME="${TARBALL_NAME}.sha256"

echo "Latest release: $VERSION"

# --------------------------------------------------
# Find release assets
# --------------------------------------------------

TARBALL_URL="$(jq -er \
  --arg name "$TARBALL_NAME" \
  '.assets.links[] | select(.name == $name) | .url' \
  "$TMP_DIR/release.json")" || {
  echo "ERROR: Linux x86_64 tarball not found in release." >&2
  exit 1
}

CHECKSUM_URL="$(jq -er \
  --arg name "$CHECKSUM_NAME" \
  '.assets.links[] | select(.name == $name) | .url' \
  "$TMP_DIR/release.json")" || {
  echo "ERROR: Linux x86_64 SHA256 file not found in release." >&2
  exit 1
}

# --------------------------------------------------
# Download assets
# --------------------------------------------------

echo
echo "Downloading $TARBALL_NAME..."

curl -fSL --retry 3 "$TARBALL_URL" \
  -o "$TMP_DIR/$TARBALL_NAME"

echo "Downloading $CHECKSUM_NAME..."

curl -fSL --retry 3 "$CHECKSUM_URL" \
  -o "$TMP_DIR/$CHECKSUM_NAME"

# --------------------------------------------------
# Verify checksum
# --------------------------------------------------

echo
echo "Verifying SHA256..."

(
  cd "$TMP_DIR"
  sha256sum --check "$CHECKSUM_NAME"
)

# --------------------------------------------------
# Update artifacts directory
# --------------------------------------------------

echo
echo "Updating artifacts directory..."

# Remove previous Linux x86_64 release artifacts.
rm -f "$ARTIFACT_DIR"/reactor-v*-linux-x86_64.tar.gz
rm -f "$ARTIFACT_DIR"/reactor-v*-linux-x86_64.tar.gz.sha256

# Copy verified release assets.
cp "$TMP_DIR/$TARBALL_NAME" "$ARTIFACT_DIR/"
cp "$TMP_DIR/$CHECKSUM_NAME" "$ARTIFACT_DIR/"

# --------------------------------------------------
# Complete
# --------------------------------------------------

echo
echo "=========================================="
echo " Release download completed!"
echo "=========================================="
echo
echo "Version: $VERSION"
echo
echo "Artifacts:"
echo "  artifacts/$TARBALL_NAME"
echo "  artifacts/$CHECKSUM_NAME"
echo
echo "Next step:"
echo "  ./scripts/build-and-push.sh"
echo
