#!/bin/bash

set -euo pipefail

START_TIME=$(date +%s)

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
WORK_DIR="$(pwd)"

PROKKA_DIR="${WORK_DIR}/result/prokka"
KEGG_DIR="${WORK_DIR}/result/kegg"
LOG_DIR="${WORK_DIR}/result/logs"
TMP_ROOT="${WORK_DIR}/result/tmp/kegg"

KOFAM_PROFILE_DIR="${SCRIPT_DIR}/profiles"
KOFAM_KO_LIST="${SCRIPT_DIR}/ko_list"

KOFAMSCAN_R="${SCRIPT_DIR}/kofamscan_annotation.R"
KEGG_LEVEL_R="${SCRIPT_DIR}/kegg_level_annotation.R"
KEGG_BAR_R="${SCRIPT_DIR}/kegg_pathway_level_bar.R"

KEGG_ORTHOLOGY2PATHWAY="${SCRIPT_DIR}/KEGG_orthology2pathway.txt"
PATHWAY_ANNOTATION="${SCRIPT_DIR}/pathway_annotation.txt"
KO_MAPPING="${SCRIPT_DIR}/ko_mapping.txt"

PARALLEL_JOBS=5

mkdir -p "$KEGG_DIR" "$LOG_DIR" "$TMP_ROOT"

LOG_FILE="${LOG_DIR}/kegg_workflow.log"

exec > >(tee -a "$LOG_FILE") 2>&1

echo "==========================================="
echo "KEGG / KofamScan annotation workflow"
echo "==========================================="
echo "Started at:        $(date '+%Y-%m-%d %H:%M:%S')"
echo "Working directory: ${WORK_DIR}"
echo "Script directory:  ${SCRIPT_DIR}"
echo "Prokka directory:  ${PROKKA_DIR}"
echo "KEGG output:       ${KEGG_DIR}"
echo "KOfam profiles:    ${KOFAM_PROFILE_DIR}"
echo "KOfam ko_list:     ${KOFAM_KO_LIST}"
echo "Parallel jobs:     ${PARALLEL_JOBS}"
echo "Log file:          ${LOG_FILE}"
echo "==========================================="
echo ""

echo "[0] Checking required files and commands"

if ! command -v exec_annotation >/dev/null 2>&1; then
  echo "Error: exec_annotation was not found. Please activate the KofamScan environment."
  exit 1
fi

if ! command -v Rscript >/dev/null 2>&1; then
  echo "Error: Rscript was not found. Please install or activate R."
  exit 1
fi

if [ ! -d "$PROKKA_DIR" ]; then
  echo "Error: Prokka output directory not found:"
  echo "$PROKKA_DIR"
  exit 1
fi

required_paths=(
  "$KOFAM_PROFILE_DIR"
  "$KOFAM_KO_LIST"
  "$KOFAMSCAN_R"
  "$KEGG_LEVEL_R"
  "$KEGG_BAR_R"
  "$KEGG_ORTHOLOGY2PATHWAY"
  "$PATHWAY_ANNOTATION"
  "$KO_MAPPING"
)

for f in "${required_paths[@]}"; do
  if [ ! -e "$f" ]; then
    echo "Error: required file or directory not found:"
    echo "$f"
    exit 1
  fi
done

FAA_LIST="${TMP_ROOT}/faa_files.txt"

find "$PROKKA_DIR" -mindepth 2 -maxdepth 2 -name "*.faa" -type f | sort > "$FAA_LIST"

FAA_COUNT=$(wc -l < "$FAA_LIST" | xargs)

if [ "$FAA_COUNT" -eq 0 ]; then
  echo "Error: no .faa files found in:"
  echo "$PROKKA_DIR"
  exit 1
fi

echo "Input .faa files found: ${FAA_COUNT}"
echo ""

echo "[1] Running KofamScan annotation"
echo ""

KOFAM_RUN_COUNT=0
KOFAM_SKIP_COUNT=0
KOFAM_FAIL_COUNT=0

process_kofamscan() {
  faa_file="$1"

  base=$(basename "$faa_file" .faa)
  out_dir="${KEGG_DIR}/${base}"
  raw_file="${out_dir}/${base}_kegg_raw.txt"
  tmp_dir="${TMP_ROOT}/${base}"

  mkdir -p "$out_dir" "$tmp_dir"

  if [ -s "$raw_file" ]; then
    echo "[KofamScan] Skipped existing result: ${base}"
    return 10
  fi

  bin_start=$(date +%s)
  echo "[KofamScan] Start: ${base} at $(date '+%Y-%m-%d %H:%M:%S')"

  if exec_annotation -f mapper \
    -p "$KOFAM_PROFILE_DIR" \
    -k "$KOFAM_KO_LIST" \
    --tmp-dir "$tmp_dir" \
    -o "$raw_file" \
    "$faa_file"; then

    rm -rf "$tmp_dir"

    bin_end=$(date +%s)
    bin_elapsed=$((bin_end - bin_start))
    bin_minutes=$((bin_elapsed / 60))
    bin_seconds=$((bin_elapsed % 60))

    if [ -s "$raw_file" ]; then
      echo "[KofamScan] Done: ${base} (${bin_minutes} min ${bin_seconds} sec)"
      return 0
    else
      echo "[KofamScan] Warning: ${base} finished but raw output is empty."
      return 1
    fi
  else
    echo "[KofamScan] Error: failed for ${base}"
    return 1
  fi
}

export -f process_kofamscan
export KEGG_DIR TMP_ROOT KOFAM_PROFILE_DIR KOFAM_KO_LIST

KOFAM_START_TIME=$(date +%s)

if [ "$PARALLEL_JOBS" -eq 1 ]; then
  while IFS= read -r faa_file; do
    if process_kofamscan "$faa_file"; then
      KOFAM_RUN_COUNT=$((KOFAM_RUN_COUNT + 1))
    else
      status=$?
      if [ "$status" -eq 10 ]; then
        KOFAM_SKIP_COUNT=$((KOFAM_SKIP_COUNT + 1))
      else
        KOFAM_FAIL_COUNT=$((KOFAM_FAIL_COUNT + 1))
      fi
    fi
  done < "$FAA_LIST"
else
  PARALLEL_LOG="${TMP_ROOT}/parallel_kofamscan_status.tsv"
  rm -f "$PARALLEL_LOG"

  while IFS= read -r faa_file; do
    printf "%s\n" "$faa_file"
  done < "$FAA_LIST" | xargs -P "$PARALLEL_JOBS" -I {} bash -c '
    faa="$1"
    base=$(basename "$faa" .faa)
    if process_kofamscan "$faa"; then
      echo -e "${base}\trun" >> "'"$PARALLEL_LOG"'"
    else
      status=$?
      if [ "$status" -eq 10 ]; then
        echo -e "${base}\tskip" >> "'"$PARALLEL_LOG"'"
      else
        echo -e "${base}\tfail" >> "'"$PARALLEL_LOG"'"
      fi
    fi
  ' _ {}

  KOFAM_RUN_COUNT=$(awk -F"\t" '$2=="run"{n++} END{print n+0}' "$PARALLEL_LOG")
  KOFAM_SKIP_COUNT=$(awk -F"\t" '$2=="skip"{n++} END{print n+0}' "$PARALLEL_LOG")
  KOFAM_FAIL_COUNT=$(awk -F"\t" '$2=="fail"{n++} END{print n+0}' "$PARALLEL_LOG")
fi

KOFAM_END_TIME=$(date +%s)
KOFAM_ELAPSED=$((KOFAM_END_TIME - KOFAM_START_TIME))
KOFAM_HOURS=$((KOFAM_ELAPSED / 3600))
KOFAM_MINUTES=$(((KOFAM_ELAPSED % 3600) / 60))
KOFAM_SECONDS=$((KOFAM_ELAPSED % 60))

echo ""
echo "KofamScan step finished."
echo "Newly processed: ${KOFAM_RUN_COUNT}"
echo "Skipped existing: ${KOFAM_SKIP_COUNT}"
echo "Failed/incomplete: ${KOFAM_FAIL_COUNT}"
echo "KofamScan time: ${KOFAM_HOURS} h ${KOFAM_MINUTES} min ${KOFAM_SECONDS} sec"
echo ""

echo "[2] Preparing KO-gene tables"

for out_dir in "$KEGG_DIR"/*; do
  [ -d "$out_dir" ] || continue

  base=$(basename "$out_dir")
  raw_file="${out_dir}/${base}_kegg_raw.txt"
  kegg_file="${out_dir}/${base}_kegg.txt"

  if [ ! -s "$raw_file" ]; then
    echo "Warning: raw KofamScan file missing or empty for ${base}, skipped."
    continue
  fi

  if [ -s "$kegg_file" ]; then
    echo "Skipped existing KO-gene table: ${base}"
    continue
  fi

  awk -F"\t" 'BEGIN{OFS="\t"} $2 != "" {print $2, $1}' "$raw_file" \
    | sed '1i\
k_id	gene_id' \
    > "$kegg_file"

  echo "KO-gene table finished: ${base}"
done

echo "[3] Mapping KO to KEGG pathway"

for out_dir in "$KEGG_DIR"/*; do
  [ -d "$out_dir" ] || continue

  base=$(basename "$out_dir")
  kegg_file="${out_dir}/${base}_kegg.txt"
  pathway_file="${out_dir}/${base}_kegg_pathway.txt"

  if [ ! -s "$kegg_file" ]; then
    echo "Warning: KO-gene table missing or empty for ${base}, skipped."
    continue
  fi

  if [ -s "$pathway_file" ]; then
    echo "Skipped existing pathway mapping: ${base}"
    continue
  fi

  Rscript "$KOFAMSCAN_R" \
    "$kegg_file" \
    "$KEGG_ORTHOLOGY2PATHWAY" \
    "$pathway_file"

  echo "Pathway mapping finished: ${base}"
done

echo "[4] Counting KEGG pathways"

for out_dir in "$KEGG_DIR"/*; do
  [ -d "$out_dir" ] || continue

  base=$(basename "$out_dir")
  pathway_file="${out_dir}/${base}_kegg_pathway.txt"
  pathway_count_file="${out_dir}/${base}_kegg_pathway_num.txt"

  if [ ! -s "$pathway_file" ]; then
    echo "Warning: pathway mapping file missing or empty for ${base}, skipped."
    continue
  fi

  if [ -s "$pathway_count_file" ]; then
    echo "Skipped existing pathway count: ${base}"
    continue
  fi

  if head -n 1 "$pathway_file" | grep -q "pathway_id"; then
    pathway_col=$(awk -F"\t" 'NR==1{for(i=1;i<=NF;i++){if($i=="pathway_id"){print i; exit}}}' "$pathway_file")
  else
    pathway_col=3
  fi

  if [ -z "${pathway_col:-}" ]; then
    echo "Warning: pathway_id column not found for ${base}, skipped."
    continue
  fi

  awk -F"\t" -v col="$pathway_col" 'NR>1 && $col != "" && $col != "NA" {print $col}' "$pathway_file" \
    | sort \
    | uniq -c \
    | awk 'BEGIN{OFS="\t"}{print $2,$1}' \
    | sort -t $'\t' -k2,2nr \
    > "${pathway_count_file}.tmp"

  {
    echo -e "pathway_id\tpathway_num"
    cat "${pathway_count_file}.tmp"
  } > "$pathway_count_file"

  rm -f "${pathway_count_file}.tmp"

  echo "Pathway count finished: ${base}"
done

echo "[5] Annotating KEGG pathway levels"

for out_dir in "$KEGG_DIR"/*; do
  [ -d "$out_dir" ] || continue

  base=$(basename "$out_dir")
  pathway_count_file="${out_dir}/${base}_kegg_pathway_num.txt"
  pathway_anno_file="${out_dir}/${base}_kegg_pathway_num_annotation.txt"

  if [ ! -s "$pathway_count_file" ]; then
    echo "Warning: pathway count file missing or empty for ${base}, skipped."
    continue
  fi

  if [ -s "$pathway_anno_file" ]; then
    echo "Skipped existing pathway level annotation: ${base}"
    continue
  fi

  Rscript "$KEGG_LEVEL_R" \
    "$pathway_count_file" \
    "$PATHWAY_ANNOTATION" \
    "$pathway_anno_file"

  echo "Pathway level annotation finished: ${base}"
done

echo "[6] Plotting KEGG pathway categories"

for out_dir in "$KEGG_DIR"/*; do
  [ -d "$out_dir" ] || continue

  base=$(basename "$out_dir")
  pathway_anno_file="${out_dir}/${base}_kegg_pathway_num_annotation.txt"
  pathway_pdf_file="${out_dir}/${base}_kegg_pathway_num_annotation.pdf"
  pathway_png_file="${out_dir}/${base}_kegg_pathway_num_annotation.png"

  if [ ! -s "$pathway_anno_file" ]; then
    echo "Warning: pathway annotation file missing or empty for ${base}, skipped."
    continue
  fi

  if [ -s "$pathway_pdf_file" ]; then
    echo "Skipped existing pathway plot: ${base}"
    continue
  fi

  Rscript "$KEGG_BAR_R" \
    "$pathway_anno_file" \
    "$pathway_pdf_file"

  if command -v magick >/dev/null 2>&1 && [ -s "$pathway_pdf_file" ]; then
    magick -density 400 -quality 200 "$pathway_pdf_file" "$pathway_png_file"
  else
    echo "ImageMagick not found or PDF missing. PNG conversion skipped for ${base}."
  fi

  echo "Pathway plot finished: ${base}"
done

echo "[7] Annotating detailed KO information"

for out_dir in "$KEGG_DIR"/*; do
  [ -d "$out_dir" ] || continue

  base=$(basename "$out_dir")
  kegg_file="${out_dir}/${base}_kegg.txt"
  ko_anno_file="${out_dir}/${base}_kegg_annotation.txt"

  if [ ! -s "$kegg_file" ]; then
    echo "Warning: KO-gene table missing or empty for ${base}, skipped."
    continue
  fi

  if [ -s "$ko_anno_file" ]; then
    echo "Skipped existing KO detailed annotation: ${base}"
    continue
  fi

  Rscript "$KOFAMSCAN_R" \
    "$kegg_file" \
    "$KO_MAPPING" \
    "$ko_anno_file"

  echo "KO detailed annotation finished: ${base}"
done

END_TIME=$(date +%s)
TOTAL_ELAPSED=$((END_TIME - START_TIME))
TOTAL_HOURS=$((TOTAL_ELAPSED / 3600))
TOTAL_MINUTES=$(((TOTAL_ELAPSED % 3600) / 60))
TOTAL_SECONDS=$((TOTAL_ELAPSED % 60))

raw_count=$(find "$KEGG_DIR" -name "*_kegg_raw.txt" -type f | wc -l | xargs)
kegg_table_count=$(find "$KEGG_DIR" -name "*_kegg.txt" -type f | wc -l | xargs)
pathway_count=$(find "$KEGG_DIR" -name "*_kegg_pathway.txt" -type f | wc -l | xargs)
pathway_num_count=$(find "$KEGG_DIR" -name "*_kegg_pathway_num.txt" -type f | wc -l | xargs)
pathway_anno_count=$(find "$KEGG_DIR" -name "*_kegg_pathway_num_annotation.txt" -type f | wc -l | xargs)
pathway_pdf_count=$(find "$KEGG_DIR" -name "*_kegg_pathway_num_annotation.pdf" -type f | wc -l | xargs)
pathway_png_count=$(find "$KEGG_DIR" -name "*_kegg_pathway_num_annotation.png" -type f | wc -l | xargs)
ko_anno_count=$(find "$KEGG_DIR" -name "*_kegg_annotation.txt" -type f | wc -l | xargs)

echo ""
echo "==========================================="
echo "KEGG / KofamScan workflow completed"
echo "==========================================="
echo "Finished at: $(date '+%Y-%m-%d %H:%M:%S')"
echo ""
echo "Input FAA files:                 ${FAA_COUNT}"
echo "KofamScan newly processed:       ${KOFAM_RUN_COUNT}"
echo "KofamScan skipped existing:      ${KOFAM_SKIP_COUNT}"
echo "KofamScan failed/incomplete:     ${KOFAM_FAIL_COUNT}"
echo ""
echo "Output files:"
echo "  Raw KofamScan files:           ${raw_count}"
echo "  KO-gene tables:                ${kegg_table_count}"
echo "  KO-pathway mapping files:      ${pathway_count}"
echo "  Pathway count files:           ${pathway_num_count}"
echo "  Pathway annotation files:      ${pathway_anno_count}"
echo "  Pathway PDF plots:             ${pathway_pdf_count}"
echo "  Pathway PNG plots:             ${pathway_png_count}"
echo "  KO detailed annotation files:  ${ko_anno_count}"
echo ""
echo "Main output folder:"
echo "  ${KEGG_DIR}"
echo ""
echo "Log file:"
echo "  ${LOG_FILE}"
echo ""
echo "KofamScan time: ${KOFAM_HOURS} h ${KOFAM_MINUTES} min ${KOFAM_SECONDS} sec"
echo "Total time:     ${TOTAL_HOURS} h ${TOTAL_MINUTES} min ${TOTAL_SECONDS} sec"
echo "==========================================="
