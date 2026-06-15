# COG Category Summary

This module summarizes weighted COG category abundance by sample group.

## Inputs

```text
../../data/cog_weighted_long.csv
../../data/cog_category_annotation.csv
```

## Run

```bash
cd analysis_figure/02_standard_function_figures/03_cog_category_summary
Rscript plot_cog_category_summary.R
```

## Outputs

```text
outputs/cog_category_summary.csv
outputs/cog_category_summary_by_group.csv
figures/cog_category_summary_barplot.pdf
figures/cog_category_summary_barplot.png
```

## Notes

COG category count and weighted tables are usually produced by `annotation_data/02_data_collect/run_data_collect.sh`.
