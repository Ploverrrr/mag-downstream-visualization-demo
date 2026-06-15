# Demo Reproduction Guide

This guide describes how to reproduce the public-safe parts of the repository and how to extend the workflow with local MAG annotation outputs.

The repository is intentionally not a raw-read-to-MAG pipeline. It does not include private MAG/bin FASTA files, raw sequencing data, or external annotation databases. The immediately reproducible part is the public-safe figure demo. Full annotation and standard figure workflows require local inputs.

## Reproduction Levels

| Level | What you can run | Inputs required |
|---|---|---|
| Level 1 | Public-safe demo figures | Included toy/sanitized inputs in selected figure modules |
| Level 2 | Standard figure templates | Compatible tables under `analysis_figure/data/` |
| Level 3 | Data collection from annotation outputs | Local or toy annotation outputs under `annotation_data/01_annotation/result/` |
| Level 4 | Full local annotation templates | Local MAG/bin FASTA files and local databases |

Start with Level 1. Move to later levels only when the required local inputs are available.

## Level 1: Rerun Included Public-Safe Figures

These modules include their own public-safe inputs and can be rerun directly.

From the repository root:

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

Expected result:

- figures are written to each module's local `figures/` folder;
- derived demo tables remain inside each module's local `outputs/` folder;
- no private data or external databases are required.

If an R package is missing, see [Environment Guide](./environment.md).

## Level 2: Run Standard Figure Templates

Standard figure modules are under:

```text
analysis_figure/01_standard_abundance_taxonomy_figures/
analysis_figure/02_standard_function_figures/
```

These modules read shared input tables from:

```text
analysis_figure/data/
```

Common required files include:

```text
abundance_demo.csv
design_demo.csv
taxonomy_demo.csv
kegg_weighted_long.csv
cazy_weighted_long.csv
cazy_annotation_long.csv
cog_weighted_long.csv
cog_category_annotation.csv
```

If those files are absent, generate them from local annotation outputs with Level 3, or provide compatible public-safe tables manually.

Run a standard module from its folder, for example:

```bash
cd analysis_figure/01_standard_abundance_taxonomy_figures/01_taxonomy_composition
Rscript plot_taxonomy_composition.R
```

See the README inside each module for exact inputs and outputs.

## Level 3: Collect Annotation Outputs Into Plotting Tables

The data collection wrapper gathers annotation summaries into `analysis_figure/data/`.

Run from the repository root:

```bash
bash annotation_data/02_data_collect/run_data_collect.sh \
  --project-root annotation_data \
  --analysis-root analysis_figure
```

This expects annotation outputs under:

```text
annotation_data/01_annotation/result/
```

Expected upstream folders include:

```text
annotation_data/01_annotation/result/kegg/
annotation_data/01_annotation/result/cazy/
annotation_data/01_annotation/result/cog/
```

If no abundance or design files are provided, the wrapper generates public-safe demo metadata:

```text
analysis_figure/data/abundance_demo.csv
analysis_figure/data/design_demo.csv
analysis_figure/data/taxonomy_demo.csv
```

For real local analysis, keep your real abundance and design files outside the public repository and pass them explicitly:

```bash
bash annotation_data/02_data_collect/run_data_collect.sh \
  --project-root annotation_data \
  --analysis-root analysis_figure \
  --abundance-file /path/to/abundance.csv \
  --design-file /path/to/design.csv
```

Do not rename private real data as demo files for public commits.

## Level 4: Run Local Annotation Templates

Annotation modules are under:

```text
annotation_data/01_annotation/
```

The typical workflow order is:

```text
bin_raw/
  -> prokka/
      -> kegg/
      -> cazy/
      -> go/
      -> phylo/
  -> result/
```

Before running annotation modules, check local inputs, tools, and resource placeholders:

```bash
bash annotation_data/01_annotation/check_annotation_dependencies.sh
```

Prepare local resources from `annotation_data/01_annotation/`:

```bash
bash prokka/prepare_prokka_resources.sh
bash kegg/prepare_kegg_resources.sh
bash cazy/prepare_cazy_resources.sh
bash go/prepare_go_resources.sh
bash phylo/prepare_phylo_resources.sh
```

Then run module scripts as documented in each module README:

- [Prokka module](../../annotation_data/01_annotation/prokka/README.md)
- [KEGG / KOfam module](../../annotation_data/01_annotation/kegg/README.md)
- [CAZy module](../../annotation_data/01_annotation/cazy/README.md)
- [GO module](../../annotation_data/01_annotation/go/README.md)
- [Phylo module](../../annotation_data/01_annotation/phylo/README.md)

Full annotation requires local MAG/bin FASTA files and local databases. These are intentionally not included in this public repository.

## Suggested End-To-End Local Flow

For a real local project, a complete downstream flow can look like:

```text
1. Prepare local MAG/bin FASTA files under annotation_data/01_annotation/bin_raw/
2. Prepare annotation resources with prepare_*_resources.sh
3. Run check_annotation_dependencies.sh
4. Run Prokka to generate .faa, .gff, and COG summaries
5. Run KEGG/KOfam, CAZy, and optional GO/phylo modules
6. Collect annotation outputs with annotation_data/02_data_collect/run_data_collect.sh
7. Provide local abundance/design tables if weighted functions are needed
8. Run standard figure modules under analysis_figure/
9. Commit only public-safe scripts, docs, and sanitized demo outputs
```

## Public Commit Checklist

Before committing outputs, verify that you are not adding:

- real MAG/bin sequence files;
- private abundance or metadata tables;
- private annotation result folders;
- external databases or mapping tables with unclear redistribution rights;
- local absolute paths;
- unpublished scientific claims or manuscript-sensitive figures.

The repository is a workflow and visualization demo. Public commits should preserve that boundary.
