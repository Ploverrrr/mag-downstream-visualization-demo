#!/usr/bin/env bash
set -u

# Local dependency checker for the annotation workflow.
# This script only inspects commands, folders, and expected local resources.
# It does not download databases, create annotation results, or run heavy tools.

usage() {
  cat <<'EOF'
Usage:
  bash annotation_data/01_annotation/check_annotation_dependencies.sh [--module all|inputs|prokka|kegg|cazy|go|phylo]

Examples:
  bash annotation_data/01_annotation/check_annotation_dependencies.sh
  bash annotation_data/01_annotation/check_annotation_dependencies.sh --module kegg
  bash annotation_data/01_annotation/check_annotation_dependencies.sh --module inputs

Exit status:
  0  No missing required items were detected for the selected module.
  1  One or more required commands, files, or folders were missing.

Notes:
  - Missing private MAGs or third-party databases are expected in a clean public clone.
  - Prepare databases locally according to their own licenses and terms of use.
  - Do not commit private sequence files, local databases, or private annotation outputs.
EOF
}

MODULE="all"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --module)
      MODULE="${2:-}"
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

case "$MODULE" in
  all|inputs|prokka|kegg|cazy|go|phylo)
    ;;
  *)
    echo "Unknown module: $MODULE"
    usage
    exit 1
    ;;
esac

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ANNOTATION_ROOT="$SCRIPT_DIR"
REPO_ROOT="$(cd "$ANNOTATION_ROOT/../.." && pwd)"

BIN_RAW_DIR="$ANNOTATION_ROOT/bin_raw"
RESULT_DIR="$ANNOTATION_ROOT/result"
PROKKA_RESULT_DIR="$RESULT_DIR/prokka"

MISSING_COUNT=0
WARN_COUNT=0

print_header() {
  printf "\n== %s ==\n" "$1"
}

ok() {
  printf "OK      %s\n" "$1"
}

info() {
  printf "INFO    %s\n" "$1"
}

warn() {
  printf "WARN    %s\n" "$1"
  WARN_COUNT=$((WARN_COUNT + 1))
}

missing() {
  printf "MISSING %s\n" "$1"
  MISSING_COUNT=$((MISSING_COUNT + 1))
}

check_command() {
  local command_name="$1"
  local label="${2:-$1}"

  if command -v "$command_name" >/dev/null 2>&1; then
    ok "$label command found: $(command -v "$command_name")"
  else
    missing "$label command not found: $command_name"
  fi
}

check_optional_command() {
  local command_name="$1"
  local label="${2:-$1}"

  if command -v "$command_name" >/dev/null 2>&1; then
    ok "$label command found: $(command -v "$command_name")"
  else
    warn "$label command not found: $command_name"
  fi
}

check_path() {
  local path="$1"
  local label="$2"

  if [[ -e "$path" ]]; then
    ok "$label exists: $path"
  else
    missing "$label missing: $path"
  fi
}

check_any_path() {
  local label="$1"
  shift

  local path
  for path in "$@"; do
    if [[ -e "$path" ]]; then
      ok "$label exists: $path"
      return
    fi
  done

  missing "$label missing. Checked: $*"
}

check_optional_path() {
  local path="$1"
  local label="$2"

  if [[ -e "$path" ]]; then
    ok "$label exists: $path"
  else
    warn "$label missing: $path"
  fi
}

count_files_by_glob() {
  local pattern="$1"
  local count=0
  local file

  shopt -s nullglob
  for file in $pattern; do
    [[ -f "$file" ]] || continue
    count=$((count + 1))
  done
  shopt -u nullglob

  printf "%s" "$count"
}

count_prokka_files() {
  local extension="$1"

  if [[ ! -d "$PROKKA_RESULT_DIR" ]]; then
    printf "0"
    return
  fi

  find "$PROKKA_RESULT_DIR" -mindepth 2 -maxdepth 2 -name "*.${extension}" -type f 2>/dev/null | wc -l | tr -d ' '
}

check_r_packages() {
  local label="$1"
  shift
  local packages=("$@")

  if ! command -v Rscript >/dev/null 2>&1; then
    warn "Cannot check R packages for $label because Rscript is missing."
    return
  fi

  local package
  for package in "${packages[@]}"; do
    if Rscript -e "if (!requireNamespace('${package}', quietly = TRUE)) quit(status = 1)" >/dev/null 2>&1; then
      ok "R package available for $label: $package"
    else
      missing "R package missing for $label: $package"
    fi
  done
}

check_inputs() {
  print_header "Input MAG/bin FASTA files"
  check_path "$BIN_RAW_DIR" "MAG/bin input folder"

  local fa_count fasta_count fna_count total_count
  fa_count="$(count_files_by_glob "$BIN_RAW_DIR/*.fa")"
  fasta_count="$(count_files_by_glob "$BIN_RAW_DIR/*.fasta")"
  fna_count="$(count_files_by_glob "$BIN_RAW_DIR/*.fna")"
  total_count=$((fa_count + fasta_count + fna_count))

  if [[ "$total_count" -gt 0 ]]; then
    ok "MAG/bin FASTA files found: $total_count"
  else
    missing "No MAG/bin FASTA files found in $BIN_RAW_DIR"
  fi
}

check_prokka() {
  print_header "Prokka / COG annotation"
  check_command "prokka" "Prokka"
  check_command "Rscript" "Rscript"
  check_optional_command "magick" "ImageMagick"

  check_path "$ANNOTATION_ROOT/prokka/prokka.sh" "Prokka workflow script"
  check_path "$ANNOTATION_ROOT/prokka/prokka_fun_count.R" "Prokka function-count helper"
  check_path "$ANNOTATION_ROOT/prokka/prokka_cog_annotation.R" "COG annotation helper"
  check_path "$ANNOTATION_ROOT/prokka/prokka_cog_count_annotation.R" "COG count annotation helper"
  check_path "$ANNOTATION_ROOT/prokka/prokka_cog_count_annotation_bar.R" "COG barplot helper"
  check_path "$ANNOTATION_ROOT/prokka/cog_anno.txt" "COG annotation mapping table"
  check_path "$ANNOTATION_ROOT/prokka/cog_category.txt" "COG category mapping table"

  check_r_packages "Prokka plotting" "ggplot2"
}

check_kegg() {
  print_header "KEGG / KOfam annotation"
  check_command "exec_annotation" "KOfamScan exec_annotation"
  check_command "Rscript" "Rscript"
  check_optional_command "magick" "ImageMagick"

  local faa_count
  faa_count="$(count_prokka_files "faa")"
  if [[ "$faa_count" -gt 0 ]]; then
    ok "Upstream Prokka .faa files found: $faa_count"
  else
    missing "No upstream Prokka .faa files found in $PROKKA_RESULT_DIR"
  fi

  check_path "$ANNOTATION_ROOT/kegg/run_kegg_kofamscan.sh" "KEGG workflow script"
  check_path "$ANNOTATION_ROOT/kegg/profiles" "KOfam profile database folder"
  check_path "$ANNOTATION_ROOT/kegg/ko_list" "KOfam ko_list threshold file"
  check_path "$ANNOTATION_ROOT/kegg/KEGG_orthology2pathway.txt" "KO-to-pathway mapping table"
  check_path "$ANNOTATION_ROOT/kegg/pathway_annotation.txt" "Pathway annotation table"
  check_path "$ANNOTATION_ROOT/kegg/ko_mapping.txt" "KO detail mapping table"
}

check_cazy() {
  print_header "CAZy / DIAMOND annotation"
  check_command "diamond" "DIAMOND"
  check_command "python3" "Python 3"
  check_command "Rscript" "Rscript"
  check_optional_command "magick" "ImageMagick"
  check_optional_command "sips" "macOS sips"

  local faa_count
  faa_count="$(count_prokka_files "faa")"
  if [[ "$faa_count" -gt 0 ]]; then
    ok "Upstream Prokka .faa files found: $faa_count"
  else
    missing "No upstream Prokka .faa files found in $PROKKA_RESULT_DIR"
  fi

  check_path "$ANNOTATION_ROOT/cazy/run_cazy.sh" "CAZy workflow script"
  check_path "$ANNOTATION_ROOT/cazy/count_cazy.py" "CAZy count helper"
  check_any_path "CAZy DIAMOND database" \
    "$ANNOTATION_ROOT/cazy/CAZy/CAZyDB.07262023.dmnd" \
    "$ANNOTATION_ROOT/cazy/CAZy/CAZy.dmnd"

  check_r_packages "CAZy plotting" "ggplot2" "reshape" "pheatmap" "RColorBrewer"
}

check_go() {
  print_header "GO / eggNOG-mapper annotation"
  check_command "emapper.py" "eggNOG-mapper"
  check_command "diamond" "DIAMOND"
  check_command "Rscript" "Rscript"
  check_optional_command "magick" "ImageMagick"

  local faa_count
  faa_count="$(count_prokka_files "faa")"
  if [[ "$faa_count" -gt 0 ]]; then
    ok "Upstream Prokka .faa files found: $faa_count"
  else
    missing "No upstream Prokka .faa files found in $PROKKA_RESULT_DIR"
  fi

  check_path "$ANNOTATION_ROOT/go/run_GO.sh" "GO workflow script"
  check_path "$ANNOTATION_ROOT/go/eggnog" "eggNOG database folder"
  check_path "$ANNOTATION_ROOT/go/eggnog/eggnog.db" "eggNOG sqlite database"
  check_path "$ANNOTATION_ROOT/go/eggnog/eggnog_proteins.dmnd" "eggNOG DIAMOND protein database"
  check_path "$ANNOTATION_ROOT/go/go.annotation.txt" "GO annotation mapping table"

  check_r_packages "GO plotting" "ggplot2"
}

check_phylo() {
  print_header "PhyloPhlAn / Circos context module"
  check_command "Rscript" "Rscript"
  check_command "circos" "Circos"
  check_optional_command "phylophlan" "PhyloPhlAn"
  check_optional_command "magick" "ImageMagick"
  check_optional_command "sips" "macOS sips"

  local faa_count gff_count
  faa_count="$(count_prokka_files "faa")"
  gff_count="$(count_prokka_files "gff")"

  if [[ "$faa_count" -gt 0 ]]; then
    ok "Upstream Prokka .faa files found: $faa_count"
  else
    missing "No upstream Prokka .faa files found in $PROKKA_RESULT_DIR"
  fi

  if [[ "$gff_count" -gt 0 ]]; then
    ok "Upstream Prokka .gff files found: $gff_count"
  else
    missing "No upstream Prokka .gff files found in $PROKKA_RESULT_DIR"
  fi

  check_path "$ANNOTATION_ROOT/phylo/run_phylo_circos.sh" "Phylo/Circos workflow script"
  check_path "$ANNOTATION_ROOT/phylo/circos.conf" "Circos configuration file"
  check_path "$ANNOTATION_ROOT/phylo/conf.chr.R" "Circos karyotype helper"
  check_path "$ANNOTATION_ROOT/phylo/tree_bins_circ.R" "Tree plotting helper"
  check_path "$ANNOTATION_ROOT/phylophlan_databases/phylophlan" "PhyloPhlAn marker database folder"
  check_optional_path "$ANNOTATION_ROOT/phylo/supermatrix_aa.cfg" "PhyloPhlAn configuration file"

  check_r_packages "phylogenetic plotting" "ape" "ggplot2" "ggtree"
}

printf "Annotation dependency check\n"
printf "Repository root:  %s\n" "$REPO_ROOT"
printf "Annotation root:  %s\n" "$ANNOTATION_ROOT"
printf "Selected module:  %s\n" "$MODULE"
printf "Mode:             read-only check\n"

if [[ "$MODULE" == "all" || "$MODULE" == "inputs" ]]; then
  check_inputs
fi

if [[ "$MODULE" == "all" || "$MODULE" == "prokka" ]]; then
  check_prokka
fi

if [[ "$MODULE" == "all" || "$MODULE" == "kegg" ]]; then
  check_kegg
fi

if [[ "$MODULE" == "all" || "$MODULE" == "cazy" ]]; then
  check_cazy
fi

if [[ "$MODULE" == "all" || "$MODULE" == "go" ]]; then
  check_go
fi

if [[ "$MODULE" == "all" || "$MODULE" == "phylo" ]]; then
  check_phylo
fi

printf "\nSummary\n"
printf "Missing required items: %s\n" "$MISSING_COUNT"
printf "Warnings:               %s\n" "$WARN_COUNT"

if [[ "$MISSING_COUNT" -gt 0 ]]; then
  printf "\nOne or more required items are missing for the selected module.\n"
  printf "This can be expected in a clean public clone before local databases and MAG inputs are prepared.\n"
  exit 1
fi

printf "\nNo missing required items detected for the selected module.\n"
exit 0
