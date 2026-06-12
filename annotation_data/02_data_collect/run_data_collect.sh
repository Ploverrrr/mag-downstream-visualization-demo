#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage:
  bash 02_data_collect/run_data_collect.sh \
    --project-root . \
    --analysis-root /path/to/test_analysis

Required:
  --project-root    Project root containing 01_annotation/
  --analysis-root   Analysis output root

Optional:
  --samples         Number of toy samples, default: 6
  --groups          Number of toy groups, default: 2
EOF
}

PROJECT_ROOT=""
ANALYSIS_ROOT=""
SAMPLES=6
GROUP_COUNT=2

while [[ $# -gt 0 ]]; do
  case "$1" in
    --project-root)
      PROJECT_ROOT="$2"
      shift 2
      ;;
    --analysis-root)
      ANALYSIS_ROOT="$2"
      shift 2
      ;;
    --samples)
      SAMPLES="$2"
      shift 2
      ;;
    --groups)
      GROUP_COUNT="$2"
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

if [[ -z "$PROJECT_ROOT" || -z "$ANALYSIS_ROOT" ]]; then
  usage
  exit 1
fi

PROJECT_ROOT="$(cd "$PROJECT_ROOT" && pwd)"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ANALYSIS_ROOT="$(mkdir -p "$ANALYSIS_ROOT" && cd "$ANALYSIS_ROOT" && pwd)"

ANNOTATION_ROOT="${PROJECT_ROOT}/01_annotation"
RESULT_DIR="${ANNOTATION_ROOT}/result"

KEGG_DIR="${RESULT_DIR}/kegg"
CAZY_DIR="${RESULT_DIR}/cazy"
COG_DIR="${RESULT_DIR}/cog"

DATA_DIR="${ANALYSIS_ROOT}/data"
LOG_DIR="${ANALYSIS_ROOT}/logs"
mkdir -p "$DATA_DIR" "$LOG_DIR"

LOG_FILE="${LOG_DIR}/data_collect.log"

{
  echo "==========================================="
  echo "MAG downstream data collection"
  echo "==========================================="
  echo "Project root:    $PROJECT_ROOT"
  echo "Annotation root: $ANNOTATION_ROOT"
  echo "Result dir:      $RESULT_DIR"
  echo "Analysis root:   $ANALYSIS_ROOT"
  echo "Data dir:        $DATA_DIR"
  echo "Toy samples:     $SAMPLES"
  echo "Toy groups:      $GROUP_COUNT"
  echo "Started at:      $(date '+%Y-%m-%d %H:%M:%S')"
  echo "==========================================="
  echo

  echo "[1] Collecting KEGG results"
  python3 "${SCRIPT_DIR}/scripts/01_collect_kegg_results.py" \
    --kegg-dir "$KEGG_DIR" \
    --output-dir "$DATA_DIR"

  echo
  echo "[2] Collecting CAZy results"
  python3 "${SCRIPT_DIR}/scripts/02_collect_cazy_results.py" \
    --cazy-dir "$CAZY_DIR" \
    --output-dir "$DATA_DIR"

  echo
  echo "[3] Collecting COG results"
  python3 "${SCRIPT_DIR}/scripts/03_collect_cog_results.py" \
    --cog-dir "$COG_DIR" \
    --output-dir "$DATA_DIR"

  echo
  echo "[4] Generating toy metadata"
  python3 "${SCRIPT_DIR}/scripts/04_generate_toy_metadata.py" \
    --data-dir "$DATA_DIR" \
    --samples "$SAMPLES" \
    --groups "$GROUP_COUNT"

  echo
  echo "[5] Building KEGG weighted matrix"
  python3 "${SCRIPT_DIR}/scripts/05_build_weighted_matrix.py" \
    --raw-counts "${DATA_DIR}/kegg_raw_counts.csv" \
    --abundance "${DATA_DIR}/abundance_demo.csv" \
    --design "${DATA_DIR}/design_demo.csv" \
    --output-dir "$DATA_DIR" \
    --prefix "kegg"

  echo
  echo "[6] Building CAZy weighted matrix"
  python3 "${SCRIPT_DIR}/scripts/05_build_weighted_matrix.py" \
    --raw-counts "${DATA_DIR}/cazy_raw_counts.csv" \
    --abundance "${DATA_DIR}/abundance_demo.csv" \
    --design "${DATA_DIR}/design_demo.csv" \
    --output-dir "$DATA_DIR" \
    --prefix "cazy"

  echo
  echo "[7] Building COG weighted matrix"
  python3 "${SCRIPT_DIR}/scripts/05_build_weighted_matrix.py" \
    --raw-counts "${DATA_DIR}/cog_raw_counts.csv" \
    --abundance "${DATA_DIR}/abundance_demo.csv" \
    --design "${DATA_DIR}/design_demo.csv" \
    --output-dir "$DATA_DIR" \
    --prefix "cog"

  echo
  echo "==========================================="
  echo "Data collection completed"
  echo "Finished at: $(date '+%Y-%m-%d %H:%M:%S')"
  echo
  echo "Output files:"
  find "$DATA_DIR" -maxdepth 1 -type f -name "*.csv" | sort
  echo
  echo "Log file:"
  echo "$LOG_FILE"
  echo "==========================================="
} 2>&1 | tee "$LOG_FILE"
