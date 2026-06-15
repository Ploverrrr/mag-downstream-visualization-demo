# Environment Guide

This guide summarizes the local environments needed by this repository. It is intentionally lightweight: exact package versions may differ between machines, and large annotation databases are prepared locally rather than committed to the repository.

For annotation-specific database downloads and mapping-table preparation, use [annotation_data/01_annotation/RESOURCE_PREPARATION.md](../../annotation_data/01_annotation/RESOURCE_PREPARATION.md) as the source of truth.

## Environment Layers

This repository has three practical layers:

| Layer | Purpose | Main requirements |
|---|---|---|
| Documentation and navigation | Read workflow notes and inspect project structure | Git, a Markdown viewer |
| Data collection | Collect annotation outputs and build plotting tables | Bash, Python 3, `pandas` |
| Figure modules | R plotting modules and public-safe demo figures | R, tidyverse-style packages, optional tree packages |
| Annotation templates | Local MAG annotation with external databases | Bioinformatics command-line tools, R, local databases |

The figure modules and data collection scripts are the easiest parts to run on a new machine. Annotation modules are heavier because they require local MAG inputs and external databases.

## Minimal Demo Environment

For reading the repository and rerunning included public-safe figure modules:

```text
Bash
R
ggplot2, dplyr, readr, tidyr, tibble, stringr, scales
```

Selected standard or tree modules may also need:

```text
vegan, pheatmap, RColorBrewer, ape, ggtree, treeio, ggnewscale
```

Install missing R packages in your local R environment before running the corresponding module.

## Data Collection Environment

The data collection wrapper uses Bash and Python:

```text
Bash
Python 3
pandas
```

Main entrypoint:

```bash
bash annotation_data/02_data_collect/run_data_collect.sh \
  --project-root annotation_data \
  --analysis-root analysis_figure
```

This step expects annotation outputs under `annotation_data/01_annotation/result/`. If those outputs are not available, only the public-safe figure modules with bundled demo inputs can be rerun directly.

## Annotation Environments

Annotation modules are local-first templates. They need local MAG/bin inputs under `annotation_data/01_annotation/bin_raw/` and locally prepared databases or mapping tables.

Use the read-only dependency checker before running annotation modules:

```bash
bash annotation_data/01_annotation/check_annotation_dependencies.sh
```

Check one module at a time:

```bash
bash annotation_data/01_annotation/check_annotation_dependencies.sh --module inputs
bash annotation_data/01_annotation/check_annotation_dependencies.sh --module prokka
bash annotation_data/01_annotation/check_annotation_dependencies.sh --module kegg
bash annotation_data/01_annotation/check_annotation_dependencies.sh --module cazy
bash annotation_data/01_annotation/check_annotation_dependencies.sh --module go
bash annotation_data/01_annotation/check_annotation_dependencies.sh --module phylo
```

Typical annotation tools include:

| Module | Tools commonly needed | Module README |
|---|---|---|
| Prokka / COG | Prokka, Prodigal, Barrnap, Aragorn, HMMER, BLAST, R | [Prokka README](../../annotation_data/01_annotation/prokka/README.md) |
| KEGG / KOfam | KofamScan, HMMER, R | [KEGG README](../../annotation_data/01_annotation/kegg/README.md) |
| GO / eggNOG | eggNOG-mapper, DIAMOND, R | [GO README](../../annotation_data/01_annotation/go/README.md) |
| CAZy / dbCAN | DIAMOND, Python, R | [CAZy README](../../annotation_data/01_annotation/cazy/README.md) |
| Phylogenetic context | PhyloPhlAn, Circos, R | [Phylo README](../../annotation_data/01_annotation/phylo/README.md) |

## Resource Preparation

Run resource helpers from `annotation_data/01_annotation/`:

```bash
bash prokka/prepare_prokka_resources.sh
bash kegg/prepare_kegg_resources.sh
bash cazy/prepare_cazy_resources.sh
bash go/prepare_go_resources.sh
bash phylo/prepare_phylo_resources.sh
```

These helpers prepare local databases or mapping tables. They do not run annotation workflows.

Useful options:

```text
--force              overwrite existing prepared files
--no-reference       do not copy from a local reference folder
--no-download        do not download public resources
--reference-root PATH
```

The scripts do not contain default private paths. If you have a private local resource folder, pass it explicitly. Do not document private paths in public files.

## What Is Not Included

The repository intentionally does not include:

- private MAG/bin FASTA or protein files;
- private annotation outputs;
- external annotation databases;
- database-derived mapping tables with unclear redistribution rights;
- real sample metadata or private abundance matrices.

Prepare those locally and keep them out of public version control unless they are explicitly public-safe and legally redistributable.

## Recommended Setup Order

1. Clone the repository and inspect [docs/README.md](../README.md).
2. Install the minimal R/Python packages needed for figure modules.
3. Rerun public-safe demo figure modules under `analysis_figure/03_publication_style_integrated_figures/` and `analysis_figure/90_optional_hgt_module/`.
4. If you want standard figure templates, prepare compatible tables under `analysis_figure/data/`.
5. If you want full annotation templates, prepare MAG inputs and run the annotation dependency checker.
6. Prepare module resources with the `prepare_*_resources.sh` helpers.
7. Run annotation modules locally and collect outputs into plotting-ready tables.

## Reproducibility Notes

For real local analysis, record:

- conda environment names or exported environment files;
- command-line tool versions;
- R package versions if figure exactness matters;
- database sources and download dates;
- resource preparation scripts used;
- MAG ID, sample ID, and feature ID conventions.

The goal is not to force every user into one exact environment. The goal is to make the workflow boundaries and required local resources explicit.
