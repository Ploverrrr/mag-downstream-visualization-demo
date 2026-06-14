#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ANNOTATION_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
REFERENCE_ROOT="${ANNOTATION_REFERENCE_ROOT:-}"
DB_ROOT="${ANNOTATION_ROOT}/phylophlan_databases"
FORCE=0
USE_REFERENCE=0
DOWNLOAD=1

if [[ -n "$REFERENCE_ROOT" ]]; then
  USE_REFERENCE=1
fi

usage() {
  cat <<'EOF'
Usage:
  bash phylo/prepare_phylo_resources.sh [--force] [--no-reference] [--no-download] [--reference-root PATH]

Outputs:
  phylophlan_databases/phylophlan/
  phylophlan_databases/phylophlan.tar
  phylophlan_databases/phylophlan.md5

Notes:
  PhyloPhlAn needs both the database files and the --databases_folder path at
  runtime. The workflow script uses ../phylophlan_databases by default.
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

if [[ "$FORCE" -eq 1 && -d "$DB_ROOT" ]]; then
  rm -rf "$DB_ROOT"
fi

if [[ -d "${DB_ROOT}/phylophlan" && -s "${DB_ROOT}/phylophlan/phylophlan.faa" ]]; then
  echo "PhyloPhlAn database already exists: ${DB_ROOT}/phylophlan"
  exit 0
fi

mkdir -p "$DB_ROOT"

if [[ "$USE_REFERENCE" -eq 1 && -d "${REFERENCE_ROOT}/phylophlan_databases/phylophlan" ]]; then
  cp -R "${REFERENCE_ROOT}/phylophlan_databases/." "$DB_ROOT/"
  echo "Copied PhyloPhlAn databases from reference folder: ${DB_ROOT}"
  exit 0
fi

if [[ "$DOWNLOAD" -eq 0 ]]; then
  echo "PhyloPhlAn database was not found in the reference folder and downloads are disabled."
  exit 1
fi

echo "Downloading PhyloPhlAn phylophlan database."
if ! curl --fail --location --output "${DB_ROOT}/phylophlan.tar" \
  "http://cmprod1.cibio.unitn.it/databases/PhyloPhlAn/phylophlan.tar"; then
  curl --fail --location --output "${DB_ROOT}/phylophlan.tar" \
    "https://zenodo.org/record/4005620/files/phylophlan.tar?download=1"
fi

if ! curl --fail --location --output "${DB_ROOT}/phylophlan.md5" \
  "http://cmprod1.cibio.unitn.it/databases/PhyloPhlAn/phylophlan.md5"; then
  curl --fail --location --output "${DB_ROOT}/phylophlan.md5" \
    "https://zenodo.org/record/4005620/files/phylophlan.md5?download=1"
fi

tar -xf "${DB_ROOT}/phylophlan.tar" -C "$DB_ROOT"

echo "PhyloPhlAn resources are ready: ${DB_ROOT}"
