# Top MAG Abundance Heatmap

This module plots a heatmap of the most abundant MAGs across samples, with optional taxonomy labels.

## Inputs

```text
../../data/abundance_demo.csv
../../data/design_demo.csv
../../data/taxonomy_demo.csv
```

## Run

```bash
cd analysis_figure/01_standard_abundance_taxonomy_figures/03_top_mag_abundance_heatmap
Rscript plot_top_mag_abundance_heatmap.R
```

## Outputs

```text
outputs/top_mag_abundance_heatmap_data.csv
outputs/top_mag_annotation.csv
figures/top_mag_abundance_heatmap.pdf
figures/top_mag_abundance_heatmap.png
```

## Notes

Generated heatmap tables and figures may be derived from private abundance data, so they are ignored by default unless explicitly sanitized for public release.
