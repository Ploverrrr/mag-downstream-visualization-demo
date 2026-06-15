# Taxonomy Composition

This module plots MAG-level relative abundance grouped by toy or user-provided taxonomy.

## Inputs

```text
../../data/abundance_demo.csv
../../data/design_demo.csv
../../data/taxonomy_demo.csv
```

## Run

```bash
cd analysis_figure/01_standard_abundance_taxonomy_figures/01_taxonomy_composition
Rscript plot_taxonomy_composition.R
```

## Outputs

```text
outputs/taxonomy_relative_abundance_long.csv
outputs/taxonomy_relative_abundance_by_sample.csv
figures/taxonomy_composition_by_sample.pdf
figures/taxonomy_composition_by_sample.png
```

## Notes

This is a standard template. Input tables may be public-safe demo tables or locally generated tables from real analysis. Do not commit private abundance, design, taxonomy, or generated result files.
