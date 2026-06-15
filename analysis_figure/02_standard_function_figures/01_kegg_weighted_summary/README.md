# KEGG Weighted Summary

This module summarizes weighted KEGG/KOfam feature abundance by sample group.

## Inputs

```text
../../data/kegg_weighted_long.csv
```

## Run

```bash
cd analysis_figure/02_standard_function_figures/01_kegg_weighted_summary
Rscript plot_kegg_weighted_summary.R
```

## Outputs

```text
outputs/kegg_feature_summary.csv
outputs/kegg_top_features_by_group.csv
figures/kegg_weighted_summary_bubble.pdf
figures/kegg_weighted_summary_bubble.png
```

## Notes

`kegg_weighted_long.csv` is usually produced by `annotation_data/02_data_collect/run_data_collect.sh` after KEGG count collection and abundance weighting.
