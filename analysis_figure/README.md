Public-safe MAG downstream visualization workflow

This repository contains a public-safe demonstration of downstream MAG analysis and visualization workflows.

The figures and tables in this repository are designed to demonstrate:

* how MAG-level annotation summaries can be organized;
* how functional marker panels can be visualized;
* how trait-space / strategy-space / candidate-space plots can be produced;
* how optional phylogenetic context figures can be structured;
* how private research-derived workflows can be converted into reproducible public demo materials.

Important note on data safety

This repository does not contain the original private research data.

All public demo inputs have been anonymized, generalized, or simulated for demonstration purposes.

In particular:

* original MAG/bin IDs have been replaced with demo IDs;
* original contig, gene, protein, and accession identifiers are not included;
* original taxonomic labels have been replaced with toy labels;
* original PCA coordinates are not reused in the coordinate-space demo modules;
* original loading directions are not reused in the coordinate/loading demo modules;
* the HGT tree demo uses random topology and simulated branch lengths;
* figures should be interpreted as workflow/style demonstrations, not as scientific results.

Repository structure

.
├── 03_publication_style_integrated_figures/
│   ├── 01_multi_module_trait_space/
│   ├── 02_functional_type_marker_panel/
│   ├── 03_rule_based_strategy_space_optional/
│   └── 04_candidate_coordinate_space/
└── 90_optional_hgt_module/
    ├── 01_rectangular_tree_annotation_bars/
    └── 02_circular_tree_six_rings/

Figure modules

01_multi_module_trait_space

Demonstrates a multi-module trait-space plotting workflow.

Public-safety policy:

* demo MAG IDs only;
* toy taxonomic labels;
* simulated trait-space coordinates;
* simulated module loading arrows;
* regenerated abundance and contribution values.

Main script:

cd 03_publication_style_integrated_figures/01_multi_module_trait_space
Rscript plot_multi_module_trait_space_public_safe.R

02_functional_type_marker_panel

Demonstrates a functional marker summary panel and supplementary marker visualization.

Public-safety policy:

* demo feature and MAG identifiers;
* generalized functional marker categories;
* demo prevalence and summary values.

Main script:

cd 03_publication_style_integrated_figures/02_functional_type_marker_panel
Rscript plot_functional_type_marker_panel_public_safe.R

03_rule_based_strategy_space_optional

Demonstrates an optional rule-based strategy-space visualization.

Public-safety policy:

* demo MAG IDs only;
* toy taxonomic labels;
* simulated strategy-space coordinates;
* no original PC1/PC2 coordinate reuse;
* no original coordinate-distance or separation-structure reuse;
* no original loading direction reuse because this module does not use loading arrows.

Main script:

cd 03_publication_style_integrated_figures/03_rule_based_strategy_space_optional
Rscript plot_rule_based_strategy_space_public_safe.R

04_candidate_coordinate_space

Demonstrates a candidate coordinate-space plotting workflow with public-safe loading arrows.

Public-safety policy:

* demo MAG IDs only;
* toy taxonomic labels;
* simulated coordinate clusters;
* simulated loading directions;
* regenerated abundance and contribution values.

Main script:

cd 03_publication_style_integrated_figures/04_candidate_coordinate_space
Rscript plot_candidate_coordinate_space_public_safe.R

90_optional_hgt_module

Demonstrates optional phylogenetic-context figure layouts.

This module contains two public-safe HGT-style tree visualizations:

90_optional_hgt_module/
├── 01_rectangular_tree_annotation_bars/
└── 02_circular_tree_six_rings/

Public-safety policy:

* all original gene/MAG/reference labels are replaced;
* original tree topology is not reused;
* branch lengths are simulated;
* tree figures are intended as layout and visualization demos only.

Main scripts:

cd 90_optional_hgt_module/01_rectangular_tree_annotation_bars
Rscript plot_hgt_rectangular_tree_public_safe.R
cd ../02_circular_tree_six_rings
Rscript plot_hgt_circular_tree_public_safe.R

Requirements

The plotting scripts are written in R.

Core R packages used across modules include:

* ggplot2
* dplyr
* readr
* tibble
* stringr

The optional HGT tree modules may additionally require tree-plotting packages such as:

* ape
* ggtree
* treeio
* ggnewscale

Exact package requirements may vary by module.

Reproducing figures

Run each module from its own directory. For example:

cd 03_publication_style_integrated_figures/01_multi_module_trait_space
Rscript plot_multi_module_trait_space_public_safe.R

Each module reads public-safe demo inputs from its own outputs/ folder and writes figures to its own figures/ folder.

What this repository is useful for

This repository is intended to show:

* reproducible organization of MAG downstream visualization scripts;
* public-safe conversion of private research workflows into demo materials;
* figure design for MAG-level functional interpretation;
* annotation-bar and ring-based tree visualization styles;
* modular project structure for environmental microbiome / MAG analysis outputs.

What this repository is not

This repository is not:

* a release of the original research dataset;
* a source of scientific conclusions;
* a benchmark dataset;
* a complete MAG analysis pipeline from raw reads;
* evidence for specific ecological, functional, or HGT claims.

Future extension

A useful next step is to test the workflow on fully public MAG/bin data. That version could become a separate branch or subfolder using public genomes, public annotations, and fully reproducible input preparation scripts.