#!/usr/bin/env bash
# Local macOS build script.
# Usage:
#   ./scripts/build_local_macos.sh           # release build (default)
#   ./scripts/build_local_macos.sh --debug   # debug build
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FRONTEND_DIR="${ROOT_DIR}/mockquid_frontend"
BUILD_MODE="release"

for arg in "$@"; do
  case $arg in
    --debug) BUILD_MODE="debug" ;;
  esac
done

echo "== Mockquid macOS local build (${BUILD_MODE}) =="

# ── 1. Extract version ───────────────────────────────────────────────────────
VERSION=$(grep '^version:' "${FRONTEND_DIR}/pubspec.yaml" \
  | awk '{print $2}' | cut -d'+' -f1 | tr -d '\r')
echo "Version: ${VERSION}"

# ── 2. Build server binaries ─────────────────────────────────────────────────
echo ""
echo "[1/3] Compiling embedded server binaries..."
"${ROOT_DIR}/scripts/build_embedded_server.sh"

# ── 3. Build Flutter macOS app ───────────────────────────────────────────────
echo ""
echo "[2/3] Building Flutter macOS (${BUILD_MODE})..."
cd "${FRONTEND_DIR}"
flutter pub get
flutter build macos "--${BUILD_MODE}"

# ── 4. Archive ───────────────────────────────────────────────────────────────
echo ""
echo "[3/3] Creating archive..."

if [ "${BUILD_MODE}" = "release" ]; then
  APP_DIR="${FRONTEND_DIR}/build/macos/Build/Products/Release"
  ARCHIVE_NAME="mockquid-${VERSION}-macos.zip"
else
  APP_DIR="${FRONTEND_DIR}/build/macos/Build/Products/Debug"
  ARCHIVE_NAME="mockquid-${VERSION}-debug-macos.zip"
fi

ARCHIVE_PATH="${ROOT_DIR}/${ARCHIVE_NAME}"

# Use ditto to preserve macOS bundle structure, then compress
ditto -c -k --sequesterRsrc --keepParent \
  "${APP_DIR}/Mockquid.app" \
  "${ARCHIVE_PATH}"

echo ""
echo "Done."
echo "  App:     ${APP_DIR}/Mockquid.app"
echo "  Archive: ${ARCHIVE_PATH}"
