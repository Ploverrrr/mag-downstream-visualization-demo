# Local Environment And Resource Preparation

This document records the local environments and external resources needed by the annotation workflow templates.

The repository does not redistribute private MAGs, third-party databases, or database-derived mapping tables. Prepare those files locally, confirm that their licenses allow your intended use, and keep them out of public version control.

## Verified Local Environments

The original local workstation used these conda environments:

| Module | Recommended conda environment | Key commands observed locally |
| --- | --- | --- |
| Prokka / COG | `prokka` | `prokka 1.15.6`, `Rscript` |
| KEGG / KOfam | `metagenome` | `exec_annotation 1.3.0`, `Rscript` |
| CAZy / DIAMOND | `CAZy` | `diamond 2.1.23`, `python3`, `Rscript` |
| GO / eggNOG-mapper | `metagenome` | `emapper.py 2.1.13`, `diamond`, `Rscript` |
| PhyloPhlAn / Circos | `PhyloPhlAn` | `phylophlan 3.1.68`, `circos 0.69-8`, `Rscript` |

R plotting helpers use a small shared set of packages:

```text
ggplot2, dplyr, tidyr, readr, stringr, scales, vegan, ape, ggtree,
reshape, pheatmap, RColorBrewer
```

Use the read-only checker after activating the relevant environment:

```bash
bash annotation_data/01_annotation/check_annotation_dependencies.sh --module prokka
bash annotation_data/01_annotation/check_annotation_dependencies.sh --module kegg
bash annotation_data/01_annotation/check_annotation_dependencies.sh --module cazy
bash annotation_data/01_annotation/check_annotation_dependencies.sh --module go
bash annotation_data/01_annotation/check_annotation_dependencies.sh --module phylo
```

## One-Step Resource Helpers

Run these helpers from `annotation_data/01_annotation/` to prepare local resources:

```bash
bash prokka/prepare_prokka_resources.sh
bash kegg/prepare_kegg_resources.sh
bash cazy/prepare_cazy_resources.sh
bash go/prepare_go_resources.sh
bash phylo/prepare_phylo_resources.sh
```

Common options:

```text
--force              overwrite existing prepared files
--no-reference       do not copy from a local reference folder
--no-download        do not download public resources
--reference-root PATH
```

The scripts do not contain any default private/local path. If you have a private local annotation folder with already prepared resources, pass it explicitly:

```bash
bash go/prepare_go_resources.sh --reference-root /path/to/private/01_annotation
```

You can also set `ANNOTATION_REFERENCE_ROOT=/path/to/private/01_annotation`.

The helpers only prepare databases and mapping tables. They do not run annotation workflows.

## Download Verification Policy

Commands in the "verified download source" sections below were probed from the terminal on 2026-06-14. For large files, verification means a short `curl` range or timed download successfully began transferring bytes. It does not mean the full multi-GB file was downloaded into this repository.

Commands marked "not fully verified" are official tool commands or plausible upstream resources, but this terminal session could not confirm a successful transfer.

## MAG/bin FASTA Inputs

Expected local paths:

```text
annotation_data/01_annotation/bin_raw/*.fa
annotation_data/01_annotation/bin_raw/*.fasta
annotation_data/01_annotation/bin_raw/*.fna
```

These are project-specific MAG/bin genome FASTA files. They are not downloadable from this repository.

## Prokka / COG Resources

Expected local paths:

```text
annotation_data/01_annotation/prokka/cog_anno.txt
annotation_data/01_annotation/prokka/cog_category.txt
```

Preparation helper:

```bash
cd annotation_data/01_annotation
bash prokka/prepare_prokka_resources.sh
```

The workflow expects:

- `cog_anno.txt`: a tab-delimited table with a `COG` column.
- `cog_category.txt`: a tab-delimited table with a `func` column and plotting category columns such as `level_1`.

### Verified Download Source

NCBI COG2024 data index and selected source files were reachable:

```bash
curl --fail --location --output COG2024_data_index.html \
  https://ftp.ncbi.nlm.nih.gov/pub/COG/COG2024/data/

curl --fail --location --output cog-24.def.tab \
  https://ftp.ncbi.nlm.nih.gov/pub/COG/COG2024/data/cog-24.def.tab

curl --fail --location --output cog-24.fun.tab \
  https://ftp.ncbi.nlm.nih.gov/pub/COG/COG2024/data/cog-24.fun.tab

curl --fail --location --output cog-24.mapping.tab \
  https://ftp.ncbi.nlm.nih.gov/pub/COG/COG2024/data/cog-24.mapping.tab
```

These source files are not a drop-in replacement for `cog_anno.txt` and `cog_category.txt`. Normalize them locally to the columns expected by the scripts before running `prokka/prokka.sh`.

The preparation helper performs this normalization automatically when it uses public COG2024 downloads.

## KEGG / KOfam Resources

Expected local paths:

```text
annotation_data/01_annotation/kegg/profiles/
annotation_data/01_annotation/kegg/ko_list
annotation_data/01_annotation/kegg/KEGG_orthology2pathway.txt
annotation_data/01_annotation/kegg/pathway_annotation.txt
annotation_data/01_annotation/kegg/ko_mapping.txt
```

Preparation helper:

```bash
cd annotation_data/01_annotation
bash kegg/prepare_kegg_resources.sh
```

Install KOfamScan in the environment used for KEGG annotation:

```bash
conda activate metagenome
conda install -c bioconda kofamscan
```

### Verified Download Source

Run from `annotation_data/01_annotation/kegg/`:

```bash
curl --fail --location --output ko_list.gz \
  https://www.genome.jp/ftp/db/kofam/ko_list.gz

gzip -dc ko_list.gz > ko_list

curl --fail --location --output profiles.tar.gz \
  https://www.genome.jp/ftp/db/kofam/profiles.tar.gz

tar -xzf profiles.tar.gz
```

KEGG REST source tables were also reachable:

```bash
curl --fail --location --output KEGG_orthology2pathway.raw.tsv \
  https://rest.kegg.jp/link/pathway/ko

curl --fail --location --output pathway_annotation.raw.tsv \
  https://rest.kegg.jp/list/pathway

curl --fail --location --output ko_mapping.raw.tsv \
  https://rest.kegg.jp/list/ko
```

Normalize the raw REST tables to the script's expected headers:

```bash
awk -F '\t' 'BEGIN{OFS="\t"; print "k_id","pathway_id"} {ko=$1; path=$2; sub(/^ko:/,"",ko); sub(/^path:/,"",path); if (path ~ /^map/) print ko,path}' \
  KEGG_orthology2pathway.raw.tsv > KEGG_orthology2pathway.txt

awk -F '\t' 'BEGIN{OFS="\t"; print "pathway_id","pathway_name"} {print $1,$2}' \
  pathway_annotation.raw.tsv > pathway_annotation.txt

awk -F '\t' 'BEGIN{OFS="\t"; print "k_id","ko_description"} {print $1,$2}' \
  ko_mapping.raw.tsv > ko_mapping.txt
```

The preparation helper performs these normalization steps automatically when it uses public KEGG REST downloads. If the local reference folder is available, it copies the known-good local mapping tables instead.

## CAZy / dbCAN Resources

Expected local path:

```text
annotation_data/01_annotation/cazy/CAZy/CAZy.dmnd
```

Preparation helper:

```bash
cd annotation_data/01_annotation
bash cazy/prepare_cazy_resources.sh
```

The workflow also accepts the older local filename:

```text
annotation_data/01_annotation/cazy/CAZy/CAZyDB.07262023.dmnd
```

### Verified Download Source

The dbCAN S3 listing for `db_v5-2_9-13-2025` was reachable, and range probes succeeded for `CAZy.dmnd`, `CAZyDB.07242025.fa`, and `dbCAN.hmm`.

Run from `annotation_data/01_annotation/cazy/`:

```bash
mkdir -p CAZy

curl --fail --location --output CAZy/CAZy.dmnd \
  https://dbcan.s3.us-west-2.amazonaws.com/db_v5-2_9-13-2025/CAZy.dmnd
```

Optional source FASTA and HMM resources:

```bash
curl --fail --location --output CAZy/CAZyDB.07242025.fa \
  https://dbcan.s3.us-west-2.amazonaws.com/db_v5-2_9-13-2025/CAZyDB.07242025.fa

curl --fail --location --output CAZy/dbCAN.hmm \
  https://dbcan.s3.us-west-2.amazonaws.com/db_v5-2_9-13-2025/dbCAN.hmm
```

The full `CAZy.dmnd` file is about 2.2 GB, so do not commit it.

## GO / eggNOG-mapper Resources

Expected local paths:

```text
annotation_data/01_annotation/go/eggnog/
annotation_data/01_annotation/go/eggnog/eggnog.db
annotation_data/01_annotation/go/eggnog/eggnog_proteins.dmnd
annotation_data/01_annotation/go/go.annotation.txt
```

Preparation helper:

```bash
cd annotation_data/01_annotation
bash go/prepare_go_resources.sh
```

`go.annotation.txt` is generated from the official Gene Ontology `go-basic.obo` file when public downloads are available. If network access to the GO ontology endpoint fails, provide an equivalent table manually or pass `--reference-root /path/to/private/01_annotation`.

Install eggNOG-mapper in the environment used for GO annotation:

```bash
conda create -n metagenome python=3.10 -y
conda activate metagenome
conda install -c bioconda -c conda-forge eggnog-mapper -y
emapper.py --version
```

### Gene Ontology Source

The preparation helper generates `go.annotation.txt` from:

```text
http://purl.obolibrary.org/obo/go/go-basic.obo
https://current.geneontology.org/ontology/go-basic.obo
```

The generated table has these columns:

```text
go_id	category	go_term
```

GO namespaces are mapped as:

```text
biological_process  -> Process
molecular_function  -> Function
cellular_component  -> Component
```

The Gene Ontology ontology is distributed under CC BY 4.0. Keep attribution in this README if you commit a generated `go.annotation.txt` table.

### Verified eggNOG Download Source

The `eggnog6.embl.de` download host was reachable, and range probes succeeded for the main SQLite database, DIAMOND protein database, and taxonomy archive.

Run from `annotation_data/01_annotation/go/eggnog/`:

```bash
curl --fail --location --output eggnog.db.gz \
  http://eggnog6.embl.de/download/emapperdb-5.0.2/eggnog.db.gz

gunzip eggnog.db.gz

curl --fail --location --output eggnog_proteins.dmnd.gz \
  http://eggnog6.embl.de/download/emapperdb-5.0.2/eggnog_proteins.dmnd.gz

gunzip eggnog_proteins.dmnd.gz

curl --fail --location --output eggnog.taxa.tar.gz \
  http://eggnog6.embl.de/download/emapperdb-5.0.2/eggnog.taxa.tar.gz

tar -xzf eggnog.taxa.tar.gz
```

The main files are large: `eggnog.db.gz` is about 6 GB and `eggnog_proteins.dmnd.gz` is about 5 GB. Do not commit downloaded database files.

### Alternative Official Downloader

The installed eggNOG-mapper downloader is available, but in this audit it generated older `eggnogdb.embl.de` URLs that did not resolve from the terminal. If it works on your network, it is still a valid official setup route:

```bash
mkdir -p annotation_data/01_annotation/go/eggnog

download_eggnog_data.py -y -s \
  --data_dir annotation_data/01_annotation/go/eggnog
```

The local `emapper.py --version` command reported that eggNOG-mapper expects eggNOG DB version `5.0.2`.

## PhyloPhlAn / Circos Resources

Expected local resources:

```text
annotation_data/01_annotation/phylophlan_databases/phylophlan/
annotation_data/01_annotation/phylo/supermatrix_aa.cfg
PhyloPhlAn database name: phylophlan
```

Preparation helper:

```bash
cd annotation_data/01_annotation
bash phylo/prepare_phylo_resources.sh
```

### Verified Download Source

The PhyloPhlAn HTTP database index and `taxa2core.txt` were reachable:

```bash
curl --fail --location --output taxa2core.txt \
  http://cmprod1.cibio.unitn.it/databases/PhyloPhlAn/taxa2core.txt
```

The required `phylophlan` marker database is prepared by `phylo/prepare_phylo_resources.sh`. The script downloads:

```bash
curl --fail --location --output phylophlan.tar \
  http://cmprod1.cibio.unitn.it/databases/PhyloPhlAn/phylophlan.tar

curl --fail --location --output phylophlan.md5 \
  http://cmprod1.cibio.unitn.it/databases/PhyloPhlAn/phylophlan.md5
```

If the primary HTTP host is unavailable, the script falls back to the Zenodo mirror:

```bash
curl --fail --location --output phylophlan.tar \
  'https://zenodo.org/record/4005620/files/phylophlan.tar?download=1'

curl --fail --location --output phylophlan.md5 \
  'https://zenodo.org/record/4005620/files/phylophlan.md5?download=1'
```

The installed setup helper is available in the `PhyloPhlAn` environment:

```bash
conda activate PhyloPhlAn
phylophlan_setup_database --help
```

The workflow script passes `--databases_folder phylophlan_databases` when it calls PhyloPhlAn. This is the main missing piece that has to be prepared before the optional tree step can run. Review `phylo/supermatrix_aa.cfg` after installation because configuration files can contain machine-specific executable paths.
