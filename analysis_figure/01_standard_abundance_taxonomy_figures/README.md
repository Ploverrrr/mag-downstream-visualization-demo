# Standard Abundance And Taxonomy Figures

These modules are standard plotting templates for MAG abundance, taxonomy composition, ordination, heatmap, and alpha-diversity summaries.

They read shared input tables from:

```text
analysis_figure/data/
```

The public repository does not include real abundance, taxonomy, or sample metadata tables. Generate public-safe demo inputs with `annotation_data/02_data_collect/`, or provide your own local abundance/design files for real analysis.

## Modules

| Module | Purpose |
| --- | --- |
| `01_taxonomy_composition/` | Taxonomy composition stacked barplot |
| `02_abundance_pcoa/` | Bray-Curtis PCoA and PERMANOVA summary |
| `03_top_mag_abundance_heatmap/` | Top-MAG abundance heatmap |
| `04_alpha_diversity_optional/` | Optional alpha-diversity workflow |

## Shared Inputs

Most modules expect:

```text
../../data/abundance_demo.csv
../../data/design_demo.csv
```

Taxonomy-aware modules also expect:

```text
../../data/taxonomy_demo.csv
```

Despite the `*_demo.csv` filenames, real local workflows should use `annotation_data/02_data_collect/run_data_collect.sh --abundance-file ... --design-file ...` so real abundance/design files do not need to be renamed as demo files.

## Public-Safety Note

Generated outputs from these standard templates are ignored by default because they may be derived from private local abundance or metadata tables.
