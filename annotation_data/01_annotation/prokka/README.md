# Prokka / COG Annotation

This folder contains scripts for Prokka-based MAG annotation and COG category summarization.

The workflow starts from local MAG/bin genome FASTA files in `../bin_raw/`, runs Prokka, extracts COG-like fields from Prokka TSV outputs, and writes COG summary tables and optional plots under `../result/`.

## Main Script

Run from `annotation_data/01_annotation/`:

```bash
bash prokka/prokka.sh
```

The script expects the current working directory to contain:

```text
bin_raw/
prokka/
```

## Required Local Inputs

Input genome bins:

```text
annotation_data/01_annotation/bin_raw/*.fa
annotation_data/01_annotation/bin_raw/*.fasta
annotation_data/01_annotation/bin_raw/*.fna
```

COG mapping tables expected inside this folder:

```text
annotation_data/01_annotation/prokka/cog_anno.txt
annotation_data/01_annotation/prokka/cog_category.txt
```

These COG mapping/category tables are not included because redistribution rights can vary by source and version. See `../RESOURCE_PREPARATION.md` for verified COG2024 source download commands and the expected local table columns.

Prepare them with:

```bash
cd annotation_data/01_annotation
bash prokka/prepare_prokka_resources.sh
```

The helper copies known-good local tables when a reference folder is available. Otherwise it downloads NCBI COG2024 source tables and converts them to the expected local format.

## Required Commands

Recommended local environment:

```bash
conda activate prokka
```

The main workflow checks for:

- `prokka`
- `Rscript`

Optional plot conversion uses:

- `magick`

## Outputs

The script writes Prokka outputs to:

```text
annotation_data/01_annotation/result/prokka/<mag_id>/
```

Expected per-MAG Prokka files include:

```text
<mag_id>.faa
<mag_id>.gff
<mag_id>.tsv
```

COG-derived results are written to:

```text
annotation_data/01_annotation/result/cog/<mag_id>/
```

Important downstream files include:

```text
<mag_id>_cog.txt
<mag_id>_cog_annotation.txt
<mag_id>_cog_sum.txt
<mag_id>_cog_sum_annotation.txt
```

The data collection module reads `*_cog_sum.txt` files when creating COG summary matrices.

## Public-Safety Boundary

Do not commit private FASTA, FAA, GFF, TSV, or annotation result files. Keep local Prokka databases and COG mapping tables outside the public release unless their license explicitly permits redistribution and the files are documented.
