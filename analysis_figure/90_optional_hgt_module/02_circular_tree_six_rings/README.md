# Circular Tree Six Rings

This public-safe demo plots a circular tree with fixed label radius and six tile-style annotation rings.

## Inputs

```text
outputs/demo_hgt_tree.nwk
outputs/demo_hgt_tree_metadata.csv
outputs/demo_hgt_focused_candidates.csv
```

## Run

```bash
cd analysis_figure/90_optional_hgt_module/02_circular_tree_six_rings
Rscript plot_hgt_circular_tree_public_safe.R
```

## Outputs

```text
figures/demo_hgt_circular_tree_log_scaled_fixed_label_radius_six_ring_with_legend.pdf
figures/demo_hgt_circular_tree_log_scaled_fixed_label_radius_six_ring_with_legend.png
figures/demo_hgt_circular_tree_log_scaled_fixed_label_radius_six_ring_no_legend.pdf
figures/demo_hgt_circular_tree_log_scaled_fixed_label_radius_six_ring_no_legend.png
outputs/demo_hgt_circular_tree_plot_metadata_public_safe.csv
outputs/demo_hgt_circular_tree_public_safe_explanation.txt
```

## Notes

This module demonstrates circular tree layout and annotation-ring styling. It is not a biological HGT result.
