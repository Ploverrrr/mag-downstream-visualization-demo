#!/bin/bash

set -euo pipefail

START_TIME=$(date +%s)

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
WORK_DIR="$(pwd)"

PROKKA_DIR="${WORK_DIR}/result/prokka"
PHYLO_DIR="${WORK_DIR}/result/phylo"
CIRCOS_DIR="${WORK_DIR}/result/circos"
LOG_DIR="${WORK_DIR}/result/logs"
TMP_DIR="${WORK_DIR}/result/tmp/phylo_circos"
PHYLO_DATABASES_DIR="${WORK_DIR}/phylophlan_databases"

TREE_R="${SCRIPT_DIR}/tree_bins_circ.R"
CONF_CHR_R="${SCRIPT_DIR}/conf.chr.R"
CIRCOS_CONF="${SCRIPT_DIR}/circos.conf"
SUPER_CFG="${SCRIPT_DIR}/supermatrix_aa.cfg"

THREADS=8
PHYLO_DB="phylophlan"

mkdir -p "$PHYLO_DIR" "$CIRCOS_DIR" "$LOG_DIR" "$TMP_DIR"

LOG_FILE="${LOG_DIR}/phylo_circos_workflow.log"
exec > >(tee -a "$LOG_FILE") 2>&1

echo "==========================================="
echo "PhyloPhlAn / Circos workflow"
echo "==========================================="
echo "Started at:        $(date '+%Y-%m-%d %H:%M:%S')"
echo "Working directory: ${WORK_DIR}"
echo "Script directory:  ${SCRIPT_DIR}"
echo "Prokka directory:  ${PROKKA_DIR}"
echo "Phylo output:      ${PHYLO_DIR}"
echo "Circos output:     ${CIRCOS_DIR}"
echo "Phylo databases:   ${PHYLO_DATABASES_DIR}"
echo "Threads:           ${THREADS}"
echo "Log file:          ${LOG_FILE}"
echo "==========================================="
echo ""

echo "[0] Checking required files and commands"

if ! command -v Rscript >/dev/null 2>&1; then
  echo "Error: Rscript was not found."
  exit 1
fi

if ! command -v circos >/dev/null 2>&1; then
  echo "Error: circos was not found."
  exit 1
fi

if [ ! -d "$PROKKA_DIR" ]; then
  echo "Error: Prokka output directory not found:"
  echo "$PROKKA_DIR"
  exit 1
fi

for f in "$CONF_CHR_R" "$CIRCOS_CONF"; do
  if [ ! -e "$f" ]; then
    echo "Error: required file not found:"
    echo "$f"
    exit 1
  fi
done

FAA_LIST="${TMP_DIR}/faa_files.txt"
GFF_LIST="${TMP_DIR}/gff_files.txt"

find "$PROKKA_DIR" -mindepth 2 -maxdepth 2 -path "$PROKKA_DIR/bin.*/*.faa" -type f | sort > "$FAA_LIST"
find "$PROKKA_DIR" -mindepth 2 -maxdepth 2 -path "$PROKKA_DIR/bin.*/*.gff" -type f | sort > "$GFF_LIST"

FAA_COUNT=$(wc -l < "$FAA_LIST" | xargs)
GFF_COUNT=$(wc -l < "$GFF_LIST" | xargs)

echo "Input .faa files found: ${FAA_COUNT}"
echo "Input .gff files found: ${GFF_COUNT}"
echo ""

echo "[1] Preparing PhyloPhlAn input"

PHYLO_INPUT_DIR="${PHYLO_DIR}/input_faa"
PHYLO_OUTPUT_DIR="${PHYLO_DIR}/output_phylo"

rm -rf "$PHYLO_INPUT_DIR"
mkdir -p "$PHYLO_INPUT_DIR"

while IFS= read -r faa_file; do
  [ -s "$faa_file" ] || continue
  cp "$faa_file" "$PHYLO_INPUT_DIR/"
done < "$FAA_LIST"

COPIED_FAA_COUNT=$(find "$PHYLO_INPUT_DIR" -name "*.faa" -type f | wc -l | xargs)

echo "Copied .faa files: ${COPIED_FAA_COUNT}"
echo ""

echo "[2] Running PhyloPhlAn tree construction"

TREE_FILE_FINAL="${PHYLO_DIR}/tree.nwk"

if [ -s "$TREE_FILE_FINAL" ]; then
  echo "Skipped PhyloPhlAn: existing tree found at $TREE_FILE_FINAL"
  PHYLO_STATUS="skipped_existing"
else

PHYLO_STATUS="skipped"
TREE_FILE_FINAL="${PHYLO_DIR}/tree.nwk"

if [ "$COPIED_FAA_COUNT" -lt 3 ]; then
  echo "Skipped PhyloPhlAn: only ${COPIED_FAA_COUNT} .faa files found."
  echo "At least 3 genomes are recommended for tree construction."
else
  if ! command -v phylophlan >/dev/null 2>&1; then
    echo "Warning: phylophlan was not found. Tree construction skipped."
    PHYLO_STATUS="skipped_no_phylophlan"
  else
    rm -rf "$PHYLO_OUTPUT_DIR"

    CONFIG_OPT=()
    if [ -f "$SUPER_CFG" ]; then
      CONFIG_OPT=(-f "$SUPER_CFG")
    fi

    echo "Running PhyloPhlAn with ${COPIED_FAA_COUNT} genomes."

    if phylophlan \
      -i "$PHYLO_INPUT_DIR" \
      -d "$PHYLO_DB" \
      --diversity high \
      -o "$PHYLO_OUTPUT_DIR" \
      "${CONFIG_OPT[@]}" \
      --databases_folder "$PHYLO_DATABASES_DIR" \
      --configs_folder "$SCRIPT_DIR" \
      --nproc "$THREADS" \
      > "${PHYLO_DIR}/phylophlan.log" 2>&1; then

      PHYLO_STATUS="completed"
      echo "PhyloPhlAn finished."
    else
      PHYLO_STATUS="failed"
      echo "Warning: PhyloPhlAn failed. See ${PHYLO_DIR}/phylophlan.log"
    fi

    TREE_FOUND=$(find "$PHYLO_OUTPUT_DIR" \( -name "*.tre" -o -name "*bestTree*" -o -name "RAxML_*" \) 2>/dev/null | head -n 1 || true)

    if [ -n "$TREE_FOUND" ]; then
      cp "$TREE_FOUND" "$TREE_FILE_FINAL"

      {
        echo -e "bin\tPhylum"
        find "$PHYLO_INPUT_DIR" -name "*.faa" -type f \
          | xargs -n 1 basename \
          | sed 's/\.faa$//' \
          | awk 'BEGIN{OFS="\t"}{print $1,"Unknown"}'
      } > "${PHYLO_DIR}/map.txt"

      if [ -f "$TREE_R" ]; then
        (
          cd "$PHYLO_DIR"
          Rscript "$TREE_R" > tree_bins_circ.log 2>&1 || true

          if [ -s "tree_bins.pdf" ] && command -v magick >/dev/null 2>&1; then
            magick -density 400 -quality 200 tree_bins.pdf tree_bins.png || true
          fi
        )
      fi
    else
      echo "No tree file detected. Tree plotting skipped."
    fi
  fi
fi

echo ""
fi

# Plot tree if tree.nwk is available. This step is non-fatal.
if [ -s "$TREE_FILE_FINAL" ] && [ -f "$TREE_R" ]; then
  echo "Plotting PhyloPhlAn tree"
  if Rscript "$TREE_R" "$PHYLO_DIR" > "${PHYLO_DIR}/tree_bins_circ.log" 2>&1; then
    echo "Tree plot generated."
    if [ -s "${PHYLO_DIR}/tree_bins.pdf" ] && command -v magick >/dev/null 2>&1; then
      magick "${PHYLO_DIR}/tree_bins.pdf" "${PHYLO_DIR}/tree_bins.png" || true
    elif [ -s "${PHYLO_DIR}/tree_bins.pdf" ] && command -v sips >/dev/null 2>&1; then
      sips -s format png "${PHYLO_DIR}/tree_bins.pdf" --out "${PHYLO_DIR}/tree_bins.png" >/dev/null 2>&1 || true
    fi
  else
    echo "Warning: tree plotting failed but workflow will continue. See ${PHYLO_DIR}/tree_bins_circ.log"
  fi
fi

echo "[3] Preparing Circos input from Prokka GFF files"

if [ "$GFF_COUNT" -eq 0 ]; then
  echo "No .gff files found. Circos skipped."
else
  mkdir -p "${CIRCOS_DIR}/Figure"

  while IFS= read -r gff_file; do
    [ -s "$gff_file" ] || continue

    base=$(basename "$gff_file" .gff)
    bin_dir="${CIRCOS_DIR}/${base}"

    rm -rf "$bin_dir"
    mkdir -p "$bin_dir"

    awk -F"\t" 'BEGIN{OFS="\t"} $0 !~ /^#/ && NF >= 9 {print}' "$gff_file" > "${bin_dir}/bin.gene"

    grep '^##sequence-region' "$gff_file" \
      | awk 'BEGIN{OFS="\t"; print "contig", "start", "end"} {print $2, $3, $4}' \
      > "${bin_dir}/bin.contig"

    awk -F"\t" 'BEGIN{OFS="\t"} $3=="CDS" && $7=="+" {print $1,$4,$5,$7}' "${bin_dir}/bin.gene" > "${bin_dir}/bin.positive.cds"
    awk -F"\t" 'BEGIN{OFS="\t"} $3=="CDS" && $7=="-" {print $1,$4,$5,$7}' "${bin_dir}/bin.gene" > "${bin_dir}/bin.negative.cds"
    awk -F"\t" 'BEGIN{OFS="\t"} $3=="tRNA" {print $1,$4,$5,$3}' "${bin_dir}/bin.gene" > "${bin_dir}/bin.tRNA"
    awk -F"\t" 'BEGIN{OFS="\t"} $3=="rRNA" {print $1,$4,$5,$3}' "${bin_dir}/bin.gene" > "${bin_dir}/bin.rRNA"
    awk -F"\t" 'BEGIN{OFS="\t"} $3=="tmRNA" {print $1,$4,$5,$3}' "${bin_dir}/bin.gene" > "${bin_dir}/bin.tmRNA"

    # Optional tracks expected by circos.conf.
    # Empty files prevent Circos from failing when a track has no data in the public test dataset.
    : > "${bin_dir}/bin.cazy.GH"
    : > "${bin_dir}/bin.cazy.GT"
    : > "${bin_dir}/bin.cazy.CE"
    : > "${bin_dir}/bin.cazy.PL"
    : > "${bin_dir}/bin.cazy.CBM"
    : > "${bin_dir}/bin.cazy.AA"
    : > "${bin_dir}/bin.gc.big"
    : > "${bin_dir}/bin.gc.small"
    : > "${bin_dir}/bin.gc.skew.positive"
    : > "${bin_dir}/bin.gc.skew.negative"

    (
      cd "$bin_dir"
      Rscript "$CONF_CHR_R" > conf.chr.log 2>&1 || true
    )

    if [ ! -s "${bin_dir}/bin.karyotype" ]; then
      echo "Warning: bin.karyotype was not generated for ${base}. Check ${bin_dir}/conf.chr.log"
    fi

    echo "Prepared Circos input: ${base}"
  done < "$GFF_LIST"
fi

echo ""

echo "[4] Running Circos"

CIRCOS_RUN_COUNT=0
CIRCOS_FAIL_COUNT=0
CIRCOS_SKIP_COUNT=0

for bin_dir in "$CIRCOS_DIR"/*; do
  [ -d "$bin_dir" ] || continue

  bin_name=$(basename "$bin_dir")

  if [ "$bin_name" = "Figure" ]; then
    continue
  fi

  output_pdf="${CIRCOS_DIR}/Figure/${bin_name}.circos.pdf"
  output_png="${CIRCOS_DIR}/Figure/${bin_name}.circos.png"

  if [ -s "$output_pdf" ] || [ -s "$output_png" ]; then
    echo "Skipped existing Circos plot: ${bin_name}"
    CIRCOS_SKIP_COUNT=$((CIRCOS_SKIP_COUNT + 1))
    continue
  fi

  (
    cd "$bin_dir"
    circos \
      -conf "$CIRCOS_CONF" \
      -outputdir "${CIRCOS_DIR}/Figure" \
      -outputfile "${bin_name}.circos" \
      > circos.log 2>&1
  )

  if [ -s "$output_pdf" ] || [ -s "$output_png" ]; then
    echo "Circos finished: ${bin_name}"
    CIRCOS_RUN_COUNT=$((CIRCOS_RUN_COUNT + 1))
  else
    echo "Warning: Circos failed or produced no PDF/PNG for ${bin_name}. See ${bin_dir}/circos.log"
    CIRCOS_FAIL_COUNT=$((CIRCOS_FAIL_COUNT + 1))
  fi
done

echo ""

echo "[5] Converting PDF plots to PNG"

if command -v magick >/dev/null 2>&1; then
  find "$PHYLO_DIR" "$CIRCOS_DIR" -name "*.pdf" -type f | while IFS= read -r pdf_file; do
    png_file="${pdf_file%.pdf}.png"
    if [ ! -s "$png_file" ]; then
      magick -density 400 -quality 200 "$pdf_file" "$png_file" || true
      if [ -s "$png_file" ]; then
        echo "Converted: $png_file"
      fi
    fi
  done
else
  echo "ImageMagick not found. PNG conversion skipped."
fi

END_TIME=$(date +%s)
TOTAL_ELAPSED=$((END_TIME - START_TIME))
TOTAL_HOURS=$((TOTAL_ELAPSED / 3600))
TOTAL_MINUTES=$(((TOTAL_ELAPSED % 3600) / 60))
TOTAL_SECONDS=$((TOTAL_ELAPSED % 60))

phylo_pdf_count=$(find "$PHYLO_DIR" -name "*.pdf" -type f 2>/dev/null | wc -l | xargs)
phylo_png_count=$(find "$PHYLO_DIR" -name "*.png" -type f 2>/dev/null | wc -l | xargs)
circos_pdf_count=$(find "$CIRCOS_DIR" -name "*.pdf" -type f 2>/dev/null | wc -l | xargs)
circos_png_count=$(find "$CIRCOS_DIR" -name "*.png" -type f 2>/dev/null | wc -l | xargs)

echo ""
echo "==========================================="
echo "PhyloPhlAn / Circos workflow completed"
echo "==========================================="
echo "Finished at: $(date '+%Y-%m-%d %H:%M:%S')"
echo ""
echo "Input FAA files:          ${FAA_COUNT}"
echo "Input GFF files:          ${GFF_COUNT}"
echo "PhyloPhlAn status:        ${PHYLO_STATUS}"
echo ""
echo "Circos:"
echo "  Newly plotted:          ${CIRCOS_RUN_COUNT}"
echo "  Skipped existing:       ${CIRCOS_SKIP_COUNT}"
echo "  Failed/no output:       ${CIRCOS_FAIL_COUNT}"
echo ""
echo "Output files:"
echo "  Phylo PDF plots:        ${phylo_pdf_count}"
echo "  Phylo PNG plots:        ${phylo_png_count}"
echo "  Circos PDF plots:       ${circos_pdf_count}"
echo "  Circos PNG plots:       ${circos_png_count}"
echo ""
echo "Main output folders:"
echo "  ${PHYLO_DIR}"
echo "  ${CIRCOS_DIR}"
echo ""
echo "Log file:"
echo "  ${LOG_FILE}"
echo ""
echo "Total time: ${TOTAL_HOURS} h ${TOTAL_MINUTES} min ${TOTAL_SECONDS} sec"
echo "==========================================="
