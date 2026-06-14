# Annotation Workflow Templates

This folder contains local-first MAG annotation workflow templates.

The scripts are intended to show how downstream MAG annotation results can be organized after genome binning. They do not redistribute private MAGs, raw sequence files, third-party databases, or database-derived mapping tables with unclear redistribution rights.

## Module Order

Typical local workflow order:

```text
bin_raw/  ->  prokka/  ->  kegg/
                    \->  cazy/
                    \->  go/
                    \->  phylo/
```

The Prokka module starts from local MAG/bin genome FASTA files. KEGG/KOfam, CAZy, GO/eggNOG, and phylogenetic context modules use Prokka outputs such as `.faa` and `.gff` files.

## Local Dependency Check

Before running a module, inspect local commands, input folders, and required database placeholders:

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

The checker is read-only. It does not download databases, create annotation results, or run heavy annotation tools.

## Environment And Resource Preparation

Module environments, expected local database paths, and terminal-verified download sources are recorded in:

```text
annotation_data/01_annotation/RESOURCE_PREPARATION.md
```

Use that document before running a module on a new machine. It distinguishes verified download sources from resources that still need local or user-provided preparation.

Each module also includes a local preparation helper:

```bash
bash prokka/prepare_prokka_resources.sh
bash kegg/prepare_kegg_resources.sh
bash cazy/prepare_cazy_resources.sh
bash go/prepare_go_resources.sh
bash phylo/prepare_phylo_resources.sh
```

Run these commands from `annotation_data/01_annotation/`. The scripts do not run annotation; they only prepare local databases or mapping tables.

The scripts do not contain any default private/local path. If you have a private local annotation folder with already prepared resources, pass it explicitly:

```bash
bash kegg/prepare_kegg_resources.sh --reference-root /path/to/private/01_annotation
```

You can also set `ANNOTATION_REFERENCE_ROOT=/path/to/private/01_annotation`. Use `--no-reference` to force public downloads and conversion where available, or `--force` to overwrite existing prepared files.

## Local Resources Not Included

Prepare these resources locally if you want to run the full annotation templates:

- MAG/bin FASTA files under `bin_raw/`
- COG mapping/category tables under `prokka/`
- KOfam profiles and KEGG-derived mapping tables under `kegg/`
- CAZy DIAMOND database under `cazy/CAZy/`
- eggNOG and GO mapping resources under `go/`
- PhyloPhlAn databases under `phylophlan_databases/` and local configuration resources for `phylo/`

See each module README for exact expected paths.

## Output Boundary

Local annotation runs write under:

```text
annotation_data/01_annotation/result/
```

Treat this folder as local working output. Do not commit private sequence-derived files or database-derived outputs unless they have been explicitly sanitized and their redistribution status is clear.
