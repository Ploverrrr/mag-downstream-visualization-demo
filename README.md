# MAG Downstream Visualization Demo

Languages: English | [中文](README.zh-CN.md)

This repository is a public-safe portfolio demo of downstream metagenomic MAG analysis organization. It shows how R, Python, and Bash can be used to organize functional annotation outputs, apply MAG-level summary and quality-filtering logic, and generate reproducible visualization modules without publishing private sequence data, raw reads, external databases, or manuscript-sensitive results.

## Overview

The project starts after MAG/bin generation and focuses on downstream work:

- organizing annotation scripts for Prokka/COG, KEGG/KOfam, GO/eggNOG, CAZy, and optional phylogenetic context;
- collecting annotation outputs into plotting-ready summary tables;
- preparing toy/public-safe MAG metadata, abundance, and weighted functional matrices;
- demonstrating MAG-level visualizations, marker panels, candidate-space figures, and tree annotation layouts;
- documenting which materials are intentionally excluded from a public repository.

This is not a full raw-read metagenomics pipeline and should not be interpreted as a release of scientific results. This demo focuses on downstream MAG interpretation and visualization rather than raw-read processing or genome binning.

## What This Repository Demonstrates

- Reproducible scientific workflow layout for MAG downstream analysis.
- Functional annotation output integration across common bioinformatics tools.
- MAG-level filtering and summarization patterns for quality-controlled downstream tables.
- Public-safe conversion of private research-derived workflow structure into toy/simulated demo materials.
- R-based figure modules, Python data wrangling scripts, and Bash orchestration.
- Documentation choices for a GitHub portfolio repository.

## Repository Structure

```text
.
├── annotation_data/
│   ├── 01_annotation/          # Annotation workflow scripts/templates
│   └── 02_data_collect/        # Python/Bash collection and toy-metadata scripts
├── docs/
│   ├── en/                     # English workflow notes
│   └── zh/                     # Chinese workflow notes
└── analysis_figure/
    ├── 01_standard_abundance_taxonomy_figures/   # Template abundance/taxonomy plots
    ├── 02_standard_function_figures/             # Template function-summary plots
    ├── 03_publication_style_integrated_figures/  # Included public-safe demo figures
    └── 90_optional_hgt_module/                   # Included public-safe tree layouts
```

## Selected Demo Outputs

**Functional annotation summary**

![Functional annotation summary](analysis_figure/03_publication_style_integrated_figures/02_functional_type_marker_panel/figures/functional_type_marker_panel_main.png)

*Functional annotation summary showing marker evidence across public-safe demo MAG functional types.*

**Integrated MAG trait-space visualization**

![Integrated MAG trait-space visualization](analysis_figure/03_publication_style_integrated_figures/01_multi_module_trait_space/figures/multi_module_trait_space_with_loadings_arrows_readability_fix.png)

*Integrated trait-space visualization pattern using regenerated public-safe MAG demo coordinates.*

**MAG-level candidate-space visualization**

![MAG-level candidate-space visualization](analysis_figure/03_publication_style_integrated_figures/04_candidate_coordinate_space/figures/candidate_coordinate_space_main.png)

*MAG-level candidate-space example showing public-safe candidate highlighting from toy workflow outputs.*

**Phylogenetic tree with annotation bars**

![Phylogenetic tree with annotation bars](analysis_figure/90_optional_hgt_module/01_rectangular_tree_annotation_bars/figures/demo_hgt_rectangular_tree_annotation_bars.png)

*Phylogenetic tree with mobility-context annotation bars, shown as a public-safe HGT-context visualization pattern.*

**Circular HGT-context tree-ring visualization**

![Circular HGT-context tree-ring visualization](analysis_figure/90_optional_hgt_module/02_circular_tree_six_rings/figures/demo_hgt_circular_tree_log_scaled_fixed_label_radius_six_ring_with_legend.png)

*Circular HGT-context tree-ring visualization using toy MAG labels and simulated annotation tracks.*

## Quick Start

Run commands from the repository root unless a module command explicitly changes into a module folder.

The included demo figures are in `analysis_figure/03_publication_style_integrated_figures/` and `analysis_figure/90_optional_hgt_module/`. Each module reads public-safe demo CSV/Newick files already present in its local `outputs/` folder and writes figures to its local `figures/` folder.

```bash
cd analysis_figure/03_publication_style_integrated_figures/01_multi_module_trait_space
Rscript plot_multi_module_trait_space_public_safe.R

cd ../02_functional_type_marker_panel
Rscript plot_functional_type_marker_panel_public_safe.R

cd ../03_rule_based_strategy_space_optional
Rscript plot_rule_based_strategy_space_public_safe.R

cd ../04_candidate_coordinate_space
Rscript plot_candidate_coordinate_space_public_safe.R

cd ../../90_optional_hgt_module/01_rectangular_tree_annotation_bars
Rscript plot_hgt_rectangular_tree_public_safe.R

cd ../02_circular_tree_six_rings
Rscript plot_hgt_circular_tree_public_safe.R
```

The standard abundance/taxonomy/function modules under `analysis_figure/01_standard_abundance_taxonomy_figures/` and `analysis_figure/02_standard_function_figures/` are templates. They require compatible shared tables under `analysis_figure/data/`, which can be generated locally from public/toy annotation outputs or built from user-provided abundance/design tables.

## Documentation

Start here: [Documentation Index](docs/README.md)

Key workflow guides:

- [Environment Guide](docs/en/environment.md)
- [Demo Reproduction Guide](docs/en/demo_reproduction_guide.md)
- [Binning / MAG Workflow Overview](docs/en/binning_mag_workflow_overview.md)
- [MAG Annotation And Downstream Workflow Notes](docs/en/mag_annotation_downstream_workflow_notes.md)
- [中文文档目录](docs/zh/README.md)

Documentation directories:

- `docs/en/` contains English workflow guides for binning/MAG concepts and annotation/downstream analysis.
- `docs/zh/` contains Chinese workflow notes adapted from cleaned personal study and implementation notes.

## Annotation And Data Collection

The annotation scripts in `annotation_data/01_annotation/` are workflow templates. They expect local public/toy MAG inputs and locally prepared databases or mapping files. Run them from an annotation working directory that contains `bin_raw/` and produces `result/`.

Before running annotation modules, use the local read-only checker to inspect required commands, input folders, and database placeholders:

```bash
bash annotation_data/01_annotation/check_annotation_dependencies.sh
```

You can also check one module at a time:

```bash
bash annotation_data/01_annotation/check_annotation_dependencies.sh --module prokka
bash annotation_data/01_annotation/check_annotation_dependencies.sh --module kegg
bash annotation_data/01_annotation/check_annotation_dependencies.sh --module cazy
bash annotation_data/01_annotation/check_annotation_dependencies.sh --module go
bash annotation_data/01_annotation/check_annotation_dependencies.sh --module phylo
```

The data collection module can then gather annotation summaries into plotting-ready tables. It supports raw count collection, public-safe demo metadata generation, and user-provided abundance/design files for weighted functional matrices. See `annotation_data/02_data_collect/README.md` for details.

Environment notes and verified external-resource download sources are documented in `annotation_data/01_annotation/RESOURCE_PREPARATION.md`.

Example from the repository root, assuming annotation outputs already exist under `annotation_data/01_annotation/result/`:

```bash
bash annotation_data/02_data_collect/run_data_collect.sh \
  --project-root annotation_data \
  --analysis-root analysis_figure \
  --samples 6 \
  --groups 2
```

For real local abundance/design tables, pass them explicitly instead of renaming them as demo files:

```bash
bash annotation_data/02_data_collect/run_data_collect.sh \
  --project-root annotation_data \
  --analysis-root analysis_figure \
  --abundance-file /path/to/abundance.csv \
  --design-file /path/to/design.csv
```

## Public Safety And Data Privacy

This repository is designed for public GitHub upload. It does not intentionally include:

- private MAG/bin FASTA, FAA, FNA, FASTQ, BAM, SAM, or assembly/intermediate files;
- private annotation outputs or real sample identifiers;
- private file paths;
- raw sequencing data;
- external annotation databases;
- database-derived mapping tables with unclear redistribution rights;
- manuscript figures or unpublished scientific claims.

Some included figures and tables are simulated or generalized demo materials. They demonstrate workflow organization and visualization style only.

## Intentionally Excluded Resources

Prepare these locally if you want to run the full annotation templates:

- Prokka databases and local Prokka outputs;
- COG annotation/category mapping tables;
- KOfam profile database and `ko_list`;
- KEGG or KO-to-pathway mapping tables;
- eggNOG/emapper databases and GO mapping tables;
- CAZy/DIAMOND databases;
- CheckM, BacMet, GTDB, or other external reference databases.

These resources may be large, licensed, private, or database-derived, so they are ignored by `.gitignore` and should not be redistributed in this repository.

## Requirements

Core tools used across the demo:

- Bash
- Python 3 with `pandas`
- R with packages such as `ggplot2`, `dplyr`, `readr`, `tibble`, `stringr`, and `tidyr`

Optional tree modules may also require:

- `ape`
- `ggtree`
- `treeio`
- `ggnewscale`

Annotation templates may require external command-line tools such as Prokka, KofamScan, eggNOG-mapper, DIAMOND, PhyloPhlAn, and Circos, depending on the module.

## Skills Demonstrated

- Scientific workflow organization and documentation.
- Public-safe repository cleanup for bioinformatics projects.
- R visualization scripting for MAG-level interpretation.
- Python-based table collection and weighted-matrix generation.
- Bash workflow orchestration.
- Conservative handling of external databases, raw sequence files, and private research outputs.

## License And Reuse

Code in this repository is released under the MIT License. See `LICENSE` for details.

The included demo data and figures are toy/sanitized examples for workflow demonstration only. They should not be interpreted as real biological results or reused for scientific inference.

## Limitations

- This is not an end-to-end raw-read pipeline.
- The included public-safe figures are not biological conclusions.
- Standard figure templates need compatible public/toy or locally generated input tables before they can be run.
- Exact software environments are documented at a high level; a future improvement would add `environment.yml`, `renv.lock`, or container instructions.
- A future extension could test the workflow on a small, fully public MAG/bin dataset with documented accession, license, and reuse notes.
