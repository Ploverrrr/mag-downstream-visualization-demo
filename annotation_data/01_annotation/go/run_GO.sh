#!/bin/bash

set -euo pipefail

START_TIME=$(date +%s)

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
WORK_DIR="$(pwd)"

PROKKA_DIR="${WORK_DIR}/result/prokka"
GO_DIR="${WORK_DIR}/result/go"
LOG_DIR="${WORK_DIR}/result/logs"
TMP_ROOT="${WORK_DIR}/result/tmp/go"

EGGNOG_DB_DIR="${SCRIPT_DIR}/eggnog"
GO_ANNOTATION="${SCRIPT_DIR}/go.annotation.txt"

GO_ANNOTATION_R="${SCRIPT_DIR}/emapper_go_annotation.R"
GO_BAR_R="${SCRIPT_DIR}/emapper_go_bar.R"

PARALLEL_JOBS=1
THREADS_PER_JOB=4

mkdir -p "$GO_DIR" "$LOG_DIR" "$TMP_ROOT"

LOG_FILE="${LOG_DIR}/go_workflow.log"

exec > >(tee -a "$LOG_FILE") 2>&1

echo "==========================================="
echo "eggNOG-mapper / GO annotation workflow"
echo "==========================================="
echo "Started at:        $(date '+%Y-%m-%d %H:%M:%S')"
echo "Working directory: ${WORK_DIR}"
echo "Script directory:  ${SCRIPT_DIR}"
echo "Prokka directory:  ${PROKKA_DIR}"
echo "GO output:         ${GO_DIR}"
echo "eggNOG database:   ${EGGNOG_DB_DIR}"
echo "Parallel jobs:     ${PARALLEL_JOBS}"
echo "Threads per job:   ${THREADS_PER_JOB}"
echo "Log file:          ${LOG_FILE}"
echo "==========================================="
echo ""

echo "[0] Checking required files and commands"

if ! command -v emapper.py >/dev/null 2>&1; then
  echo "Error: emapper.py was not found. Please activate the eggNOG-mapper environment."
  exit 1
fi

if ! command -v diamond >/dev/null 2>&1; then
  echo "Error: diamond was not found."
  exit 1
fi

if ! command -v Rscript >/dev/null 2>&1; then
  echo "Error: Rscript was not found."
  exit 1
fi

if [ ! -d "$PROKKA_DIR" ]; then
  echo "Error: Prokka output directory not found:"
  echo "$PROKKA_DIR"
  exit 1
fi

required_paths=(
  "$EGGNOG_DB_DIR"
  "$EGGNOG_DB_DIR/eggnog.db"
  "$EGGNOG_DB_DIR/eggnog_proteins.dmnd"
  "$GO_ANNOTATION"
  "$GO_ANNOTATION_R"
  "$GO_BAR_R"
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

echo "[1] Running eggNOG-mapper"
echo ""

EMAPPER_RUN_COUNT=0
EMAPPER_SKIP_COUNT=0
EMAPPER_FAIL_COUNT=0

process_emapper() {
  faa_file="$1"

  base=$(basename "$faa_file" .faa)
  out_dir="${GO_DIR}/${base}"
  annotations_file="${out_dir}/${base}.emapper.annotations"

  mkdir -p "$out_dir"

  if [ -s "$annotations_file" ]; then
    echo "[eggNOG-mapper] Skipped existing result: ${base}"
    return 10
  fi

  bin_start=$(date +%s)
  echo "[eggNOG-mapper] Start: ${base} at $(date '+%Y-%m-%d %H:%M:%S')"

  if emapper.py \
    -i "$faa_file" \
    --itype proteins \
    --output_dir "$out_dir" \
    -o "$base" \
    --seed_ortholog_evalue 0.00001 \
    --data_dir "$EGGNOG_DB_DIR" \
    -m diamond \
    --cpu "$THREADS_PER_JOB" \
    --override; then

    bin_end=$(date +%s)
    bin_elapsed=$((bin_end - bin_start))
    bin_minutes=$((bin_elapsed / 60))
    bin_seconds=$((bin_elapsed % 60))

    if [ -s "$annotations_file" ]; then
      echo "[eggNOG-mapper] Done: ${base} (${bin_minutes} min ${bin_seconds} sec)"
      return 0
    else
      echo "[eggNOG-mapper] Warning: ${base} finished but annotation file is missing or empty."
      return 1
    fi
  else
    echo "[eggNOG-mapper] Error: failed for ${base}"
    return 1
  fi
}

export -f process_emapper
export GO_DIR EGGNOG_DB_DIR THREADS_PER_JOB

EMAPPER_START_TIME=$(date +%s)

if [ "$PARALLEL_JOBS" -eq 1 ]; then
  while IFS= read -r faa_file; do
    if process_emapper "$faa_file"; then
      EMAPPER_RUN_COUNT=$((EMAPPER_RUN_COUNT + 1))
    else
      status=$?
      if [ "$status" -eq 10 ]; then
        EMAPPER_SKIP_COUNT=$((EMAPPER_SKIP_COUNT + 1))
      else
        EMAPPER_FAIL_COUNT=$((EMAPPER_FAIL_COUNT + 1))
      fi
    fi
  done < "$FAA_LIST"
else
  PARALLEL_LOG="${TMP_ROOT}/parallel_emapper_status.tsv"
  rm -f "$PARALLEL_LOG"

  while IFS= read -r faa_file; do
    printf "%s\n" "$faa_file"
  done < "$FAA_LIST" | xargs -P "$PARALLEL_JOBS" -I {} bash -c '
    faa="$1"
    base=$(basename "$faa" .faa)
    if process_emapper "$faa"; then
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

  EMAPPER_RUN_COUNT=$(awk -F"\t" '$2=="run"{n++} END{print n+0}' "$PARALLEL_LOG")
  EMAPPER_SKIP_COUNT=$(awk -F"\t" '$2=="skip"{n++} END{print n+0}' "$PARALLEL_LOG")
  EMAPPER_FAIL_COUNT=$(awk -F"\t" '$2=="fail"{n++} END{print n+0}' "$PARALLEL_LOG")
fi

EMAPPER_END_TIME=$(date +%s)
EMAPPER_ELAPSED=$((EMAPPER_END_TIME - EMAPPER_START_TIME))
EMAPPER_HOURS=$((EMAPPER_ELAPSED / 3600))
EMAPPER_MINUTES=$(((EMAPPER_ELAPSED % 3600) / 60))
EMAPPER_SECONDS=$((EMAPPER_ELAPSED % 60))

echo ""
echo "eggNOG-mapper step finished."
echo "Newly processed: ${EMAPPER_RUN_COUNT}"
echo "Skipped existing: ${EMAPPER_SKIP_COUNT}"
echo "Failed/incomplete: ${EMAPPER_FAIL_COUNT}"
echo "eggNOG-mapper time: ${EMAPPER_HOURS} h ${EMAPPER_MINUTES} min ${EMAPPER_SECONDS} sec"
echo ""

echo "[2] Extracting GO terms"

for out_dir in "$GO_DIR"/*; do
  [ -d "$out_dir" ] || continue

  base=$(basename "$out_dir")
  annotations_file="${out_dir}/${base}.emapper.annotations"
  go_gene_file="${out_dir}/${base}_go_gene.txt"

  if [ ! -s "$annotations_file" ]; then
    echo "Warning: eggNOG annotation file missing or empty for ${base}, skipped."
    continue
  fi

  if [ -s "$go_gene_file" ]; then
    echo "Skipped existing GO-gene table: ${base}"
    continue
  fi

  header_line=$(grep -n "^#query" "$annotations_file" | tail -n 1 | cut -d: -f1 || true)

  if [ -z "$header_line" ]; then
    echo "Warning: header line starting with #query not found for ${base}, skipped."
    continue
  fi

  header=$(sed -n "${header_line}p" "$annotations_file" | sed 's/^#//')
  go_col=$(printf "%s\n" "$header" | awk -F"\t" '{
    for(i=1;i<=NF;i++){
      if($i=="GOs" || $i=="GO_terms" || $i=="GO"){
        print i
        exit
      }
    }
  }')

  if [ -z "$go_col" ]; then
    echo "Warning: GO column not found in emapper annotation for ${base}, skipped."
    continue
  fi

  {
    echo -e "gene_id\tGO"
    awk -F"\t" -v go_col="$go_col" 'BEGIN{OFS="\t"} $0 !~ /^#/ && $go_col != "" && $go_col != "-" {
      n=split($go_col, gos, ",")
      for(i=1;i<=n;i++){
        g=gos[i]
        gsub(/^ +| +$/, "", g)
        if(g != "" && g != "-"){
          print $1, g
        }
      }
    }' "$annotations_file"
  } > "$go_gene_file"

  echo "GO-gene table finished: ${base}"
done

echo "[3] Counting GO terms"

for out_dir in "$GO_DIR"/*; do
  [ -d "$out_dir" ] || continue

  base=$(basename "$out_dir")
  go_gene_file="${out_dir}/${base}_go_gene.txt"
  go_count_file="${out_dir}/${base}_go_count.txt"

  if [ ! -s "$go_gene_file" ]; then
    echo "Warning: GO-gene table missing or empty for ${base}, skipped."
    continue
  fi

  if [ -s "$go_count_file" ]; then
    echo "Skipped existing GO count table: ${base}"
    continue
  fi

  awk -F"\t" 'NR>1 && $2 != "" {print $2}' "$go_gene_file" \
    | sort \
    | uniq -c \
    | awk 'BEGIN{OFS="\t"}{print $2,$1}' \
    | sort -t $'\t' -k2,2nr \
    > "${go_count_file}.tmp"

  {
    echo -e "GO\tCount"
    cat "${go_count_file}.tmp"
  } > "$go_count_file"

  rm -f "${go_count_file}.tmp"

  echo "GO count table finished: ${base}"
done

echo "[4] Annotating GO terms"

for out_dir in "$GO_DIR"/*; do
  [ -d "$out_dir" ] || continue

  base=$(basename "$out_dir")
  go_count_file="${out_dir}/${base}_go_count.txt"
  go_anno_file="${out_dir}/${base}_go_annotation.txt"

  if [ ! -s "$go_count_file" ]; then
    echo "Warning: GO count table missing or empty for ${base}, skipped."
    continue
  fi

  if [ -s "$go_anno_file" ]; then
    echo "Skipped existing GO annotation table: ${base}"
    continue
  fi

  Rscript "$GO_ANNOTATION_R" \
    "$go_count_file" \
    "$GO_ANNOTATION" \
    "$go_anno_file"

  echo "GO annotation finished: ${base}"
done

echo "[5] Plotting GO annotation"

for out_dir in "$GO_DIR"/*; do
  [ -d "$out_dir" ] || continue

  base=$(basename "$out_dir")
  go_anno_file="${out_dir}/${base}_go_annotation.txt"
  go_pdf_file="${out_dir}/${base}_go_annotation.pdf"
  go_png_file="${out_dir}/${base}_go_annotation.png"

  if [ ! -s "$go_anno_file" ]; then
    echo "Warning: GO annotation table missing or empty for ${base}, skipped."
    continue
  fi

  if [ -s "$go_pdf_file" ]; then
    echo "Skipped existing GO plot: ${base}"
    continue
  fi

  Rscript "$GO_BAR_R" \
    "$go_anno_file" \
    "$go_pdf_file"

  if command -v magick >/dev/null 2>&1 && [ -s "$go_pdf_file" ]; then
    magick -density 400 -quality 200 "$go_pdf_file" "$go_png_file"
  else
    echo "ImageMagick not found or PDF missing. PNG conversion skipped for ${base}."
  fi

  echo "GO plot finished: ${base}"
done

END_TIME=$(date +%s)
TOTAL_ELAPSED=$((END_TIME - START_TIME))
TOTAL_HOURS=$((TOTAL_ELAPSED / 3600))
TOTAL_MINUTES=$(((TOTAL_ELAPSED % 3600) / 60))
TOTAL_SECONDS=$((TOTAL_ELAPSED % 60))

emapper_count=$(find "$GO_DIR" -name "*.emapper.annotations" -type f | wc -l | xargs)
go_gene_count=$(find "$GO_DIR" -name "*_go_gene.txt" -type f | wc -l | xargs)
go_count_count=$(find "$GO_DIR" -name "*_go_count.txt" -type f | wc -l | xargs)
go_anno_count=$(find "$GO_DIR" -name "*_go_annotation.txt" -type f | wc -l | xargs)
go_pdf_count=$(find "$GO_DIR" -name "*_go_annotation.pdf" -type f | wc -l | xargs)
go_png_count=$(find "$GO_DIR" -name "*_go_annotation.png" -type f | wc -l | xargs)

echo ""
echo "==========================================="
echo "eggNOG-mapper / GO workflow completed"
echo "==========================================="
echo "Finished at: $(date '+%Y-%m-%d %H:%M:%S')"
echo ""
echo "Input FAA files:             ${FAA_COUNT}"
echo "eggNOG newly processed:      ${EMAPPER_RUN_COUNT}"
echo "eggNOG skipped existing:     ${EMAPPER_SKIP_COUNT}"
echo "eggNOG failed/incomplete:    ${EMAPPER_FAIL_COUNT}"
echo ""
echo "Output files:"
echo "  emapper annotations:       ${emapper_count}"
echo "  GO-gene tables:            ${go_gene_count}"
echo "  GO count tables:           ${go_count_count}"
echo "  GO annotation tables:      ${go_anno_count}"
echo "  GO PDF plots:              ${go_pdf_count}"
echo "  GO PNG plots:              ${go_png_count}"
echo ""
echo "Main output folder:"
echo "  ${GO_DIR}"
echo ""
echo "Log file:"
echo "  ${LOG_FILE}"
echo ""
echo "eggNOG-mapper time: ${EMAPPER_HOURS} h ${EMAPPER_MINUTES} min ${EMAPPER_SECONDS} sec"
echo "Total time:         ${TOTAL_HOURS} h ${TOTAL_MINUTES} min ${TOTAL_SECONDS} sec"
echo "==========================================="
