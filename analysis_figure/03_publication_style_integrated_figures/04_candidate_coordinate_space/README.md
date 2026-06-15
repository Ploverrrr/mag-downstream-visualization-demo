# Candidate Coordinate Space

This public-safe demo plots highlighted candidate MAGs in a coordinate space with loading arrows.

## Inputs

```text
outputs/demo_candidate_coordinate_scores.csv
outputs/demo_candidate_coordinate_loadings.csv
outputs/demo_candidate_coordinate_diagnostics.csv
```

## Run

```bash
cd analysis_figure/03_publication_style_integrated_figures/04_candidate_coordinate_space
Rscript plot_candidate_coordinate_space_public_safe.R
```

## Outputs

```text
figures/candidate_coordinate_space_main.pdf
figures/candidate_coordinate_space_main.png
figures/candidate_coordinate_space_labelled.pdf
figures/candidate_coordinate_space_labelled.png
outputs/candidate_coordinate_space_plot_data_public_safe.csv
outputs/candidate_coordinate_space_loadings_public_safe.csv
outputs/candidate_coordinate_space_public_safe_explanation.txt
```

## Notes

Candidate groups, scores, diagnostics, and loading arrows are simulated or generalized for public demonstration.
