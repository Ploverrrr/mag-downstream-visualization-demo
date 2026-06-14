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
  --abundance-file  User-provided MAG abundance table: mag_id + sample columns
  --design-file     User-provided sample design table: sample_id, group
  --skip-weighted   Only collect raw annotation count tables; do not build weighted matrices

If --abundance-file and --design-file are not provided, the wrapper generates
public-safe demo metadata for visualization testing.
EOF
}

PROJECT_ROOT=""
ANALYSIS_ROOT=""
SAMPLES=6
GROUP_COUNT=2
ABUNDANCE_FILE=""
DESIGN_FILE=""
SKIP_WEIGHTED=0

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
    --abundance-file)
      ABUNDANCE_FILE="$2"
      shift 2
      ;;
    --design-file)
      DESIGN_FILE="$2"
      shift 2
      ;;
    --skip-weighted)
      SKIP_WEIGHTED=1
      shift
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

if [[ -n "$ABUNDANCE_FILE" && -z "$DESIGN_FILE" ]] || [[ -z "$ABUNDANCE_FILE" && -n "$DESIGN_FILE" ]]; then
  echo "Error: --abundance-file and --design-file must be provided together."
  exit 1
fi

PROJECT_ROOT="$(cd "$PROJECT_ROOT" && pwd)"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ANALYSIS_ROOT="$(mkdir -p "$ANALYSIS_ROOT" && cd "$ANALYSIS_ROOT" && pwd)"

if [[ -n "$ABUNDANCE_FILE" ]]; then
  ABUNDANCE_FILE="$(cd "$(dirname "$ABUNDANCE_FILE")" && pwd)/$(basename "$ABUNDANCE_FILE")"
  DESIGN_FILE="$(cd "$(dirname "$DESIGN_FILE")" && pwd)/$(basename "$DESIGN_FILE")"

  if [[ ! -s "$ABUNDANCE_FILE" ]]; then
    echo "Error: abundance file not found or empty: $ABUNDANCE_FILE"
    exit 1
  fi

  if [[ ! -s "$DESIGN_FILE" ]]; then
    echo "Error: design file not found or empty: $DESIGN_FILE"
    exit 1
  fi
fi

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
  if [[ -n "$ABUNDANCE_FILE" ]]; then
    echo "Metadata mode:   user-provided abundance/design"
    echo "Abundance file:  $ABUNDANCE_FILE"
    echo "Design file:     $DESIGN_FILE"
  elif [[ "$SKIP_WEIGHTED" -eq 1 ]]; then
    echo "Metadata mode:   skipped"
  else
    echo "Metadata mode:   public-safe demo"
    echo "Toy samples:     $SAMPLES"
    echo "Toy groups:      $GROUP_COUNT"
  fi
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

  if [[ "$SKIP_WEIGHTED" -eq 1 ]]; then
    echo
    echo "[4] Skipping metadata and weighted matrices"
  else
    if [[ -n "$ABUNDANCE_FILE" ]]; then
      WEIGHT_ABUNDANCE_FILE="$ABUNDANCE_FILE"
      WEIGHT_DESIGN_FILE="$DESIGN_FILE"
      echo
      echo "[4] Using user-provided abundance and design tables"
    else
      echo
      echo "[4] Generating public-safe demo metadata"
      python3 "${SCRIPT_DIR}/scripts/04_generate_toy_metadata.py" \
        --data-dir "$DATA_DIR" \
        --samples "$SAMPLES" \
        --groups "$GROUP_COUNT"
      WEIGHT_ABUNDANCE_FILE="${DATA_DIR}/abundance_demo.csv"
      WEIGHT_DESIGN_FILE="${DATA_DIR}/design_demo.csv"
    fi

    echo
    echo "[5] Building KEGG weighted matrix"
    python3 "${SCRIPT_DIR}/scripts/05_build_weighted_matrix.py" \
      --raw-counts "${DATA_DIR}/kegg_raw_counts.csv" \
      --abundance "$WEIGHT_ABUNDANCE_FILE" \
      --design "$WEIGHT_DESIGN_FILE" \
      --output-dir "$DATA_DIR" \
      --prefix "kegg"

    echo
    echo "[6] Building CAZy weighted matrix"
    python3 "${SCRIPT_DIR}/scripts/05_build_weighted_matrix.py" \
      --raw-counts "${DATA_DIR}/cazy_raw_counts.csv" \
      --abundance "$WEIGHT_ABUNDANCE_FILE" \
      --design "$WEIGHT_DESIGN_FILE" \
      --output-dir "$DATA_DIR" \
      --prefix "cazy"

    echo
    echo "[7] Building COG weighted matrix"
    python3 "${SCRIPT_DIR}/scripts/05_build_weighted_matrix.py" \
      --raw-counts "${DATA_DIR}/cog_raw_counts.csv" \
      --abundance "$WEIGHT_ABUNDANCE_FILE" \
      --design "$WEIGHT_DESIGN_FILE" \
      --output-dir "$DATA_DIR" \
      --prefix "cog"
  fi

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
