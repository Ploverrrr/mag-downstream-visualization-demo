# MAG Annotation And Downstream Workflow Notes

This note explains the practical downstream workflow used around MAG annotation, result collection, and visualization in this repository. It is an English workflow guide derived from cleaned Chinese notes, but it is not a line-by-line translation.

For environment setup, database preparation, and module-specific commands, rely on the repository scripts and READMEs rather than this narrative note:

- [Annotation module overview](../../annotation_data/01_annotation/README.md)
- [Resource preparation notes](../../annotation_data/01_annotation/RESOURCE_PREPARATION.md)
- [Dependency checker](../../annotation_data/01_annotation/check_annotation_dependencies.sh)
- [Data collection module](../../annotation_data/02_data_collect/README.md)
- [Figure module overview](../../analysis_figure/README.md)

If a step is described conceptually but does not link to a repository script, it should be treated as workflow context rather than a packaged, reproducible module in this demo.

## 1. Scope

This workflow starts after clean bins or representative MAGs have already been generated. It focuses on:

1. organizing clean bins / MAG inputs;
2. optional dereplication with dRep;
3. Prokka / COG annotation;
4. KofamScan / KOfam and KEGG pathway annotation;
5. eggNOG / GO-related annotation handling;
6. CAZy / dbCAN annotation;
7. annotation result organization;
8. abundance, taxonomy, metadata, and function integration;
9. downstream tables and visualizations.

Many real projects do not start from raw reads at this stage. Researchers may receive clean bins, representative MAGs, abundance matrices, taxonomy tables, or annotation outputs and then continue with downstream interpretation.

## 2. Common Inputs

Typical inputs include:

| Input | Description |
|---|---|
| `*.fa`, `*.fasta`, `*.fna` | MAG/bin genome sequences |
| `genome_info.csv` | MAG quality table, often including completeness and contamination |
| `metadata.csv` | sample groups or environmental metadata |
| `abundance_matrix.tsv` | MAG-by-sample abundance matrix |
| `taxonomy.tsv` | MAG taxonomy table |

A generic local project layout might look like:

```text
project/
├── bins/
├── metadata/
│   ├── genome_info.csv
│   ├── sample_metadata.csv
│   ├── abundance_matrix.tsv
│   └── taxonomy.tsv
├── results/
└── scripts/
```

Public documentation should use relative or placeholder paths, not private machine paths or real sample identifiers.

## 3. dRep Dereplication

When bins come from multiple samples or groups, similar genomes may appear repeatedly. Dereplication produces a non-redundant representative MAG set before annotation, phylogenetic analysis, or abundance comparison.

dRep compares genomes, clusters them by similarity, and chooses representative genomes according to quality. A common scoring idea is:

```text
Completeness - 5 * Contamination
```

A typical dRep command structure is:

```bash
dRep dereplicate results/drep_output \
  -g bins/*.fa \
  --genomeInfo metadata/genome_info.csv \
  -p 10 \
  -comp 50 -con 10 \
  -sa 0.95
```

This repository does not currently include a dedicated dRep script because the command is short and the exact inputs are project-specific. If dRep is used in a real analysis, record:

- input MAG list;
- genome quality table;
- completeness and contamination thresholds;
- ANI threshold;
- output representative MAG IDs;
- cluster membership table.

## 4. Prokka / COG Annotation

Prokka is used to predict genes, proteins, RNA features, and basic annotations from MAG FASTA files. Its protein FASTA output is commonly used by KofamScan, eggNOG-mapper, DIAMOND, and related functional annotation tools.

In this repository, the Prokka / COG module is documented here:

- [Prokka module README](../../annotation_data/01_annotation/prokka/README.md)
- [Prokka resource preparation script](../../annotation_data/01_annotation/prokka/prepare_prokka_resources.sh)
- [Prokka run script](../../annotation_data/01_annotation/prokka/prokka.sh)

Important outputs include:

| Output | Use |
|---|---|
| `.faa` | predicted proteins for downstream functional annotation |
| `.ffn` | predicted nucleotide sequences |
| `.gff` | genomic features and annotations |
| `.tsv` | tabular annotation summary |
| `.gbk` | GenBank-format annotation |

The repository includes Prokka post-processing helpers:

| File | Purpose |
|---|---|
| [prokka_fun_count.R](../../annotation_data/01_annotation/prokka/prokka_fun_count.R) | count Prokka functional annotation results |
| [prokka_cog_annotation.R](../../annotation_data/01_annotation/prokka/prokka_cog_annotation.R) | annotate COG IDs from Prokka-derived outputs |
| [prokka_cog_count_annotation.R](../../annotation_data/01_annotation/prokka/prokka_cog_count_annotation.R) | summarize COG category counts |
| [prokka_cog_count_annotation_bar.R](../../annotation_data/01_annotation/prokka/prokka_cog_count_annotation_bar.R) | plot COG category summaries |

COG mapping resources such as `cog_anno.txt` and `cog_category.txt` are not directly committed. They should be prepared locally with [prepare_prokka_resources.sh](../../annotation_data/01_annotation/prokka/prepare_prokka_resources.sh).

## 5. KofamScan / KOfam / KEGG Annotation

KofamScan assigns proteins to KEGG Orthology terms using KOfam HMM profiles. KO annotations can then be mapped to KEGG pathways to summarize metabolic or functional potential.

In this repository, the KEGG / KOfam module is documented here:

- [KEGG / KOfam module README](../../annotation_data/01_annotation/kegg/README.md)
- [KEGG / KOfam resource preparation script](../../annotation_data/01_annotation/kegg/prepare_kegg_resources.sh)
- [KEGG / KOfam run script](../../annotation_data/01_annotation/kegg/run_kegg_kofamscan.sh)

The module expects or prepares resources such as:

| Resource | Purpose |
|---|---|
| `profiles/` | KOfam HMM profile database |
| `ko_list` | KOfam thresholds and KO metadata |
| `KEGG_orthology2pathway.txt` | KO-to-pathway mapping |
| `pathway_annotation.txt` | pathway names and hierarchy |
| `ko_mapping.txt` | detailed KO annotations |

These resources may be large or derived from external databases, so they are not committed directly. Their public preparation path is documented in [RESOURCE_PREPARATION.md](../../annotation_data/01_annotation/RESOURCE_PREPARATION.md).

The KEGG post-processing scripts are:

| File | Purpose |
|---|---|
| [kofamscan_annotation.R](../../annotation_data/01_annotation/kegg/kofamscan_annotation.R) | organize KofamScan output into KO-gene tables |
| [kegg_level_annotation.R](../../annotation_data/01_annotation/kegg/kegg_level_annotation.R) | map KO results to pathway-level annotations |
| [kegg_pathway_level_bar.R](../../annotation_data/01_annotation/kegg/kegg_pathway_level_bar.R) | plot KEGG pathway-level summaries |

KofamScan output represents functional potential and should not be interpreted as direct gene expression or metabolic activity.

## 6. eggNOG / GO Handling

eggNOG-mapper can annotate proteins with GO terms, COG categories, KEGG KOs, EC numbers, ortholog groups, and functional descriptions. However, full eggNOG-mapper annotation can require large databases, disk space, and substantial compute.

In this repository, eggNOG / GO guidance is kept in the GO module:

- [GO module README](../../annotation_data/01_annotation/go/README.md)
- [GO resource preparation script](../../annotation_data/01_annotation/go/prepare_go_resources.sh)
- [GO post-processing script](../../annotation_data/01_annotation/go/run_GO.sh)

The GO module should be treated as optional if local compute or network conditions are limiting. The repository focuses on recording how resources should be prepared and how GO-like outputs can be summarized, rather than requiring every user to run a full large-scale eggNOG-mapper analysis.

Common eggNOG-mapper output files include:

```text
*.emapper.annotations
*.emapper.seed_orthologs
*.emapper.hits
```

The `.emapper.annotations` table is typically the main source for GO, COG, KEGG, EC, and description fields.

## 7. CAZy / dbCAN Annotation

CAZyme annotation identifies enzyme families related to carbohydrate synthesis, degradation, and modification.

Common CAZyme classes include:

| Class | Meaning |
|---|---|
| GH | Glycoside Hydrolases |
| GT | GlycosylTransferases |
| AA | Auxiliary Activities |
| CE | Carbohydrate Esterases |
| PL | Polysaccharide Lyases |
| CBM | Carbohydrate-Binding Modules |

In this repository, CAZy / dbCAN-related annotation is documented here:

- [CAZy module README](../../annotation_data/01_annotation/cazy/README.md)
- [CAZy resource preparation script](../../annotation_data/01_annotation/cazy/prepare_cazy_resources.sh)
- [CAZy run script](../../annotation_data/01_annotation/cazy/run_cazy.sh)

This English note does not maintain separate DIAMOND database-building or `blastp` commands. Use the module README and scripts so command parameters and database paths stay aligned with the repository.

After annotation, CAZyme outputs usually need filtering and summarization:

- filter by e-value, identity, alignment length, or coverage;
- extract CAZyme family;
- count families per MAG;
- summarize by CAZyme class;
- format the result as long or wide tables for plotting.

Example output table:

```text
MAG_ID    CAZy_family    CAZy_class    gene_count
MAG_001   GH13           GH            5
MAG_001   GT2            GT            3
MAG_002   AA3            AA            2
```

## 8. Organizing Annotation Tables

Common downstream annotation categories include:

| Category | Notes |
|---|---|
| COG | broad functional categories from Prokka / COG or eggNOG-derived outputs |
| GO | Biological Process, Molecular Function, and Cellular Component terms |
| KEGG | KO IDs, pathway IDs, modules, and descriptions |
| EC | enzyme classification numbers |
| RNA | rRNA, tRNA, tmRNA, and other RNA features predicted by tools such as Prokka |
| CAZyme | CAZy families and CAZyme classes |

When multiple annotation sources produce overlapping fields, choose a primary source for each analysis and document that choice. For example, KEGG annotations from KofamScan and eggNOG-mapper may differ because they use different methods and databases.

## 9. Integrating Annotation With Abundance And Taxonomy

After annotation, downstream analysis usually merges:

1. representative MAG IDs;
2. taxonomy;
3. MAG abundance matrix;
4. functional annotation;
5. sample metadata or group information.

The critical requirement is stable ID matching across all tables.

Common table formats include:

```text
MAG_ID    Phylum    Class    Order    Family    Genus
MAG_001   ...       ...      ...      ...       ...
```

```text
MAG_ID    Sample_ID    Group    Abundance
MAG_001   Sample_1     Group_A  0.123
MAG_001   Sample_2     Group_B  0.045
```

```text
MAG_ID    Function_ID    Function_type    Presence
MAG_001   K00001         KEGG_KO          1
MAG_001   GH13           CAZyme           1
```

The repository's data collection entry point is:

- [annotation_data/02_data_collect/run_data_collect.sh](../../annotation_data/02_data_collect/run_data_collect.sh)
- [annotation_data/02_data_collect/README.md](../../annotation_data/02_data_collect/README.md)

## 10. Reproducibility Checklist

For public sharing, do not include private paths, private sample IDs, raw reads, private MAG FASTA files, or external database files with unclear redistribution rights.

For local reproducibility, record:

- commands and parameters used for dRep, if used;
- annotation modules run;
- software versions or conda environment exports;
- database sources and download dates;
- resource preparation scripts used;
- input and output folder structure;
- MAG ID and sample ID conventions;
- whether abundance values are coverage, relative abundance, TPM-like values, or another metric.

Use the dependency checker before running annotation modules:

```bash
bash annotation_data/01_annotation/check_annotation_dependencies.sh
```

The resource preparation summary is maintained in:

- [annotation_data/01_annotation/RESOURCE_PREPARATION.md](../../annotation_data/01_annotation/RESOURCE_PREPARATION.md)

## 11. Summary

A practical downstream MAG annotation workflow can be summarized as:

```text
clean bins / MAGs
  -> optional dRep dereplication to representative MAGs
  -> Prokka gene and protein prediction
  -> KofamScan / eggNOG / DIAMOND-style functional annotation
  -> KEGG, GO, COG, EC, and CAZyme table organization
  -> merge abundance, taxonomy, and sample metadata
  -> statistical summaries and visualizations
```

In this repository, the core emphasis is not to redistribute private datasets or large external databases. Instead, the goal is to document how a MAG downstream workflow can be organized in a public-safe, reproducible, and beginner-readable way.
