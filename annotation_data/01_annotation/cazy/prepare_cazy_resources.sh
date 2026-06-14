#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REFERENCE_ROOT="${ANNOTATION_REFERENCE_ROOT:-}"
CAZY_DIR="${SCRIPT_DIR}/CAZy"
FORCE=0
USE_REFERENCE=0
DOWNLOAD=1

if [[ -n "$REFERENCE_ROOT" ]]; then
  USE_REFERENCE=1
fi

usage() {
  cat <<'EOF'
Usage:
  bash cazy/prepare_cazy_resources.sh [--force] [--no-reference] [--no-download] [--reference-root PATH]

Outputs:
  cazy/CAZy/CAZy.dmnd

Notes:
  The workflow also accepts the older local filename CAZyDB.07262023.dmnd.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --force)
      FORCE=1
      shift
      ;;
    --no-reference)
      USE_REFERENCE=0
      shift
      ;;
    --no-download)
      DOWNLOAD=0
      shift
      ;;
    --reference-root)
      REFERENCE_ROOT="${2:-}"
      USE_REFERENCE=1
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown argument: $1"
      usage
      exit 1
      ;;
  esac
done

mkdir -p "$CAZY_DIR"

if [[ "$FORCE" -eq 0 && ( -s "${CAZY_DIR}/CAZy.dmnd" || -s "${CAZY_DIR}/CAZyDB.07262023.dmnd" ) ]]; then
  echo "CAZy DIAMOND database already exists."
  exit 0
fi

if [[ "$USE_REFERENCE" -eq 1 && -s "${REFERENCE_ROOT}/cazy/CAZy/CAZyDB.07262023.dmnd" ]]; then
  cp "${REFERENCE_ROOT}/cazy/CAZy/CAZyDB.07262023.dmnd" "${CAZY_DIR}/CAZyDB.07262023.dmnd"
  echo "Copied CAZy DIAMOND database from reference folder."
  exit 0
fi

if [[ "$DOWNLOAD" -eq 0 ]]; then
  echo "CAZy database was not found in the reference folder and downloads are disabled."
  exit 1
fi

echo "Downloading CAZy DIAMOND database from dbCAN."
curl --fail --location --output "${CAZY_DIR}/CAZy.dmnd" \
  "https://dbcan.s3.us-west-2.amazonaws.com/db_v5-2_9-13-2025/CAZy.dmnd"

echo "CAZy resources are ready."
