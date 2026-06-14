# Data Collection Module

This module collects MAG annotation outputs into plotting-ready tables for `analysis_figure/`.

It starts after local annotation has already produced KEGG/KOfam, CAZy, and COG summaries under `annotation_data/01_annotation/result/`. It does not run annotation tools, download databases, or redistribute private annotation outputs.

## Workflow Role

Typical downstream flow:

```text
01_annotation/result/
  -> 02_data_collect/
      -> analysis_figure/data/
          -> analysis_figure/* plotting modules
```

The collection scripts create MAG-by-feature matrices and optional weighted functional potential tables.

Weighted functional potential is calculated as:

```text
weighted_abundance(feature, sample)
= sum over MAGs [feature_count(MAG, feature) * abundance(MAG, sample)]
```

## Main Wrapper

Run from the repository root:

```bash
bash annotation_data/02_data_collect/run_data_collect.sh \
  --project-root annotation_data \
  --analysis-root analysis_figure
```

This command expects public, toy, or locally generated annotation outputs under:

```text
annotation_data/01_annotation/result/
```

## Run Modes

### Collect Annotation Counts Only

Use this mode when you want raw MAG feature matrices but do not want toy abundance/design files:

```bash
bash annotation_data/02_data_collect/run_data_collect.sh \
  --project-root annotation_data \
  --analysis-root analysis_figure \
  --skip-weighted
```

### Use Real Or User-Provided Abundance

Use this mode for real local analysis. The abundance and design files stay wherever you keep them; they do not need to be renamed to demo filenames.

```bash
bash annotation_data/02_data_collect/run_data_collect.sh \
  --project-root annotation_data \
  --analysis-root analysis_figure \
  --abundance-file /path/to/abundance.csv \
  --design-file /path/to/design.csv
```

Required abundance format:

```text
mag_id,sample_01,sample_02,...
bin.1,0.12,0.05,...
```

Required design format:

```text
sample_id,group
sample_01,group_a
sample_02,group_a
```

### Generate Public-Safe Demo Metadata

If no abundance/design files are provided, the wrapper generates public-safe demo files:

```text
analysis_figure/data/abundance_demo.csv
analysis_figure/data/design_demo.csv
analysis_figure/data/taxonomy_demo.csv
```

This mode is for figure testing only. The generated abundance and taxonomy values are simulated and should not be interpreted as biological results.

Optional controls:

```bash
--samples 6
--groups 2
```

## Scripts

`run_data_collect.sh` coordinates these Python scripts:

| Script | Purpose | Main outputs |
| --- | --- | --- |
| `01_collect_kegg_results.py` | Collect per-MAG KO counts from KEGG/KOfam outputs | `kegg_annotation_long.csv`, `kegg_raw_counts.csv` |
| `02_collect_cazy_results.py` | Collect per-MAG CAZy family counts | `cazy_annotation_long.csv`, `cazy_raw_counts.csv` |
| `03_collect_cog_results.py` | Collect per-MAG COG category counts | `cog_annotation_long.csv`, `cog_raw_counts.csv`, `cog_category_annotation.csv` |
| `04_generate_toy_metadata.py` | Generate public-safe demo abundance/design/taxonomy | `abundance_demo.csv`, `design_demo.csv`, `taxonomy_demo.csv` |
| `05_build_weighted_matrix.py` | Combine feature counts with abundance values | `<prefix>_weighted_by_sample.csv`, `<prefix>_weighted_by_group.csv`, `<prefix>_weighted_long.csv` |

## Expected Annotation Inputs

The wrapper looks for:

```text
annotation_data/01_annotation/result/kegg/
annotation_data/01_annotation/result/cazy/
annotation_data/01_annotation/result/cog/
```

Expected upstream files include:

```text
result/kegg/<mag_id>/<mag_id>_kegg.txt
result/cazy/<mag_id>.sum
result/cog/<mag_id>/<mag_id>_cog_sum.txt
```

The collectors include some fallback parsing for legacy or raw formats, but the paths above are the preferred outputs from the annotation templates.

## Output Location

Collected tables are written to:

```text
analysis_figure/data/
```

Logs are written to:

```text
analysis_figure/logs/data_collect.log
```

## Public-Safety Boundaries

Do not commit:

- private MAG/bin sequence files;
- private annotation outputs from unpublished projects;
- real sample IDs, sensitive metadata, or private abundance tables;
- external databases or database-derived mapping tables with unclear redistribution rights.

This module can be run locally with private inputs, but only sanitized public-safe outputs should be committed.

## Current Demo Status

The repository includes public-safe figure inputs for selected publication-style and optional HGT visualization modules. The standard abundance/taxonomy/function figure modules are templates and require compatible tables under `analysis_figure/data/` before they can run.
