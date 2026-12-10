#!/usr/bin/env bash
# Package the repository and upload it to the storage (see settings.sh).
#   bash pack.sh             packs and uploads the code (fast); install/ only if it is not on the storage yet
#   bash pack.sh --install   also packs and uploads install/ again (slow: needed only after install/ changed)
set -euo pipefail

if [ $# -gt 1 ] || { [ $# -eq 1 ] && [ "$1" != "--install" ]; }; then
    echo "Usage: bash pack.sh [--install]" >&2
    exit 1
fi

# Find the repo from this script's location
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BASE="$(dirname "${REPO_DIR}")"
REPO="$(basename "${REPO_DIR}")"

# storage settings: STORAGE_SERVER and STORAGE_PATH
source "$(dirname "${BASH_SOURCE[0]}")/settings.sh"

CODE_TARBALL="${BASE}/${REPO}_bundle.tgz"
INSTALL_TARBALL="${BASE}/${REPO}_install_bundle.tgz"
INPUT_DIR="${STORAGE_PATH}/inputs"

# what is left out of the bundles
EXCLUDES=(
  --exclude="${REPO}/.git"
  --exclude="${REPO}/logs"
  --exclude="${REPO}/jobs"
  --exclude="${REPO}/models"
  --exclude="${REPO}/automation_of_dark_sector_variables/condor/logs"
  --exclude="${REPO}/__pycache__"
  --exclude="${REPO}/.ipynb_checkpoints"
  --exclude="*.root"
  --exclude="*.pdf"
  --exclude="*.png"
  --exclude="${REPO}/automation_of_dark_sector_variables/test_downloads"
)

cd "${BASE}"
xrdfs "${STORAGE_SERVER}" mkdir -p "${INPUT_DIR}" || true

# 1) the code: everything except install/
echo "[pack] making ${CODE_TARBALL} (code, without install/)"
tar -czf "${CODE_TARBALL}" "${EXCLUDES[@]}" --exclude="${REPO}/install" "${REPO}"
echo "[pack] uploading to ${STORAGE_SERVER}/${INPUT_DIR}"
xrdcp -f "${CODE_TARBALL}" "${STORAGE_SERVER}/${INPUT_DIR}/bundle.tgz"

# 2) install/: only when asked, or when it is not on the storage yet
if [ "${1:-}" = "--install" ] || ! xrdfs "${STORAGE_SERVER}" stat "${INPUT_DIR}/install_bundle.tgz" > /dev/null 2>&1; then
    echo "[pack] making ${INSTALL_TARBALL} (install/, this takes a few minutes)"
    tar -czf "${INSTALL_TARBALL}" "${EXCLUDES[@]}" "${REPO}/install"
    xrdcp -f "${INSTALL_TARBALL}" "${STORAGE_SERVER}/${INPUT_DIR}/install_bundle.tgz"
else
    echo "[pack] install/ is already on the storage: skipped (use --install to upload it again)"
fi

echo "[pack] done."