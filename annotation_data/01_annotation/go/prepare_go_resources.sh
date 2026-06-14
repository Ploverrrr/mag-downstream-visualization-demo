#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REFERENCE_ROOT="${ANNOTATION_REFERENCE_ROOT:-}"
EGGNOG_DIR="${SCRIPT_DIR}/eggnog"
RAW_DIR="${SCRIPT_DIR}/resource_downloads"
FORCE=0
USE_REFERENCE=0
DOWNLOAD=1
COPY_REFERENCE_DATABASES=0

if [[ -n "$REFERENCE_ROOT" ]]; then
  USE_REFERENCE=1
fi

usage() {
  cat <<'EOF'
Usage:
  bash go/prepare_go_resources.sh [--force] [--no-reference] [--no-download] [--copy-reference-databases] [--reference-root PATH]

Outputs:
  go/eggnog/eggnog.db
  go/eggnog/eggnog_proteins.dmnd
  go/go.annotation.txt

Notes:
  - go.annotation.txt is generated from the official Gene Ontology OBO file.
  - If network access fails, go.annotation.txt can be copied from a private
    local folder by passing --reference-root or ANNOTATION_REFERENCE_ROOT.
  - eggNOG databases are large. By default they are downloaded from eggnog6.
  - Use --copy-reference-databases only if your local reference folder contains
    the large eggNOG database files and you prefer copying them.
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
    --copy-reference-databases)
      COPY_REFERENCE_DATABASES=1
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

mkdir -p "$EGGNOG_DIR"
mkdir -p "$RAW_DIR"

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

download_gzip_if_needed() {
  local url="$1"
  local gz_dest="$2"
  local final_dest="$3"
  local label="$4"

  if ! should_write "$final_dest"; then
    echo "Skip existing ${label}: ${final_dest}"
    return
  fi

  echo "Downloading ${label}"
  curl --fail --location --output "$gz_dest" "$url"
  gunzip -f "$gz_dest"
}

download_go_ontology_if_needed() {
  local dest="${RAW_DIR}/go-basic.obo"

  if ! should_write "$dest"; then
    echo "Skip existing Gene Ontology OBO file: ${dest}"
    return
  fi

  local urls=(
    "http://purl.obolibrary.org/obo/go/go-basic.obo"
    "https://current.geneontology.org/ontology/go-basic.obo"
  )

  local url
  for url in "${urls[@]}"; do
    echo "Downloading Gene Ontology OBO file: ${url}"
    if curl --fail --location --retry 3 --retry-delay 5 --output "$dest" "$url"; then
      return
    fi
  done

  echo "Error: failed to download go-basic.obo from the official Gene Ontology URLs."
  return 1
}

generate_go_annotation() {
  local obo_file="${RAW_DIR}/go-basic.obo"
  local dest="${SCRIPT_DIR}/go.annotation.txt"

  if ! should_write "$dest"; then
    echo "Skip existing GO annotation table: ${dest}"
    return
  fi

  download_go_ontology_if_needed

  awk '
    BEGIN {
      FS=": "
      OFS="\t"
      print "go_id","category","go_term"
      in_term=0
      id=""
      name=""
      namespace=""
      obsolete=0
    }
    function emit_term() {
      if (in_term && id != "" && name != "" && namespace != "" && obsolete == 0) {
        category=namespace
        if (namespace == "biological_process") category="Process"
        else if (namespace == "molecular_function") category="Function"
        else if (namespace == "cellular_component") category="Component"
        print id, category, name
      }
    }
    /^\[Term\]$/ {
      emit_term()
      in_term=1
      id=""
      name=""
      namespace=""
      obsolete=0
      next
    }
    /^\[/ {
      emit_term()
      in_term=0
      id=""
      name=""
      namespace=""
      obsolete=0
      next
    }
    in_term && /^id: GO:/ { id=$2; next }
    in_term && /^name: / { name=$2; next }
    in_term && /^namespace: / { namespace=$2; next }
    in_term && /^is_obsolete: true/ { obsolete=1; next }
    END { emit_term() }
  ' "$obo_file" > "$dest"

  echo "Wrote GO annotation table: ${dest}"
}

if [[ "$USE_REFERENCE" -eq 1 ]]; then
  copy_if_needed "${REFERENCE_ROOT}/go/go.annotation.txt" "${SCRIPT_DIR}/go.annotation.txt" "GO annotation table" || true

  if [[ "$COPY_REFERENCE_DATABASES" -eq 1 ]]; then
    copy_if_needed "${REFERENCE_ROOT}/go/eggnog/eggnog.db" "${EGGNOG_DIR}/eggnog.db" "eggNOG SQLite database" || true
    copy_if_needed "${REFERENCE_ROOT}/go/eggnog/eggnog_proteins.dmnd" "${EGGNOG_DIR}/eggnog_proteins.dmnd" "eggNOG DIAMOND database" || true
  fi
fi

if [[ ! -s "${SCRIPT_DIR}/go.annotation.txt" ]]; then
  if [[ "$DOWNLOAD" -eq 1 ]]; then
    generate_go_annotation
  else
    echo "Missing go.annotation.txt. Provide it manually or pass --reference-root PATH to a private folder containing go/go.annotation.txt."
    exit 1
  fi
fi

if [[ -s "${EGGNOG_DIR}/eggnog.db" && -s "${EGGNOG_DIR}/eggnog_proteins.dmnd" ]]; then
  echo "GO/eggNOG resources are ready."
  exit 0
fi

if [[ "$DOWNLOAD" -eq 0 ]]; then
  echo "eggNOG databases are missing and downloads are disabled."
  exit 1
fi

download_gzip_if_needed \
  "http://eggnog6.embl.de/download/emapperdb-5.0.2/eggnog.db.gz" \
  "${EGGNOG_DIR}/eggnog.db.gz" \
  "${EGGNOG_DIR}/eggnog.db" \
  "eggNOG SQLite database"

download_gzip_if_needed \
  "http://eggnog6.embl.de/download/emapperdb-5.0.2/eggnog_proteins.dmnd.gz" \
  "${EGGNOG_DIR}/eggnog_proteins.dmnd.gz" \
  "${EGGNOG_DIR}/eggnog_proteins.dmnd" \
  "eggNOG DIAMOND database"

if [[ "$FORCE" -eq 1 || ! -e "${EGGNOG_DIR}/eggnog.taxa.db" ]]; then
  echo "Downloading optional eggNOG taxonomy archive."
  curl --fail --location --output "${EGGNOG_DIR}/eggnog.taxa.tar.gz" \
    "http://eggnog6.embl.de/download/emapperdb-5.0.2/eggnog.taxa.tar.gz"
  tar -xzf "${EGGNOG_DIR}/eggnog.taxa.tar.gz" -C "$EGGNOG_DIR"
fi

echo "GO/eggNOG resources are ready."
