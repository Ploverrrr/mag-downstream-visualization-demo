# CAZy Weighted Summary

This module summarizes weighted CAZy family abundance and CAZy class-level patterns by sample group.

## Inputs

```text
../../data/cazy_weighted_long.csv
../../data/cazy_annotation_long.csv
```

## Run

```bash
cd analysis_figure/02_standard_function_figures/02_cazy_weighted_summary
Rscript plot_cazy_weighted_summary.R
```

## Outputs

```text
outputs/cazy_family_summary.csv
outputs/cazy_top_families_by_group.csv
outputs/cazy_class_summary_by_group.csv
figures/cazy_weighted_summary_bubble.pdf
figures/cazy_weighted_summary_bubble.png
```

## Notes

The CAZy annotation and weighted tables are usually produced by `annotation_data/02_data_collect/run_data_collect.sh` after CAZy annotation summaries are available.
