#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REFERENCE_ROOT="${ANNOTATION_REFERENCE_ROOT:-}"
RAW_DIR="${SCRIPT_DIR}/resource_downloads"
FORCE=0
USE_REFERENCE=0
DOWNLOAD=1

if [[ -n "$REFERENCE_ROOT" ]]; then
  USE_REFERENCE=1
fi

usage() {
  cat <<'EOF'
Usage:
  bash kegg/prepare_kegg_resources.sh [--force] [--no-reference] [--no-download] [--reference-root PATH]

Outputs:
  kegg/profiles/
  kegg/ko_list
  kegg/KEGG_orthology2pathway.txt
  kegg/pathway_annotation.txt
  kegg/ko_mapping.txt

Notes:
  KEGG REST source tables are downloaded and normalized to the headers expected
  by the KEGG helper scripts.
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

copy_file_if_needed() {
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

copy_reference_resources() {
  local copied=0

  copy_file_if_needed "${REFERENCE_ROOT}/kegg/ko_list" "${SCRIPT_DIR}/ko_list" "KOfam ko_list" && copied=$((copied + 1)) || true
  copy_file_if_needed "${REFERENCE_ROOT}/kegg/KEGG_orthology2pathway.txt" "${SCRIPT_DIR}/KEGG_orthology2pathway.txt" "KO-to-pathway table" && copied=$((copied + 1)) || true
  copy_file_if_needed "${REFERENCE_ROOT}/kegg/pathway_annotation.txt" "${SCRIPT_DIR}/pathway_annotation.txt" "pathway annotation table" && copied=$((copied + 1)) || true
  copy_file_if_needed "${REFERENCE_ROOT}/kegg/ko_mapping.txt" "${SCRIPT_DIR}/ko_mapping.txt" "KO mapping table" && copied=$((copied + 1)) || true

  if [[ "$FORCE" -eq 1 && -d "${SCRIPT_DIR}/profiles" ]]; then
    rm -rf "${SCRIPT_DIR}/profiles"
  fi

  if [[ ! -d "${SCRIPT_DIR}/profiles" && -d "${REFERENCE_ROOT}/kegg/profiles" ]]; then
    cp -R "${REFERENCE_ROOT}/kegg/profiles" "${SCRIPT_DIR}/profiles"
    echo "Copied KOfam profiles: ${SCRIPT_DIR}/profiles"
    copied=$((copied + 1))
  elif [[ -d "${SCRIPT_DIR}/profiles" ]]; then
    echo "Skip existing KOfam profiles: ${SCRIPT_DIR}/profiles"
    copied=$((copied + 1))
  fi

  [[ "$copied" -eq 5 ]]
}

if [[ "$USE_REFERENCE" -eq 1 ]] && copy_reference_resources; then
  echo "KEGG/KOfam resources are ready."
  exit 0
fi

if [[ "$DOWNLOAD" -eq 0 ]]; then
  echo "Required KEGG/KOfam resources were not found in the reference folder and downloads are disabled."
  exit 1
fi

mkdir -p "$RAW_DIR"

download_if_needed \
  "https://www.genome.jp/ftp/db/kofam/ko_list.gz" \
  "${RAW_DIR}/ko_list.gz" \
  "KOfam ko_list"

if should_write "${SCRIPT_DIR}/ko_list"; then
  gzip -dc "${RAW_DIR}/ko_list.gz" > "${SCRIPT_DIR}/ko_list"
  echo "Wrote KOfam ko_list: ${SCRIPT_DIR}/ko_list"
fi

if [[ "$FORCE" -eq 1 && -d "${SCRIPT_DIR}/profiles" ]]; then
  rm -rf "${SCRIPT_DIR}/profiles"
fi

if [[ ! -d "${SCRIPT_DIR}/profiles" ]]; then
  download_if_needed \
    "https://www.genome.jp/ftp/db/kofam/profiles.tar.gz" \
    "${RAW_DIR}/profiles.tar.gz" \
    "KOfam profile database"
  tar -xzf "${RAW_DIR}/profiles.tar.gz" -C "$SCRIPT_DIR"
  echo "Extracted KOfam profiles: ${SCRIPT_DIR}/profiles"
else
  echo "Skip existing KOfam profiles: ${SCRIPT_DIR}/profiles"
fi

download_if_needed \
  "https://rest.kegg.jp/link/pathway/ko" \
  "${RAW_DIR}/KEGG_orthology2pathway.raw.tsv" \
  "KEGG KO-to-pathway table"

download_if_needed \
  "https://rest.kegg.jp/list/pathway" \
  "${RAW_DIR}/pathway_annotation.raw.tsv" \
  "KEGG pathway list"

download_if_needed \
  "https://rest.kegg.jp/list/ko" \
  "${RAW_DIR}/ko_mapping.raw.tsv" \
  "KEGG KO list"

if should_write "${SCRIPT_DIR}/KEGG_orthology2pathway.txt"; then
  awk -F '\t' 'BEGIN{OFS="\t"; print "k_id","pathway_id"} {ko=$1; path=$2; sub(/^ko:/,"",ko); sub(/^path:/,"",path); if (path ~ /^map/) print ko,path}' \
    "${RAW_DIR}/KEGG_orthology2pathway.raw.tsv" > "${SCRIPT_DIR}/KEGG_orthology2pathway.txt"
  echo "Wrote KO-to-pathway table: ${SCRIPT_DIR}/KEGG_orthology2pathway.txt"
fi

if should_write "${SCRIPT_DIR}/pathway_annotation.txt"; then
  awk -F '\t' 'BEGIN{OFS="\t"; print "pathway_id","pathway_name"} {print $1,$2}' \
    "${RAW_DIR}/pathway_annotation.raw.tsv" > "${SCRIPT_DIR}/pathway_annotation.txt"
  echo "Wrote pathway annotation table: ${SCRIPT_DIR}/pathway_annotation.txt"
fi

if should_write "${SCRIPT_DIR}/ko_mapping.txt"; then
  awk -F '\t' 'BEGIN{OFS="\t"; print "k_id","ko_description"} {print $1,$2}' \
    "${RAW_DIR}/ko_mapping.raw.tsv" > "${SCRIPT_DIR}/ko_mapping.txt"
  echo "Wrote KO mapping table: ${SCRIPT_DIR}/ko_mapping.txt"
fi

echo "KEGG/KOfam resources are ready."
