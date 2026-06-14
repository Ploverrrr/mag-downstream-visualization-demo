# Analysis Figure Modules

This folder contains public-safe MAG downstream visualization modules.

The plotting code is organized into two categories:

- standard analysis templates that require user-provided or locally generated summary tables under `analysis_figure/data/`;
- publication-style public-safe demo modules that include sanitized/simulated input tables in each module's `outputs/` folder and can be rerun directly.

None of the figures should be interpreted as scientific results. They demonstrate workflow organization, data handling, and visualization style.

## Data Safety

This repository does not include original private research data.

Public demo inputs are anonymized, generalized, or simulated:

- original MAG/bin IDs are replaced with demo IDs;
- original contig, gene, protein, and accession identifiers are not included;
- original taxonomic labels are replaced with toy labels;
- original coordinate spaces, loading directions, and branch lengths are not reused;
- optional tree examples use public-safe demo topology and simulated metadata.

Do not commit private abundance tables, real sample metadata, private annotation outputs, or external databases.

## Directory Overview

```text
analysis_figure/
├── data/                                      # User-provided or locally generated standard inputs
├── 01_standard_abundance_taxonomy_figures/   # Standard abundance/taxonomy templates
├── 02_standard_function_figures/             # Standard function-summary templates
├── 03_publication_style_integrated_figures/  # Public-safe demo figures with included inputs
└── 90_optional_hgt_module/                   # Public-safe tree-layout demos with included inputs
```

## Standard Template Modules

These modules read shared inputs from `analysis_figure/data/`. They are templates for local analysis and are not part of the default public quick-start unless compatible data tables have been prepared.

### Abundance And Taxonomy

| Module | Main script | Required inputs |
| --- | --- | --- |
| `01_taxonomy_composition` | `plot_taxonomy_composition.R` | `abundance_demo.csv`, `design_demo.csv`, `taxonomy_demo.csv` |
| `02_abundance_pcoa` | `plot_abundance_pcoa.R` | `abundance_demo.csv`, `design_demo.csv` |
| `03_top_mag_abundance_heatmap` | `plot_top_mag_abundance_heatmap.R` | `abundance_demo.csv`, `design_demo.csv`, `taxonomy_demo.csv` |
| `04_alpha_diversity_optional` | `plot_alpha_diversity_optional.R` | `abundance_demo.csv`, `design_demo.csv` |

### Function Summaries

| Module | Main script | Required inputs |
| --- | --- | --- |
| `01_kegg_weighted_summary` | `plot_kegg_weighted_summary.R` | `kegg_weighted_long.csv` |
| `02_cazy_weighted_summary` | `plot_cazy_weighted_summary.R` | `cazy_weighted_long.csv`, `cazy_annotation_long.csv` |
| `03_cog_category_summary` | `plot_cog_category_summary.R` | `cog_weighted_long.csv`, `cog_category_annotation.csv` |

The shared input tables can be created locally with:

```bash
bash annotation_data/02_data_collect/run_data_collect.sh \
  --project-root annotation_data \
  --analysis-root analysis_figure
```

For real analysis, provide your own abundance and design files:

```bash
bash annotation_data/02_data_collect/run_data_collect.sh \
  --project-root annotation_data \
  --analysis-root analysis_figure \
  --abundance-file /path/to/abundance.csv \
  --design-file /path/to/design.csv
```

The default no-abundance mode generates `abundance_demo.csv`, `design_demo.csv`, and `taxonomy_demo.csv` for public-safe testing only.

## Public-Safe Demo Modules

These modules include their own public-safe inputs in local `outputs/` folders and can be rerun directly.

### Integrated Figure Demos

```bash
cd analysis_figure/03_publication_style_integrated_figures/01_multi_module_trait_space
Rscript plot_multi_module_trait_space_public_safe.R

cd ../02_functional_type_marker_panel
Rscript plot_functional_type_marker_panel_public_safe.R

cd ../03_rule_based_strategy_space_optional
Rscript plot_rule_based_strategy_space_public_safe.R

cd ../04_candidate_coordinate_space
Rscript plot_candidate_coordinate_space_public_safe.R
```

### Optional HGT-Context Demos

```bash
cd analysis_figure/90_optional_hgt_module/01_rectangular_tree_annotation_bars
Rscript plot_hgt_rectangular_tree_public_safe.R

cd ../02_circular_tree_six_rings
Rscript plot_hgt_circular_tree_public_safe.R
```

## R Package Requirements

Core plotting packages used across modules include:

```text
ggplot2, dplyr, readr, tidyr, tibble, stringr, scales
```

Additional packages may be needed for selected modules:

```text
vegan, pheatmap, RColorBrewer, ape, ggtree, treeio, ggnewscale
```

Exact requirements vary by module. If a package is missing, install it in your local R environment before rerunning that module.

## Output Convention

Each module writes derived tables to its local `outputs/` folder and figures to its local `figures/` folder.

Standard modules consume shared inputs from `analysis_figure/data/`; public-safe demo modules consume local demo inputs from their own `outputs/` folder.
