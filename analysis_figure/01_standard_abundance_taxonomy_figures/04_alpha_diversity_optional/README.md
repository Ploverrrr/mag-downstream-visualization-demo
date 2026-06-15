# Alpha Diversity Optional

This optional module calculates simple alpha-diversity indices from a MAG abundance table and plots group-level summaries.

## Inputs

```text
../../data/abundance_demo.csv
../../data/design_demo.csv
```

## Run

```bash
cd analysis_figure/01_standard_abundance_taxonomy_figures/04_alpha_diversity_optional
Rscript plot_alpha_diversity_optional.R
```

## Outputs

```text
outputs/alpha_diversity_indices.csv
outputs/alpha_diversity_wilcox_tests.csv
figures/alpha_diversity_optional.pdf
figures/alpha_diversity_optional.png
```

## Notes

This module is a workflow template. With small toy datasets, statistical tests should be treated as plotting demonstrations rather than biological evidence.
