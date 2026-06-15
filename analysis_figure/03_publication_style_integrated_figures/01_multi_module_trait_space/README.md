# Multi-Module Trait Space

This public-safe demo plots a multi-module MAG trait space with loading arrows.

## Inputs

```text
outputs/demo_trait_space_plotting_table.csv
outputs/demo_trait_space_loadings.csv
```

## Run

```bash
cd analysis_figure/03_publication_style_integrated_figures/01_multi_module_trait_space
Rscript plot_multi_module_trait_space_public_safe.R
```

## Outputs

The script writes public-safe derived tables and multiple diagnostic/main figures to local `outputs/` and `figures/`.

Main figure examples include:

```text
figures/multi_module_trait_space_with_loadings_arrows_readability_fix.pdf
figures/multi_module_trait_space_with_loadings_arrows_readability_fix.png
```

## Notes

Coordinates, loadings, abundance values, and taxonomy labels are simulated or generalized. This module demonstrates figure structure, not scientific results.
