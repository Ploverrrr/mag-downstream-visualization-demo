#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REFERENCE_ROOT="${ANNOTATION_REFERENCE_ROOT:-}"
RAW_DIR="${SCRIPT_DIR}/resource_downloads/cog2024"
FORCE=0
USE_REFERENCE=0
DOWNLOAD=1

if [[ -n "$REFERENCE_ROOT" ]]; then
  USE_REFERENCE=1
fi

usage() {
  cat <<'EOF'
Usage:
  bash prokka/prepare_prokka_resources.sh [--force] [--no-reference] [--no-download] [--reference-root PATH]

Outputs:
  prokka/cog_anno.txt
  prokka/cog_category.txt

Notes:
  - If --reference-root or ANNOTATION_REFERENCE_ROOT is provided, this script
    can copy private/local COG tables from that folder.
  - Otherwise it downloads NCBI COG2024 source tables and converts them to the
    columns expected by the Prokka/COG helper scripts.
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

should_write() {
  [[ "$FORCE" -eq 1 || ! -s "$1" ]]
}

copy_if_needed() {
  local src="$1"
  local dest="$2"
  local label="$3"

  if ! should_write "$dest"; then
    echo "Skip existing ${label}: ${dest}"
    return 0
  fi

  if [[ -s "$src" ]]; then
    cp "$src" "$dest"
    echo "Copied ${label}: ${dest}"
    return 0
  fi

  return 1
}

download_if_needed() {
  local url="$1"
  local dest="$2"
  local label="$3"

  if ! should_write "$dest"; then
    echo "Skip existing ${label}: ${dest}"
    return
  fi

  echo "Downloading ${label}"
  curl --fail --location --output "$dest" "$url"
}

if [[ "$USE_REFERENCE" -eq 1 ]]; then
  copied=0
  copy_if_needed "${REFERENCE_ROOT}/prokka/cog_anno.txt" "${SCRIPT_DIR}/cog_anno.txt" "COG annotation table" && copied=$((copied + 1)) || true
  copy_if_needed "${REFERENCE_ROOT}/prokka/cog_category.txt" "${SCRIPT_DIR}/cog_category.txt" "COG category table" && copied=$((copied + 1)) || true

  if [[ "$copied" -eq 2 ]]; then
    echo "Prokka/COG resources are ready."
    exit 0
  fi
fi

if [[ "$DOWNLOAD" -eq 0 ]]; then
  echo "Required COG tables were not found in the reference folder and downloads are disabled."
  exit 1
fi

mkdir -p "$RAW_DIR"

download_if_needed \
  "https://ftp.ncbi.nlm.nih.gov/pub/COG/COG2024/data/cog-24.def.tab" \
  "${RAW_DIR}/cog-24.def.tab" \
  "COG2024 definition table"

download_if_needed \
  "https://ftp.ncbi.nlm.nih.gov/pub/COG/COG2024/data/cog-24.fun.tab" \
  "${RAW_DIR}/cog-24.fun.tab" \
  "COG2024 function category table"

if should_write "${SCRIPT_DIR}/cog_category.txt"; then
  awk -F '\t' '
    BEGIN { OFS="\t"; print "func","level_1","level_2" }
    /^[0-9]+\t/ { level[$1]=$2; next }
    /^[A-Z]\t/ {
      desc = (NF >= 4 ? $4 : $3)
      print $1, level[$2], desc
    }
  ' "${RAW_DIR}/cog-24.fun.tab" > "${SCRIPT_DIR}/cog_category.txt"
  echo "Wrote COG category table: ${SCRIPT_DIR}/cog_category.txt"
fi

if should_write "${SCRIPT_DIR}/cog_anno.txt"; then
  awk -F '\t' '
    BEGIN { OFS="\t"; print "COG","func","name","level_1","level_2" }
    NR==FNR && FNR>1 { level1[$1]=$2; level2[$1]=$3; next }
    NR!=FNR {
      split($2, funcs, "")
      func = funcs[1]
      print $1, func, $3, level1[func], level2[func]
    }
  ' "${SCRIPT_DIR}/cog_category.txt" "${RAW_DIR}/cog-24.def.tab" > "${SCRIPT_DIR}/cog_anno.txt"
  echo "Wrote COG annotation table: ${SCRIPT_DIR}/cog_anno.txt"
fi

echo "Prokka/COG resources are ready."
