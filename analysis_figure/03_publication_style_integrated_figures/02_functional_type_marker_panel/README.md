# Functional Type Marker Panel

This public-safe demo plots a functional marker summary panel and supplementary marker matrix.

## Inputs

```text
outputs/demo_functional_type_marker_summary.csv
outputs/demo_functional_type_classification_rule.csv
outputs/demo_marker_component_definitions.csv
outputs/demo_top_mag_marker_matrix.csv
```

## Run

```bash
cd analysis_figure/03_publication_style_integrated_figures/02_functional_type_marker_panel
Rscript plot_functional_type_marker_panel_public_safe.R
```

## Outputs

```text
figures/functional_type_marker_panel_main.pdf
figures/functional_type_marker_panel_main.png
figures/top_mag_marker_supplement.pdf
figures/top_mag_marker_supplement.png
outputs/functional_type_marker_panel_public_safe_explanation.txt
```

## Notes

Feature names, marker categories, and MAG labels are public-safe demo values. The panel demonstrates marker-summary figure design.
