#!/bin/bash

set -euo pipefail

# ==========================================
# Prokka annotation and COG summary workflow
# ==========================================

START_TIME=$(date +%s)

# Directory containing this script and helper files
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# Project working directory
# Default: the directory where this script is called
WORK_DIR="$(pwd)"

# Input / output directories
BIN_DIR="${WORK_DIR}/bin_raw"
RESULT_DIR="${WORK_DIR}/result"
PROKKA_DIR="${RESULT_DIR}/prokka"
COG_DIR="${RESULT_DIR}/cog"
LOG_DIR="${RESULT_DIR}/logs"
TMP_DIR="${RESULT_DIR}/tmp"

# Number of CPU threads used by Prokka
THREADS=12

mkdir -p "$PROKKA_DIR" "$COG_DIR" "$LOG_DIR" "$TMP_DIR"

LOG_FILE="${LOG_DIR}/prokka_workflow.log"

# Save terminal output to log file as well
exec > >(tee -a "$LOG_FILE") 2>&1

echo "==========================================="
echo "Prokka annotation and COG summary workflow"
echo "==========================================="
echo "Started at:        $(date '+%Y-%m-%d %H:%M:%S')"
echo "Working directory: ${WORK_DIR}"
echo "Script directory:  ${SCRIPT_DIR}"
echo "Input bin folder:  ${BIN_DIR}"
echo "Result folder:     ${RESULT_DIR}"
echo "Prokka output:     ${PROKKA_DIR}"
echo "COG output:        ${COG_DIR}"
echo "Threads:           ${THREADS}"
echo "Log file:          ${LOG_FILE}"
echo "==========================================="
echo ""

# ---------- 0. Basic checks ----------
echo "[0] Checking required files and commands"

if ! command -v prokka >/dev/null 2>&1; then
  echo "Error: prokka was not found. Please activate the Prokka environment."
  exit 1
fi

if ! command -v Rscript >/dev/null 2>&1; then
  echo "Error: Rscript was not found. Please install or activate R."
  exit 1
fi

if [ ! -d "$BIN_DIR" ]; then
  echo "Error: input folder not found:"
  echo "$BIN_DIR"
  exit 1
fi

required_files=(
  "$SCRIPT_DIR/prokka_fun_count.R"
  "$SCRIPT_DIR/prokka_cog_annotation.R"
  "$SCRIPT_DIR/prokka_cog_count_annotation.R"
  "$SCRIPT_DIR/prokka_cog_count_annotation_bar.R"
  "$SCRIPT_DIR/cog_anno.txt"
  "$SCRIPT_DIR/cog_category.txt"
)

for f in "${required_files[@]}"; do
  if [ ! -f "$f" ]; then
    echo "Error: required file not found:"
    echo "$f"
    exit 1
  fi
done

GENOME_LIST="${TMP_DIR}/genome_files.txt"

find "$BIN_DIR" -maxdepth 1 \( -name "*.fa" -o -name "*.fasta" -o -name "*.fna" \) -type f | sort > "$GENOME_LIST"

GENOME_COUNT=$(wc -l < "$GENOME_LIST" | xargs)

if [ "$GENOME_COUNT" -eq 0 ]; then
  echo "Error: no input genome files found in:"
  echo "$BIN_DIR"
  echo "Expected extensions: .fa, .fasta, .fna"
  exit 1
fi

echo "Input genome files found: ${GENOME_COUNT}"
echo ""
echo "Note: this workflow extracts COG information from column 6 of Prokka .tsv files."
echo "Please check the .tsv header before formal analysis if your Prokka version or parameters differ."
echo ""

# ---------- 1. Run Prokka ----------
echo "[1] Running Prokka annotation"
echo ""

PROKKA_RUN_COUNT=0
PROKKA_SKIP_COUNT=0
PROKKA_FAIL_COUNT=0

while IFS= read -r genome; do
  [ -f "$genome" ] || continue

  file=$(basename "$genome")
  base="${file%.*}"

  if [ -d "$PROKKA_DIR/$base" ] && [ -f "$PROKKA_DIR/$base/$base.faa" ]; then
    echo "[Prokka] Skipped existing result: $base"
    PROKKA_SKIP_COUNT=$((PROKKA_SKIP_COUNT + 1))
    continue
  fi

  BIN_START_TIME=$(date +%s)
  echo "[Prokka] Start: $base at $(date '+%Y-%m-%d %H:%M:%S')"

  if prokka "$genome" \
    --outdir "$PROKKA_DIR/$base" \
    --prefix "$base" \
    --metagenome \
    --cpus "$THREADS" \
    --kingdom Bacteria \
    --centre X \
    --compliant; then

    BIN_END_TIME=$(date +%s)
    BIN_ELAPSED=$((BIN_END_TIME - BIN_START_TIME))
    BIN_MINUTES=$((BIN_ELAPSED / 60))
    BIN_SECONDS=$((BIN_ELAPSED % 60))

    if [ -f "$PROKKA_DIR/$base/$base.faa" ] && \
       [ -f "$PROKKA_DIR/$base/$base.gff" ] && \
       [ -f "$PROKKA_DIR/$base/$base.tsv" ]; then
      echo "[Prokka] Done: $base (${BIN_MINUTES} min ${BIN_SECONDS} sec)"
      PROKKA_RUN_COUNT=$((PROKKA_RUN_COUNT + 1))
    else
      echo "[Prokka] Warning: $base finished but expected .faa/.gff/.tsv files are incomplete."
      PROKKA_FAIL_COUNT=$((PROKKA_FAIL_COUNT + 1))
    fi

  else
    echo "[Prokka] Error: Prokka failed for $base"
    PROKKA_FAIL_COUNT=$((PROKKA_FAIL_COUNT + 1))
  fi

  echo ""
done < "$GENOME_LIST"

# ---------- 2. Collect Prokka output files ----------
echo "[2] Collecting Prokka TSV and GFF files"

mkdir -p "$PROKKA_DIR/prokka_out_table"
mkdir -p "$PROKKA_DIR/prokka_map"
mkdir -p "$PROKKA_DIR/prokka_map_table"

for dir in "$PROKKA_DIR"/*/; do
  [ -d "$dir" ] || continue

  fold=$(basename "${dir%/}")

  if [ "$fold" = "prokka_out_table" ] || \
     [ "$fold" = "prokka_map" ] || \
     [ "$fold" = "prokka_map_table" ]; then
    continue
  fi

  if [ -f "$PROKKA_DIR/$fold/$fold.tsv" ]; then
    cp "$PROKKA_DIR/$fold/$fold.tsv" "$PROKKA_DIR/prokka_out_table/"
  else
    echo "Warning: missing TSV for $fold"
  fi

  if [ -f "$PROKKA_DIR/$fold/$fold.gff" ]; then
    cp "$PROKKA_DIR/$fold/$fold.gff" "$PROKKA_DIR/prokka_map/"
  else
    echo "Warning: missing GFF for $fold"
  fi
done

# ---------- 3. Extract standard GFF feature table ----------
echo "[3] Extracting GFF feature tables"

for gff in "$PROKKA_DIR"/prokka_map/*.gff; do
  [ -f "$gff" ] || continue

  base=$(basename "$gff" .gff)
  output="$PROKKA_DIR/prokka_map_table/${base}.gff.txt"

  {
    echo -e "seqid\tsource\ttype\tstart\tend\tscore\tstrand\tphase\tattributes"
    awk -F'\t' 'NF==9 && $0 !~ /^#/' "$gff"
  } > "$output"
done

# ---------- 4. Summarize Prokka annotation ----------
echo "[4] Summarizing Prokka annotation"

if Rscript "$SCRIPT_DIR/prokka_fun_count.R" \
  "$PROKKA_DIR/prokka_out_table" \
  "$PROKKA_DIR/prokka_out_table.txt"; then
  echo "Prokka function summary finished."
else
  echo "Warning: prokka_fun_count.R failed."
fi

mv "$WORK_DIR"/*.Rout "$TMP_DIR/" 2>/dev/null || true

# ---------- 5. Extract COG information ----------
echo "[5] Extracting COG information"

for tsv in "$PROKKA_DIR"/prokka_out_table/*.tsv; do
  [ -f "$tsv" ] || continue

  file=$(basename "$tsv")
  base="${file%.tsv}"

  mkdir -p "$COG_DIR/$base"

  awk -F"\t" '{if($6 != "") printf("%s\t%s\n", $1, $6)}' "$tsv" \
    > "$COG_DIR/$base/${base}_cog.txt"

  echo "COG extracted: $base"
done

# ---------- 6. Annotate COG ----------
echo "[6] Annotating COG"

for dir in "$COG_DIR"/*/; do
  [ -d "$dir" ] || continue

  fold=$(basename "${dir%/}")

  if [ ! -s "$COG_DIR/$fold/${fold}_cog.txt" ]; then
    echo "Warning: empty or missing COG input for $fold, skipped."
    continue
  fi

  (
    cd "$COG_DIR/$fold"
    Rscript "$SCRIPT_DIR/prokka_cog_annotation.R" \
      "${fold}_cog.txt" \
      "$SCRIPT_DIR/cog_anno.txt" \
      "${fold}_cog_annotation.txt"
  )

  echo "COG annotated: $fold"
done

# ---------- 7. Summarize annotated COG ----------
echo "[7] Summarizing annotated COG"

for dir in "$COG_DIR"/*/; do
  [ -d "$dir" ] || continue

  fold=$(basename "${dir%/}")
  anno_file="$COG_DIR/$fold/${fold}_cog_annotation.txt"

  if [ ! -f "$anno_file" ]; then
    echo "Warning: COG annotation file missing for $fold, skipped."
    continue
  fi

  awk -F"\t" 'BEGIN{OFS="\t"}{if($6 != "NA") print $3}' "$anno_file" \
    | sed '1d' \
    | sort \
    | uniq -c \
    | awk 'BEGIN{OFS="\t"}{print $2,$1}' \
    > "$COG_DIR/$fold/${fold}_cog_sum.txt.tmp"

  echo -e "func\tCount" > "$COG_DIR/$fold/${fold}_cog_sum.txt"
  cat "$COG_DIR/$fold/${fold}_cog_sum.txt.tmp" >> "$COG_DIR/$fold/${fold}_cog_sum.txt"
  rm "$COG_DIR/$fold/${fold}_cog_sum.txt.tmp"

  echo "COG summarized: $fold"
done

# ---------- 8. Annotate COG category ----------
echo "[8] Annotating COG category"

for dir in "$COG_DIR"/*/; do
  [ -d "$dir" ] || continue

  fold=$(basename "${dir%/}")

  if [ ! -f "$COG_DIR/$fold/${fold}_cog_sum.txt" ]; then
    echo "Warning: COG summary file missing for $fold, skipped."
    continue
  fi

  (
    cd "$COG_DIR/$fold"
    Rscript "$SCRIPT_DIR/prokka_cog_count_annotation.R" \
      "${fold}_cog_sum.txt" \
      "$SCRIPT_DIR/cog_category.txt" \
      "${fold}_cog_sum_annotation.txt"
  )

  echo "COG category annotated: $fold"
done

# ---------- 9. Plot COG category ----------
echo "[9] Plotting COG category"

for dir in "$COG_DIR"/*/; do
  [ -d "$dir" ] || continue

  fold=$(basename "${dir%/}")

  if [ ! -f "$COG_DIR/$fold/${fold}_cog_sum_annotation.txt" ]; then
    echo "Warning: COG category annotation file missing for $fold, skipped."
    continue
  fi

  (
    cd "$COG_DIR/$fold"
    Rscript "$SCRIPT_DIR/prokka_cog_count_annotation_bar.R" \
      "${fold}_cog_sum_annotation.txt" \
      "${fold}_cog_sum_annotation.pdf"

    if command -v magick >/dev/null 2>&1 && [ -f "${fold}_cog_sum_annotation.pdf" ]; then
      magick -density 400 -quality 200 \
        "${fold}_cog_sum_annotation.pdf" \
        "${fold}_cog_sum_annotation.png"
    else
      echo "ImageMagick not found or PDF missing. PNG conversion skipped for $fold."
    fi
  )

  echo "COG plot finished: $fold"
done

# ---------- 10. Final summary ----------
END_TIME=$(date +%s)
ELAPSED=$((END_TIME - START_TIME))

HOURS=$((ELAPSED / 3600))
MINUTES=$(((ELAPSED % 3600) / 60))
SECONDS=$((ELAPSED % 60))

faa_count=$(find "$PROKKA_DIR" -mindepth 2 -maxdepth 2 -name "*.faa" -type f | wc -l | xargs)
gff_count=$(find "$PROKKA_DIR" -mindepth 2 -maxdepth 2 -name "*.gff" -type f | wc -l | xargs)
tsv_count=$(find "$PROKKA_DIR" -mindepth 2 -maxdepth 2 -name "*.tsv" -type f | wc -l | xargs)
cog_txt_count=$(find "$COG_DIR" -name "*_cog.txt" -type f | wc -l | xargs)
cog_pdf_count=$(find "$COG_DIR" -name "*_cog_sum_annotation.pdf" -type f | wc -l | xargs)
cog_png_count=$(find "$COG_DIR" -name "*_cog_sum_annotation.png" -type f | wc -l | xargs)

echo ""
echo "==========================================="
echo "Prokka workflow completed"
echo "==========================================="
echo "Finished at: $(date '+%Y-%m-%d %H:%M:%S')"
echo ""
echo "Input genomes:              ${GENOME_COUNT}"
echo "Prokka newly processed:     ${PROKKA_RUN_COUNT}"
echo "Prokka skipped existing:    ${PROKKA_SKIP_COUNT}"
echo "Prokka failed/incomplete:   ${PROKKA_FAIL_COUNT}"
echo ""
echo "Output files:"
echo "  FAA files:                ${faa_count}"
echo "  GFF files:                ${gff_count}"
echo "  TSV files:                ${tsv_count}"
echo "  COG extracted files:      ${cog_txt_count}"
echo "  COG PDF plots:            ${cog_pdf_count}"
echo "  COG PNG plots:            ${cog_png_count}"
echo ""
echo "Main output folders:"
echo "  ${PROKKA_DIR}"
echo "  ${COG_DIR}"
echo ""
echo "Log file:"
echo "  ${LOG_FILE}"
echo ""
echo "Total time: ${HOURS} h ${MINUTES} min ${SECONDS} sec"
echo "==========================================="