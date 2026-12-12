#!/usr/bin/env bash
set -Eeuo pipefail

# --------------------------------------------------
# Configuration
# --------------------------------------------------

REGISTRY="${REGISTRY:-docker.io}"
IMAGE_NAME="${IMAGE_NAME:-reactor}"
PLATFORM="${PLATFORM:-linux/amd64}"

REACTOR_UID="${REACTOR_UID:-1000}"
REACTOR_GID="${REACTOR_GID:-1000}"

# --------------------------------------------------
# Helpers
# --------------------------------------------------

die() {
  echo "ERROR: $*" >&2
  exit 1
}

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
ARTIFACT_DIR="$PROJECT_ROOT/artifacts"

# --------------------------------------------------
# Validate environment
# --------------------------------------------------

command -v docker >/dev/null 2>&1 || die "Docker is not installed."
command -v sha256sum >/dev/null 2>&1 || die "sha256sum is unavailable."

docker info >/dev/null 2>&1 || die "Cannot communicate with Docker daemon."
docker buildx version >/dev/null 2>&1 || die "Docker Buildx is unavailable."

[[ -f "$PROJECT_ROOT/Dockerfile" ]] || die "Dockerfile not found."
[[ -f "$PROJECT_ROOT/reactor-entrypoint.sh" ]] || die "Entrypoint not found."
[[ -d "$ARTIFACT_DIR" ]] || die "Artifacts directory not found."

# --------------------------------------------------
# Discover release artifact
# --------------------------------------------------

shopt -s nullglob

TARBALLS=("$ARTIFACT_DIR"/*.tar.gz)

[[ ${#TARBALLS[@]} -eq 1 ]] || die \
  "Expected exactly one .tar.gz file in artifacts/. Found ${#TARBALLS[@]}."

TARBALL="${TARBALLS[0]}"
FILENAME="$(basename "$TARBALL")"

# Expected: reactor-v0.1.0-linux-x86_64.tar.gz
if [[ "$FILENAME" =~ ^reactor-(v[0-9]+\.[0-9]+\.[0-9]+)-linux-x86_64\.tar\.gz$ ]]; then
  VERSION="${BASH_REMATCH[1]}"
else
  die "Unexpected artifact filename: $FILENAME"
fi

# --------------------------------------------------
# Discover checksum
# --------------------------------------------------

CHECKSUM_FILE="${TARBALL}.sha256"

[[ -f "$CHECKSUM_FILE" ]] || die \
  "Checksum file not found: $CHECKSUM_FILE"

EXPECTED_SHA256="$(awk 'NR == 1 {print $1; exit}' "$CHECKSUM_FILE")"

[[ "$EXPECTED_SHA256" =~ ^[a-fA-F0-9]{64}$ ]] || die \
  "Invalid SHA256 checksum in $CHECKSUM_FILE"

EXPECTED_SHA256="${EXPECTED_SHA256,,}"

# --------------------------------------------------
# Verify artifact
# --------------------------------------------------

echo
echo "=========================================="
echo " Reactor Docker Build"
echo "=========================================="
echo
echo "Artifact: $FILENAME"
echo "Version:  $VERSION"
echo "Registry: $REGISTRY"
echo "Image:    $IMAGE_NAME"
echo "Platform: $PLATFORM"
echo

echo "Verifying SHA256..."

ACTUAL_SHA256="$(sha256sum "$TARBALL" | awk '{print $1}')"

[[ "$ACTUAL_SHA256" == "$EXPECTED_SHA256" ]] || die \
  "SHA256 verification failed.
Expected: $EXPECTED_SHA256
Actual:   $ACTUAL_SHA256"

echo "SHA256 verified successfully."

# --------------------------------------------------
# Prepare image names
# --------------------------------------------------

IMAGE="${REGISTRY%/}/${IMAGE_NAME}"

VERSION_TAG="${IMAGE}:${VERSION}"
LATEST_TAG="${IMAGE}:latest"

# --------------------------------------------------
# Prepare temporary build context
# --------------------------------------------------

BUILD_CONTEXT="$(mktemp -d)"

cleanup() {
  rm -rf "$BUILD_CONTEXT"
}

trap cleanup EXIT

echo
echo "Preparing Docker build context..."

cp "$PROJECT_ROOT/Dockerfile" "$BUILD_CONTEXT/Dockerfile"
cp "$PROJECT_ROOT/reactor-entrypoint.sh" "$BUILD_CONTEXT/reactor-entrypoint.sh"
cp "$TARBALL" "$BUILD_CONTEXT/reactor.tar.gz"

# --------------------------------------------------
# Build and push
# --------------------------------------------------

echo
echo "Building and pushing:"
echo "  $VERSION_TAG"
echo "  $LATEST_TAG"
echo

docker buildx build \
  --platform "$PLATFORM" \
  --build-arg REACTOR_VERSION="$VERSION" \
  --build-arg REACTOR_UID="$REACTOR_UID" \
  --build-arg REACTOR_GID="$REACTOR_GID" \
  --tag "$VERSION_TAG" \
  --tag "$LATEST_TAG" \
  --push \
  "$BUILD_CONTEXT"

# --------------------------------------------------
# Complete
# --------------------------------------------------

echo
echo "=========================================="
echo " Build and push completed successfully!"
echo "=========================================="
echo
echo "Published images:"
echo "  $VERSION_TAG"
echo "  $LATEST_TAG"
echo

echo "1. Initial setup (run once)"
echo
echo "  mkdir -p ~/.config/reactor"
echo
echo "  docker run --rm -it \\"
echo "    --network host \\"
echo "    -v ~/.config/reactor:/home/reactor/.config/reactor \\"
echo "    $VERSION_TAG setup"
echo

echo "2. Start Reactor"
echo
echo "  docker run -d \\"
echo "    --name reactor \\"
echo "    --restart unless-stopped \\"
echo "    --network host \\"
echo "    --cap-add NET_RAW \\"
echo "    -v ~/.config/reactor:/home/reactor/.config/reactor \\"
echo "    $VERSION_TAG"
echo

echo "3. View logs"
echo
echo "  docker logs -f reactor"
echo

echo "4. Stop Reactor"
echo
echo "  docker stop reactor"
echo

echo "5. Restart Reactor"
echo
echo "  docker start reactor"
echo
