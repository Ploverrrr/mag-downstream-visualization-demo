# Shared Inputs For Standard Figure Templates

This folder stores shared input tables for the standard abundance, taxonomy, and function-summary plotting templates.

It is intentionally empty in the public repository except for this README. Real abundance tables, real sample metadata, and private annotation-derived matrices should remain local unless they have been explicitly sanitized for public release.

CSV/TSV files in this folder are ignored by default to reduce the risk of accidentally committing private abundance, metadata, or weighted functional matrices.

## Expected Tables

Standard abundance/taxonomy modules read:

```text
abundance_demo.csv
design_demo.csv
taxonomy_demo.csv
```

Standard function modules read:

```text
kegg_weighted_long.csv
cazy_weighted_long.csv
cazy_annotation_long.csv
cog_weighted_long.csv
cog_category_annotation.csv
```

Raw collected annotation matrices may also be present:

```text
kegg_raw_counts.csv
cazy_raw_counts.csv
cog_raw_counts.csv
```

## How To Generate Public-Safe Demo Tables

After public/toy annotation outputs exist under `annotation_data/01_annotation/result/`, run from the repository root:

```bash
bash annotation_data/02_data_collect/run_data_collect.sh \
  --project-root annotation_data \
  --analysis-root analysis_figure
```

This creates simulated demo abundance, design, and taxonomy tables for testing the standard plotting modules.

## How To Use Real Local Abundance Tables

For real local analysis, keep abundance and design files outside the public repository and pass them explicitly:

```bash
bash annotation_data/02_data_collect/run_data_collect.sh \
  --project-root annotation_data \
  --analysis-root analysis_figure \
  --abundance-file /path/to/abundance.csv \
  --design-file /path/to/design.csv
```

The wrapper uses those files to calculate weighted functional matrices without requiring you to rename real data as `abundance_demo.csv`.

## Public-Safety Boundary

Do not commit private abundance matrices, sample designs, taxonomy tables, annotation outputs, or weighted matrices derived from unpublished data.
