# Abundance PCoA

This module runs a Bray-Curtis PCoA workflow from a MAG abundance table and sample design table.

## Inputs

```text
../../data/abundance_demo.csv
../../data/design_demo.csv
```

## Run

```bash
cd analysis_figure/01_standard_abundance_taxonomy_figures/02_abundance_pcoa
Rscript plot_abundance_pcoa.R
```

## Outputs

```text
outputs/pcoa_coordinates.csv
outputs/permanova_stats.csv
figures/abundance_pcoa_bray_curtis.pdf
figures/abundance_pcoa_bray_curtis.png
```

## Notes

Small public-safe demo datasets can make ordination ellipses and PERMANOVA summaries unstable. Treat statistical labels as workflow demonstrations unless you rerun the module with an appropriate public or local dataset.
