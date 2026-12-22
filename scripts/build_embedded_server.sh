#!/usr/bin/env bash
# Builds the server binaries that the desktop app embeds as assets.
#
# Dart can only cross-compile to Linux, so this script builds:
#   - a native binary for the current OS (macOS or Linux), and
#   - a Linux x64 binary (cross-compiled when not on Linux).
# Targets that cannot be built here (e.g. Windows from macOS) get a small
# placeholder so Flutter can bundle the assets; the app shows a clear error if
# it ever tries to run one. Build on that OS to get a real binary.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_DIR="${ROOT_DIR}/mockquid_frontend/assets/server"
ENTRY="${ROOT_DIR}/bin/server.dart"

placeholder() {
  local os="$1" file="$2"
  if [ -f "${file}" ] && ! head -c 20 "${file}" | grep -q "MOCKQUID_PLACEHOLDER"; then
    echo "Keeping existing ${os} binary: ${file}"
    return
  fi
  printf 'MOCKQUID_PLACEHOLDER: the %s server binary was not built on this machine.\nRun scripts/build_embedded_server on %s to build it.\n' "${os}" "${os}" > "${file}"
  echo "Placeholder for ${os}: ${file}"
}

mkdir -p "${OUT_DIR}/macos" "${OUT_DIR}/linux" "${OUT_DIR}/windows"
dart pub get --directory "${ROOT_DIR}" >/dev/null

case "$(uname -s)" in
  Darwin)
    echo "Building macOS binary (native)..."
    dart compile exe "${ENTRY}" -o "${OUT_DIR}/macos/mockquid_server"
    echo "Building Linux x64 binary (cross-compiled)..."
    dart compile exe "${ENTRY}" --target-os linux --target-arch x64 \
      -o "${OUT_DIR}/linux/mockquid_server"
    placeholder windows "${OUT_DIR}/windows/mockquid_server.exe"
    ;;
  Linux)
    echo "Building Linux binary (native)..."
    dart compile exe "${ENTRY}" -o "${OUT_DIR}/linux/mockquid_server"
    placeholder macos "${OUT_DIR}/macos/mockquid_server"
    placeholder windows "${OUT_DIR}/windows/mockquid_server.exe"
    ;;
  *)
    echo "Unsupported OS for this script. On Windows use scripts/build_embedded_server.ps1." >&2
    exit 1
    ;;
esac

chmod +x "${OUT_DIR}/macos/mockquid_server" "${OUT_DIR}/linux/mockquid_server"
echo "Done. Binaries written to ${OUT_DIR}."
