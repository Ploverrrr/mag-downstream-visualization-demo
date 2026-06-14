#!/bin/bash

set -euo pipefail

START_TIME=$(date +%s)

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
WORK_DIR="$(pwd)"

PROKKA_DIR="${WORK_DIR}/result/prokka"
CAZY_DIR="${WORK_DIR}/result/cazy"
LOG_DIR="${WORK_DIR}/result/logs"
TMP_DIR="${WORK_DIR}/result/tmp/cazy"

CAZY_DB_LEGACY="${SCRIPT_DIR}/CAZy/CAZyDB.07262023.dmnd"
CAZY_DB_CURRENT="${SCRIPT_DIR}/CAZy/CAZy.dmnd"
CAZY_DB="$CAZY_DB_LEGACY"

if [ ! -e "$CAZY_DB" ] && [ -e "$CAZY_DB_CURRENT" ]; then
  CAZY_DB="$CAZY_DB_CURRENT"
fi
COUNT_CAZY="${SCRIPT_DIR}/count_cazy.py"

CAZY_GROUP_R="${SCRIPT_DIR}/cazy_group.R"
CAZY_GROUP_HEATMAP_R="${SCRIPT_DIR}/cazy_group_pheatmap_boxplot.R"
CAZY_GROUP_PIE_R="${SCRIPT_DIR}/cazy_group_pie.R"
CAZY_GROUP_STACK_R="${SCRIPT_DIR}/cazy_group_stack.R"
CAZY_ALL_R="${SCRIPT_DIR}/cazy_all.R"
CAZY_ALL_PIE_R="${SCRIPT_DIR}/cazy_all_pie.R"

PARALLEL_JOBS=2
THREADS_PER_JOB=2

EVALUE="1e-5"
MAX_TARGET_SEQS=1

mkdir -p "$CAZY_DIR" "$LOG_DIR" "$TMP_DIR"

LOG_FILE="${LOG_DIR}/cazy_workflow.log"

exec > >(tee -a "$LOG_FILE") 2>&1

echo "==========================================="
echo "CAZy annotation workflow"
echo "==========================================="
echo "Started at:        $(date '+%Y-%m-%d %H:%M:%S')"
echo "Working directory: ${WORK_DIR}"
echo "Script directory:  ${SCRIPT_DIR}"
echo "Prokka directory:  ${PROKKA_DIR}"
echo "CAZy output:       ${CAZY_DIR}"
echo "CAZy database:     ${CAZY_DB}"
echo "Parallel jobs:     ${PARALLEL_JOBS}"
echo "Threads per job:   ${THREADS_PER_JOB}"
echo "E-value:           ${EVALUE}"
echo "Max target seqs:   ${MAX_TARGET_SEQS}"
echo "Log file:          ${LOG_FILE}"
echo "==========================================="
echo ""

echo "[0] Checking required files and commands"

if ! command -v diamond >/dev/null 2>&1; then
  echo "Error: diamond was not found. Please activate the CAZy environment."
  exit 1
fi

if ! command -v python3 >/dev/null 2>&1; then
  echo "Error: python3 was not found."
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
  "$CAZY_DB"
  "$COUNT_CAZY"
  "$CAZY_GROUP_R"
  "$CAZY_GROUP_HEATMAP_R"
  "$CAZY_GROUP_PIE_R"
  "$CAZY_GROUP_STACK_R"
  "$CAZY_ALL_R"
  "$CAZY_ALL_PIE_R"
)

for f in "${required_paths[@]}"; do
  if [ ! -e "$f" ]; then
    echo "Error: required file not found:"
    echo "$f"
    exit 1
  fi
done

echo "Checking required R packages"

Rscript -e 'library(ggplot2); library(reshape); library(pheatmap); library(RColorBrewer); cat("R packages OK\n")'

FAA_LIST="${TMP_DIR}/faa_files.txt"

find "$PROKKA_DIR" -mindepth 2 -maxdepth 2 -name "*.faa" -type f | sort > "$FAA_LIST"

FAA_COUNT=$(wc -l < "$FAA_LIST" | xargs)

if [ "$FAA_COUNT" -eq 0 ]; then
  echo "Error: no .faa files found in:"
  echo "$PROKKA_DIR"
  exit 1
fi

echo "Input .faa files found: ${FAA_COUNT}"
echo ""

echo "[1] Running DIAMOND blastp against CAZy database"

DIAMOND_RUN_COUNT=0
DIAMOND_SKIP_COUNT=0
DIAMOND_FAIL_COUNT=0

process_cazy() {
  faa_file="$1"

  base=$(basename "$faa_file" .faa)

  raw_file="${CAZY_DIR}/${base}.raw"
  clean_file="${CAZY_DIR}/${base}.clean"
  sum_file="${CAZY_DIR}/${base}.sum"

  if [ -s "$raw_file" ] && [ -s "$clean_file" ] && [ -s "$sum_file" ]; then
    echo "[CAZy] Skipped existing result: ${base}"
    return 10
  fi

  bin_start=$(date +%s)
  echo "[CAZy] Start: ${base} at $(date '+%Y-%m-%d %H:%M:%S')"

  if diamond blastp \
    --db "$CAZY_DB" \
    --query "$faa_file" \
    --out "$raw_file" \
    --outfmt 6 \
    --evalue "$EVALUE" \
    --max-target-seqs "$MAX_TARGET_SEQS" \
    --threads "$THREADS_PER_JOB"; then

    if [ ! -s "$raw_file" ]; then
      echo "Warning: DIAMOND finished but raw output is empty for ${base}."
      : > "$clean_file"
      {
        echo -e "entries\tgroup\tcount"
      } > "$sum_file"
    else
      {
        echo "CAZy_ID"
        awk '{
          subject=$2
          if (match(subject, /(AA[0-9]+|CBM[0-9]+|CE[0-9]+|GH[0-9]+|GT[0-9]+|PL[0-9]+)/)) {
            family=substr(subject, RSTART, RLENGTH)
            group=family
            gsub(/[0-9]/, "", group)
            print group
          }
        }' "$raw_file"
      } > "$clean_file"

      python3 "$COUNT_CAZY" "$raw_file" > "$sum_file"
    fi

    bin_end=$(date +%s)
    bin_elapsed=$((bin_end - bin_start))
    bin_minutes=$((bin_elapsed / 60))
    bin_seconds=$((bin_elapsed % 60))

    echo "[CAZy] Done: ${base} (${bin_minutes} min ${bin_seconds} sec)"
    return 0
  else
    echo "[CAZy] Error: DIAMOND failed for ${base}"
    return 1
  fi
}

export -f process_cazy
export CAZY_DIR CAZY_DB COUNT_CAZY THREADS_PER_JOB EVALUE MAX_TARGET_SEQS

DIAMOND_START_TIME=$(date +%s)

if [ "$PARALLEL_JOBS" -eq 1 ]; then
  while IFS= read -r faa_file; do
    if process_cazy "$faa_file"; then
      DIAMOND_RUN_COUNT=$((DIAMOND_RUN_COUNT + 1))
    else
      status=$?
      if [ "$status" -eq 10 ]; then
        DIAMOND_SKIP_COUNT=$((DIAMOND_SKIP_COUNT + 1))
      else
        DIAMOND_FAIL_COUNT=$((DIAMOND_FAIL_COUNT + 1))
      fi
    fi
  done < "$FAA_LIST"
else
  PARALLEL_LOG="${TMP_DIR}/parallel_cazy_status.tsv"
  rm -f "$PARALLEL_LOG"

  while IFS= read -r faa_file; do
    printf "%s\n" "$faa_file"
  done < "$FAA_LIST" | xargs -P "$PARALLEL_JOBS" -I {} bash -c '
    faa="$1"
    base=$(basename "$faa" .faa)
    if process_cazy "$faa"; then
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

  DIAMOND_RUN_COUNT=$(awk -F"\t" '$2=="run"{n++} END{print n+0}' "$PARALLEL_LOG")
  DIAMOND_SKIP_COUNT=$(awk -F"\t" '$2=="skip"{n++} END{print n+0}' "$PARALLEL_LOG")
  DIAMOND_FAIL_COUNT=$(awk -F"\t" '$2=="fail"{n++} END{print n+0}' "$PARALLEL_LOG")
fi

DIAMOND_END_TIME=$(date +%s)
DIAMOND_ELAPSED=$((DIAMOND_END_TIME - DIAMOND_START_TIME))
DIAMOND_HOURS=$((DIAMOND_ELAPSED / 3600))
DIAMOND_MINUTES=$(((DIAMOND_ELAPSED % 3600) / 60))
DIAMOND_SECONDS=$((DIAMOND_ELAPSED % 60))

echo ""
echo "DIAMOND step finished."
echo "Newly processed: ${DIAMOND_RUN_COUNT}"
echo "Skipped existing: ${DIAMOND_SKIP_COUNT}"
echo "Failed/incomplete: ${DIAMOND_FAIL_COUNT}"
echo "DIAMOND time: ${DIAMOND_HOURS} h ${DIAMOND_MINUTES} min ${DIAMOND_SECONDS} sec"
echo ""

echo "[2] Generating CAZy summary tables"

if ls "$CAZY_DIR"/*.clean >/dev/null 2>&1; then
  Rscript "$CAZY_GROUP_R" "$CAZY_DIR"
  echo "Generated: cazy_group.txt"
else
  echo "Warning: no .clean files found. Skipping cazy_group.R"
fi

if ls "$CAZY_DIR"/*.sum >/dev/null 2>&1; then
  Rscript "$CAZY_ALL_R" "$CAZY_DIR"
  echo "Generated: cazy_all.txt"
else
  echo "Warning: no .sum files found. Skipping cazy_all.R"
fi


run_r_plot_safe() {
  local script_path="$1"
  local work_dir="$2"
  local log_name="$3"

  echo "Running plot script: $(basename "$script_path")"

  if Rscript "$script_path" "$work_dir" > "${LOG_DIR}/${log_name}.log" 2>&1; then
    echo "Finished plot script: $(basename "$script_path")"
  else
    echo "Warning: plot script failed but workflow will continue: $(basename "$script_path")"
    echo "See log: ${LOG_DIR}/${log_name}.log"
    PLOT_FAIL_COUNT=$((PLOT_FAIL_COUNT + 1))
  fi
}

PLOT_FAIL_COUNT=0
echo "[3] Plotting CAZy results"
PLOT_FAIL_COUNT=0

run_r_plot_safe() {
  local script_path="$1"
  local work_dir="$2"
  local log_name="$3"

  echo "Running plot script: $(basename "$script_path")"

  if Rscript "$script_path" "$work_dir" > "${LOG_DIR}/${log_name}.log" 2>&1; then
    echo "Finished plot script: $(basename "$script_path")"
  else
    echo "Warning: plot script failed but workflow will continue: $(basename "$script_path")"
    echo "See log: ${LOG_DIR}/${log_name}.log"
    PLOT_FAIL_COUNT=$((PLOT_FAIL_COUNT + 1))
  fi
}

run_r_plot_safe "$SCRIPT_DIR/cazy_group_pheatmap_boxplot.R" "$CAZY_DIR" "cazy_group_pheatmap_boxplot"
run_r_plot_safe "$SCRIPT_DIR/cazy_group_pie.R" "$CAZY_DIR" "cazy_group_pie"
run_r_plot_safe "$SCRIPT_DIR/cazy_group_stack.R" "$CAZY_DIR" "cazy_group_stack"
run_r_plot_safe "$SCRIPT_DIR/cazy_all_pie.R" "$CAZY_DIR" "cazy_all_pie"

echo "Plotting step finished."
echo "Plot scripts failed: ${PLOT_FAIL_COUNT}"


echo "[4] Converting PDF plots to PNG"

if command -v magick >/dev/null 2>&1; then
  find "$CAZY_DIR" -name "*.pdf" -type f | while IFS= read -r pdf_file; do
    png_file="${pdf_file%.pdf}.png"
    if [ ! -s "$png_file" ]; then
      magick -density 400 -quality 200 "$pdf_file" "$png_file"
      echo "Converted: $png_file"
    fi
  done
elif command -v sips >/dev/null 2>&1; then
  find "$CAZY_DIR" -name "*.pdf" -type f | while IFS= read -r pdf_file; do
    png_file="${pdf_file%.pdf}.png"
    if [ ! -s "$png_file" ]; then
      sips -s format png "$pdf_file" --out "$png_file" >/dev/null 2>&1 || true
      if [ -s "$png_file" ]; then
        echo "Converted: $png_file"
      else
        echo "Warning: failed to convert with sips: $pdf_file"
      fi
    fi
  done
else
  echo "ImageMagick and sips were not found. PNG conversion skipped."
fi

END_TIME=$(date +%s)
TOTAL_ELAPSED=$((END_TIME - START_TIME))
TOTAL_HOURS=$((TOTAL_ELAPSED / 3600))
TOTAL_MINUTES=$(((TOTAL_ELAPSED % 3600) / 60))
TOTAL_SECONDS=$((TOTAL_ELAPSED % 60))

raw_count=$(find "$CAZY_DIR" -name "*.raw" -type f | wc -l | xargs)
clean_count=$(find "$CAZY_DIR" -name "*.clean" -type f | wc -l | xargs)
sum_count=$(find "$CAZY_DIR" -name "*.sum" -type f | wc -l | xargs)
pdf_count=$(find "$CAZY_DIR" -name "*.pdf" -type f | wc -l | xargs)
png_count=$(find "$CAZY_DIR" -name "*.png" -type f | wc -l | xargs)

echo ""
echo "==========================================="
echo "CAZy workflow completed"
echo "==========================================="
echo "Finished at: $(date '+%Y-%m-%d %H:%M:%S')"
echo ""
echo "Input FAA files:          ${FAA_COUNT}"
echo "DIAMOND newly processed:  ${DIAMOND_RUN_COUNT}"
echo "DIAMOND skipped existing: ${DIAMOND_SKIP_COUNT}"
echo "DIAMOND failed:           ${DIAMOND_FAIL_COUNT}"
echo ""
echo "Output files:"
echo "  DIAMOND raw files:      ${raw_count}"
echo "  CAZy clean files:       ${clean_count}"
echo "  CAZy sum files:         ${sum_count}"
echo "  PDF plots:              ${pdf_count}"
echo "  PNG plots:              ${png_count}"
echo ""
echo "Main output folder:"
echo "  ${CAZY_DIR}"
echo ""
echo "Log file:"
echo "  ${LOG_FILE}"
echo ""
echo "DIAMOND time: ${DIAMOND_HOURS} h ${DIAMOND_MINUTES} min ${DIAMOND_SECONDS} sec"
echo "Total time:   ${TOTAL_HOURS} h ${TOTAL_MINUTES} min ${TOTAL_SECONDS} sec"
echo "==========================================="
