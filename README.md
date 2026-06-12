MAG downstream annotation and visualization demo

This repository contains a public-facing demonstration of a MAG downstream annotation and visualization workflow.

The project has two main parts:

1. annotation_data/
    Scripts for MAG/bin annotation processing and downstream data collection.
2. analysis_figure/
    Scripts and public-safe demonstration figures for MAG-level downstream visualization.

This repository is designed as a portfolio-style workflow demo. It shows how MAG annotation outputs can be organized, summarized, and visualized in a reproducible project structure.

Data and privacy notice

This repository does not contain private research data.

The following materials are intentionally not included:

* private MAG/bin FASTA files;
* private annotation outputs;
* local runtime logs;
* large annotation databases;
* redistributed KEGG/KOfam/GO/COG/CAZy reference or mapping tables;
* private file paths;
* private study-derived sequence identifiers.

Some figure modules contain simulated or public-safe demo tables and figures. These files are included only to demonstrate plotting style and workflow structure. They should not be interpreted as scientific results.

Repository structure

.
├── annotation_data/
│   ├── 01_annotation/
│   └── 02_data_collect/
└── analysis_figure/
    ├── 01_standard_abundance_taxonomy_figures/
    ├── 02_standard_function_figures/
    ├── 03_publication_style_integrated_figures/
    └── 90_optional_hgt_module/

1. Annotation workflow

The annotation_data/ folder contains scripts for processing MAG/bin annotation results.

Main components include:

* Prokka / COG-related processing scripts;
* KEGG / KOfam-style processing scripts;
* GO / eggNOG-style processing scripts;
* CAZy-style processing scripts;
* optional phylogenetic/circos-related scripts;
* data collection scripts for organizing annotation summaries.

Important note

This repository does not include the databases or reference tables required by these tools.

Before running the annotation scripts, users should prepare the required databases and mapping files locally, following the documentation and license terms of each external resource.

Examples of external resources that may be required include:

* Prokka databases;
* COG annotation/category tables;
* KOfam profile database and KO list;
* KEGG or KO-to-pathway mapping tables;
* eggNOG / emapper databases;
* CAZy / DIAMOND databases;
* other local reference files required by the user’s own workflow.

Private annotation outputs and database-derived mapping tables are not redistributed in this repository.

2. Data collection workflow

The annotation_data/02_data_collect/ folder contains scripts for collecting and organizing annotation outputs into summary tables that can be used for downstream plotting.

This part is intended to show the structure of a reproducible data collection workflow.

Users should provide their own public or toy annotation outputs when running these scripts.

3. Standard analysis figures

The following folders contain standard plotting scripts:

* analysis_figure/01_standard_abundance_taxonomy_figures/
* analysis_figure/02_standard_function_figures/

These modules are kept as script templates. Their generated outputs/ and figures/ folders are intentionally left without private data.

To use these modules, prepare public or toy input tables following the expected columns in each script, then run the corresponding plotting script.

4. Publication-style public-safe demo figures

The folder analysis_figure/03_publication_style_integrated_figures/ contains public-safe demonstration figure modules.

These modules use simulated or generalized demo data to demonstrate figure design and workflow structure.

Included modules:

* multi-module trait-space visualization;
* functional marker panel visualization;
* optional rule-based strategy-space visualization;
* candidate coordinate-space visualization.

Public-safety principles used in these modules include:

* demo MAG identifiers only;
* toy taxonomic labels;
* simulated coordinate spaces where relevant;
* no original PCA coordinate reuse;
* no original loading-direction reuse where loading arrows are shown;
* regenerated abundance or contribution values;
* no private file paths or original sequence identifiers.

These figures are intended as workflow and visualization demonstrations, not as scientific conclusions.

5. Optional HGT-style tree visualization

The folder analysis_figure/90_optional_hgt_module/ contains optional phylogenetic-context figure layouts.

Included modules:

* rectangular tree with annotation bars;
* circular tree with multiple annotation rings.

The HGT-style demo trees use public-safe simulated data:

* original gene/MAG/reference labels are not included;
* original tree topology is not reused;
* branch lengths are simulated;
* annotation categories are generalized.

These figures demonstrate layout and visualization methods only. They are not evidence for specific HGT events.

Requirements

The workflow uses a mixture of shell, Python, and R scripts.

Common R packages used in the figure modules include:

* ggplot2
* dplyr
* readr
* tibble
* stringr

Optional tree-plotting modules may require additional R packages such as:

* ape
* ggtree
* treeio
* ggnewscale

Python scripts mainly use standard data-processing libraries such as pandas.

Exact dependencies may vary by module.

Reproducing the demo figures

Each plotting module should be run from its own folder.

For example:

cd analysis_figure/03_publication_style_integrated_figures/01_multi_module_trait_space
Rscript plot_multi_module_trait_space_public_safe.R

Each module reads its own local outputs/ inputs and writes figures to its own figures/ folder.

What this repository is useful for

This repository demonstrates:

* organization of MAG downstream annotation workflows;
* public-safe cleanup of private research-derived workflows;
* modular downstream visualization structure;
* reproducible figure scripting;
* MAG-level functional interpretation figure design;
* tree annotation and ring-layout visualization styles.

What this repository is not

This repository is not:

* a release of the original research dataset;
* a complete MAG pipeline from raw reads;
* a benchmark dataset;
* a redistribution of external annotation databases;
* evidence for specific ecological, functional, or HGT claims.

Future extension

A future extension is to test this workflow on a small, fully public MAG/bin dataset unrelated to the original private study.

That public-data case study should document:

* public data source;
* access date;
* license or reuse notes;
* number of MAGs/bins tested;
* modules tested;
* required inputs;
* generated outputs;
* limitations.

Once completed, it can be documented separately in docs/public_data_test_note.md.