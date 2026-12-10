#!/usr/bin/env bash
set -euo pipefail

# Find the repo from this script's location
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BASE="$(dirname "${REPO_DIR}")"
REPO="$(basename "${REPO_DIR}")"

# storage settings: STORAGE_SERVER and STORAGE_PATH
source "$(dirname "${BASH_SOURCE[0]}")/settings.sh"

TARBALL="${BASE}/${REPO}_bundle.tgz"
INPUT_DIR="${STORAGE_PATH}/inputs"

echo "[pack] making ${TARBALL} from ${REPO_DIR}"
cd "${BASE}"

tar -czf "${TARBALL}" \
  --exclude="${REPO}/.git" \
  --exclude="${REPO}/logs" \
  --exclude="${REPO}/jobs" \
  --exclude="${REPO}/models" \
  --exclude="${REPO}/automation_of_dark_sector_variables/condor/logs" \
  --exclude="${REPO}/__pycache__" \
  --exclude="${REPO}/.ipynb_checkpoints" \
  --exclude="*.root" \
  --exclude="*.pdf" \
  --exclude="*.png" \
  --exclude="${REPO}/automation_of_dark_sector_variables/test_downloads" \
  "${REPO}"

echo "[pack] uploading to ${STORAGE_SERVER}/${INPUT_DIR}"
xrdfs "${STORAGE_SERVER}" mkdir -p "${INPUT_DIR}" || true
xrdcp -f "${TARBALL}" "${STORAGE_SERVER}/${INPUT_DIR}/bundle.tgz"

echo "[pack] done."