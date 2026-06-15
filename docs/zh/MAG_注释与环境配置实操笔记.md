# MAG 注释与环境配置实操笔记

> 本文是从个人实操笔记整理而来的公开仓库中文文档草稿，用于说明 MAG 注释、环境配置和下游分析衔接。
> 文中路径、文件名和命令结构尽量使用通用示例，不包含私有项目路径或真实样本信息。

> 说明：这是一份适合公开分享的 MAG 注释实操笔记。
> 本笔记保留实际分析中常见的软件、命令结构、文件格式和流程衔接，但不记录本地绝对路径、具体项目编号、具体样本数量、外部数据交付细节或其他敏感信息。
> 如果涉及个人电脑路径或项目内部文件名，统一改写为通用占位符。

> 可信度说明：本文优先作为中文流程说明使用。环境配置、数据库下载和模块运行方式以本仓库中已经整理过的 README 与脚本为准，尤其是 [`annotation_data/01_annotation/README.md`](../../annotation_data/01_annotation/README.md)、[`annotation_data/01_annotation/RESOURCE_PREPARATION.md`](../../annotation_data/01_annotation/RESOURCE_PREPARATION.md) 和 [`annotation_data/01_annotation/check_annotation_dependencies.sh`](../../annotation_data/01_annotation/check_annotation_dependencies.sh)。如果本文只描述概念而没有给出 repo 内部链接，表示该步骤目前没有在本 demo 中封装为可复现模块。

---

# 0. 本文件记录范围

这份笔记对应的是 clean bins / representative MAGs 之后的实操部分，主要包括：

1. clean bins 整理；
2. dRep 去冗余；
3. Prokka 注释；
4. KofamScan / KOfam 数据库注释；
5. eggNOG-mapper / eggNOG 数据库注释；
6. CAZyme / DIAMOND 注释；
7. 注释结果整理、统计和画图；
8. 丰度矩阵、taxonomy 信息与注释结果整合。

这类分析不一定都从 raw reads 开始。很多实际项目中，研究者可能直接拿到 clean bins、representative MAGs、丰度矩阵或 taxonomy 结果，然后继续做功能注释和下游分析。

---

# 1. 数据起点与输入文件

## 1.1 常见输入

MAG 注释与下游分析的常见起点可以是已经经过质量控制的 clean bins / MAGs。

常见输入文件包括：

| 文件类型                         | 说明                                                   |
| ---------------------------- | ---------------------------------------------------- |
| `*.fa` / `*.fasta` / `*.fna` | bin / MAG 的基因组序列文件                                   |
| `genome_info.csv`            | 每个 bin / MAG 的质量信息表，可包含 completeness、contamination 等 |
| `metadata.csv`               | 样本分组信息或环境变量信息                                        |
| `abundance_matrix.tsv`       | MAG × sample 丰度矩阵                                    |
| `taxonomy.tsv`               | MAG taxonomy 注释结果                                    |

## 1.2 推荐整理方式

为了后续批量处理，可以把输入文件整理成类似结构：

```text
project/
├── bins/
│   ├── bin_001.fa
│   ├── bin_002.fa
│   └── ...
├── metadata/
│   ├── genome_info.csv
│   ├── sample_metadata.csv
│   ├── abundance_matrix.tsv
│   └── taxonomy.tsv
├── results/
└── scripts/
```

公开笔记中建议只写这种相对路径或示例路径，不写本机绝对路径。

---

# 2. dRep 去冗余

## 2.1 为什么要做 dRep

当 bins 来自多个样本或多个组别时，不同来源的 bins 之间可能存在高度相似或重复的 MAGs。

因此，在进行功能注释、进化树构建或丰度分析前，通常需要先进行全集去冗余，得到一套非冗余 representative MAGs。

`dRep` 会计算 genomes / MAGs 两两之间的相似度，并根据 ANI 阈值进行聚类。常见做法是使用 ANI > 95% 作为 species-level 的近似界限。

在每个 cluster 中，`dRep` 会根据质量评分选择代表性 MAG。常见评分逻辑包括：

```text
Completeness - 5 × Contamination
```

---

## 2.2 dRep 命令结构

本仓库目前没有单独提供 dRep 运行脚本，因为这一步通常命令较短，且具体输入文件、quality table 和线程数会随项目变化。下面只保留一个实际分析中常见的命令结构示例，用于说明参数含义；它不属于本 demo 已封装的可复现模块。

```bash
dRep dereplicate results/drep_output \
  -g bins/*.fa \
  --genomeInfo metadata/genome_info.csv \
  -p 10 \
  -comp 50 -con 10 \
  -sa 0.95
```

## 2.3 参数说明

| 参数                                      | 含义                    |
| --------------------------------------- | --------------------- |
| `results/drep_output`                   | dRep 输出目录             |
| `-g bins/*.fa`                          | 输入 bins / MAGs 序列文件   |
| `--genomeInfo metadata/genome_info.csv` | 输入 genome quality 信息表 |
| `-p 10`                                 | 使用线程数                 |
| `-comp 50`                              | completeness 最低阈值     |
| `-con 10`                               | contamination 最高阈值    |
| `-sa 0.95`                              | secondary ANI 阈值      |

## 2.4 需要记录的结果文件

运行 dRep 后，建议记录以下信息：

* 输出目录位置；
* representative MAGs 的文件夹；
* representative MAGs 的 ID 列表；
* dRep 聚类结果表；
* 每个 representative MAG 对应的原始 MAG 来源；
* 最终用于下游注释的 MAG 文件集合。

---

# 3. 丰度矩阵与 taxonomy 信息

## 3.1 丰度矩阵的作用

得到 representative MAGs 后，需要知道这些 MAGs 在不同样本中的丰度，才能进行生态学比较。

常见丰度矩阵格式如下：

```text
MAG_ID    Sample_1    Sample_2    Sample_3
MAG_001   0.123       0.045       0.000
MAG_002   0.000       0.234       0.056
MAG_003   0.018       0.020       0.031
```

常见数值类型包括：

* relative abundance；
* TPM-like value；
* coverage；
* reads per million 标准化值；
* 其他 abundance 指标。

具体含义需要根据使用的软件或数据说明确认。

---

## 3.2 taxonomy 表格式

常见 taxonomy 表可以整理为：

```text
MAG_ID    Domain    Phylum    Class    Order    Family    Genus    Species
MAG_001   d__Bacteria    p__...    c__...    o__...    f__...    g__...    s__...
MAG_002   d__Bacteria    p__...    c__...    o__...    f__...    g__...    s__...
```

关键是保证 `MAG_ID` 与丰度矩阵、功能注释结果中的 ID 一致。

---

# 4. Prokka 注释

## 4.1 这一步的目的

这一步使用 `Prokka` 对 MAGs 进行基因预测和基础功能注释，并生成后续功能注释流程常用的蛋白序列文件。

在 MAG 下游分析中，Prokka 通常作为基础注释步骤。它可以从 MAG fasta 文件中预测基因、蛋白序列和 RNA 元件，并输出 `.faa`、`.gff`、`.tsv` 等文件。后续的 KofamScan、eggNOG-mapper、DIAMOND 等功能注释流程通常会继续使用 Prokka 输出的蛋白序列文件。

本流程的整体逻辑可以概括为：

```text
MAG fasta 文件
  → 批量运行 Prokka
  → 收集 .tsv 和 .gff 输出
  → 从 .gff 提取标准 9 列注释信息
  → 使用 R 脚本统计 Prokka 注释结果
  → 从 .tsv 中提取 COG 信息
  → COG 注释映射与分类统计
  → 绘制 COG 分类柱形图
```

---

## 4.2 输入文件

本流程的主要输入是 MAG 的基因组序列文件，例如：

```text
bins/*.fa
bins/*.fasta
bins/*.fna
```

每个 fasta 文件对应一个 MAG 或 bin。

公开分享时可以使用类似目录结构：

```text
project/
├── bins/
├── results/
│   └── prokka/
└── scripts/
```

---

## 4.3 输出文件

Prokka 对每个 MAG 运行后，会生成一组注释结果文件。常见重要输出包括：

|输出文件|用途|
|---|---|
|`.faa`|预测蛋白序列，下游 KofamScan、eggNOG-mapper、DIAMOND 常用输入|
|`.ffn`|预测基因的核酸序列|
|`.gff`|综合注释文件，包含基因位置和注释信息|
|`.tsv`|表格化注释结果，便于后续统计|
|`.gbk`|GenBank 格式注释文件|

后续 R 脚本会进一步整理 Prokka 输出，例如：

```text
从 .gff 提取标准注释表
统计每个 MAG 的注释结果
提取和整理 COG 注释信息
统计 COG 分类
绘制 COG 分类柱形图
```

---

## 4.4 软件与环境依赖

本流程使用的主要软件是 Prokka 和 R / Rscript。公开 repo 中的可复现说明以 Prokka 模块文档为准：

- 模块说明：[`annotation_data/01_annotation/prokka/README.md`](../../annotation_data/01_annotation/prokka/README.md)
- 资源准备脚本：[`annotation_data/01_annotation/prokka/prepare_prokka_resources.sh`](../../annotation_data/01_annotation/prokka/prepare_prokka_resources.sh)
- 运行脚本：[`annotation_data/01_annotation/prokka/prokka.sh`](../../annotation_data/01_annotation/prokka/prokka.sh)
- 依赖检查：[`annotation_data/01_annotation/check_annotation_dependencies.sh`](../../annotation_data/01_annotation/check_annotation_dependencies.sh)

本流程中 Prokka 主要依赖包括：

```text
prokka
prodigal
aragorn
barrnap
blast
hmmer
infernal
minced
parallel
tbl2asn / tbl2asn-forever
perl / bioperl
```

其中，`prodigal` 用于基因预测，`aragorn` 用于 tRNA / tmRNA 预测，`barrnap` 可用于 rRNA 预测，`blast`、`hmmer` 和 `infernal` 用于不同类型的序列或 profile 比对。

此外，本流程后续会调用 R 脚本对 Prokka 输出进行整理、COG 注释统计和绘图。具体 R 依赖和资源文件要求以 Prokka 模块 README 和依赖检查脚本为准。

---

## 4.5 数据库或附件说明

Prokka 自带或调用多个基础注释数据库和依赖工具。Prokka 后处理还会用到 COG 相关映射文件。本仓库中实际保留的 Prokka 模块文件包括：

|文件|用途|
|---|---|
|[`prokka_fun_count.R`](../../annotation_data/01_annotation/prokka/prokka_fun_count.R)|统计 Prokka 注释结果|
|[`prokka_cog_annotation.R`](../../annotation_data/01_annotation/prokka/prokka_cog_annotation.R)|从 Prokka 结果中整理 COG 注释信息|
|[`prokka_cog_count_annotation.R`](../../annotation_data/01_annotation/prokka/prokka_cog_count_annotation.R)|对 COG 注释结果进行分类统计|
|[`prokka_cog_count_annotation_bar.R`](../../annotation_data/01_annotation/prokka/prokka_cog_count_annotation_bar.R)|绘制 COG 分类柱形图|
|`cog_anno.txt`|COG 注释映射文件，由 [`prepare_prokka_resources.sh`](../../annotation_data/01_annotation/prokka/prepare_prokka_resources.sh) 准备，不随仓库直接提供|
|`cog_category.txt`|COG category 分类说明文件，由 [`prepare_prokka_resources.sh`](../../annotation_data/01_annotation/prokka/prepare_prokka_resources.sh) 准备，不随仓库直接提供|

---

## 4.6 注意事项

1. Prokka 的输入通常是 MAG fasta 文件，后续 KofamScan、eggNOG-mapper 和 DIAMOND 等功能注释流程常使用 Prokka 输出的 `.faa` 蛋白序列文件。
    
2. 不同 Prokka 版本或不同运行参数可能导致输出文件内容略有差异，正式使用前建议检查输出表格的列名和格式。
    
3. 本脚本从 Prokka `.tsv` 文件中提取 COG 信息时，默认 COG 位于第 6 列。不同版本或不同参数输出的 `.tsv` 表头可能不同，实际使用前建议先检查 `.tsv` 文件列名。
    
4. COG 分类统计依赖额外映射文件，例如 `cog_anno.txt` 和 `cog_category.txt`。本仓库通过 [`prepare_prokka_resources.sh`](../../annotation_data/01_annotation/prokka/prepare_prokka_resources.sh) 记录公开资源准备方式，不直接提交大型或来源受限的数据库文件。

---

# 5. KofamScan / KOfam 数据库注释

## 5.1 这一步的目的

这一步使用 `KofamScan` 基于 KOfam HMM profile 数据库，对 Prokka 预测得到的蛋白序列进行 KEGG Orthology，也就是 KO 注释。

在 MAG 下游分析中，KO 注释可以进一步映射到 KEGG pathway，用于概括 MAG 中可能存在的代谢通路、环境适应相关功能和其他功能潜力。

本流程的整体逻辑可以概括为：

```text
Prokka 输出的 .faa 蛋白序列
  → KofamScan 注释 KO
  → 整理 KO-gene 对应表
  → 将 KO 映射到 KEGG pathway
  → 统计每个 pathway 中的 KO / gene 数量
  → 补充 pathway 层级分类注释
  → 绘制 KEGG pathway 分类柱形图
  → 输出 KO 详细注释表
```

---

## 5.2 输入文件

本流程的主要输入是 Prokka 输出的蛋白序列文件：

```text
results/prokka/*/*.faa
```

每个 `.faa` 文件对应一个 MAG 的预测蛋白序列。

此外，KEGG 后处理还需要准备 KO 与 pathway 的映射表，以及 pathway 和 KO 的注释信息表。

这些资源文件不直接提交到仓库中，应由 [`prepare_kegg_resources.sh`](../../annotation_data/01_annotation/kegg/prepare_kegg_resources.sh) 准备或检查。该脚本对应的目标资源包括：

|文件|用途|
|---|---|
| `profiles/` |KOfam HMM profile 数据库，由 [`prepare_kegg_resources.sh`](../../annotation_data/01_annotation/kegg/prepare_kegg_resources.sh) 准备|
| `ko_list` |KofamScan 判断 KO 命中的阈值和 KO 信息，由 [`prepare_kegg_resources.sh`](../../annotation_data/01_annotation/kegg/prepare_kegg_resources.sh) 准备|
| `KEGG_orthology2pathway.txt` |将 KO ID 映射到 KEGG pathway，由 [`prepare_kegg_resources.sh`](../../annotation_data/01_annotation/kegg/prepare_kegg_resources.sh) 生成或检查|
| `pathway_annotation.txt` |给 pathway ID 补充 pathway 名称和层级分类，由 [`prepare_kegg_resources.sh`](../../annotation_data/01_annotation/kegg/prepare_kegg_resources.sh) 生成或检查|
| `ko_mapping.txt` |给 KO ID 补充详细功能注释，由 [`prepare_kegg_resources.sh`](../../annotation_data/01_annotation/kegg/prepare_kegg_resources.sh) 生成或检查|

---

## 5.3 输出文件

每个 MAG 经过 KofamScan 和后处理后，常见输出包括：

```text
*_kegg_raw.txt
*_kegg.txt
*_kegg_pathway.txt
*_kegg_pathway_num.txt
*_kegg_pathway_num_annotation.txt
*_kegg_pathway_num_annotation.pdf
*_kegg_annotation.txt
```

各文件含义如下：

|输出文件|含义|
|---|---|
| `*_kegg_raw.txt` |KofamScan 原始输出|
| `*_kegg.txt` |整理后的 KO 与 gene ID 对应表|
| `*_kegg_pathway.txt` |KO 对应的 KEGG pathway 信息|
| `*_kegg_pathway_num.txt` |每个 pathway 中 KO / gene 的数量统计|
| `*_kegg_pathway_num_annotation.txt` |补充 pathway 层级分类后的统计表|
| `*_kegg_pathway_num_annotation.pdf` |KEGG pathway 分类柱形图|
| `*_kegg_annotation.txt` |KO 的详细功能注释结果|

公开分享时可以使用类似目录结构：

```text
project/
├── results/
│   ├── prokka/
│   └── kegg/
├── database/
│   ├── kofam/
│   └── kegg_mapping/
└── scripts/
```

---

## 5.4 软件与环境依赖

本流程使用的主要软件是 KofamScan 和 R / Rscript。公开 repo 中的可复现说明以 KEGG / KOfam 模块文档为准：

- 模块说明：[`annotation_data/01_annotation/kegg/README.md`](../../annotation_data/01_annotation/kegg/README.md)
- 资源准备脚本：[`annotation_data/01_annotation/kegg/prepare_kegg_resources.sh`](../../annotation_data/01_annotation/kegg/prepare_kegg_resources.sh)
- 运行脚本：[`annotation_data/01_annotation/kegg/run_kegg_kofamscan.sh`](../../annotation_data/01_annotation/kegg/run_kegg_kofamscan.sh)
- 依赖检查：[`annotation_data/01_annotation/check_annotation_dependencies.sh`](../../annotation_data/01_annotation/check_annotation_dependencies.sh)

KofamScan 的核心命令是 `exec_annotation`，但具体安装、数据库路径和 R 后处理依赖应以模块 README 与依赖检查脚本为准。

---

## 5.5 KOfam 数据库说明

KofamScan 运行需要 KOfam 数据库，至少包括：

```text
profiles/
ko_list
```

由于 KOfam profile 数据库体积较大，公开分享代码时通常不随附件提供数据库本体，建议读者自行下载。

本仓库将 KOfam 和 KEGG 映射表的准备方式集中记录在 [`prepare_kegg_resources.sh`](../../annotation_data/01_annotation/kegg/prepare_kegg_resources.sh) 和 [`RESOURCE_PREPARATION.md`](../../annotation_data/01_annotation/RESOURCE_PREPARATION.md) 中。中文笔记不再重复维护下载命令，以避免公开链接或数据库版本变化后出现不一致。

---

## 5.6 KEGG 映射表说明

KofamScan 本身主要输出 gene 与 KO 的对应关系。若要进一步统计 pathway 层级结果，还需要额外准备 KO 到 pathway、pathway 注释和 KO 详细注释等映射表。

本流程后处理涉及的映射表包括：

```text
KEGG_orthology2pathway.txt
pathway_annotation.txt
ko_mapping.txt
```

这些文件由 [`prepare_kegg_resources.sh`](../../annotation_data/01_annotation/kegg/prepare_kegg_resources.sh) 准备或检查。由于数据库和映射表可能较大，且不同项目使用的版本可能不同，公开代码中可以只保留处理逻辑，不随附件提供大型数据库文件。

建议在实际分析中记录数据库来源、下载日期和整理方式，方便后续复现。

---

## 5.7 相关 R 脚本

KEGG / KofamScan 后处理涉及的 R 脚本在本仓库中位于 `annotation_data/01_annotation/kegg/`：

|脚本|用途|
|---|---|
| [`kofamscan_annotation.R`](../../annotation_data/01_annotation/kegg/kofamscan_annotation.R) |整理 KofamScan 输出，并生成 KO-gene 对应表|
| [`kegg_level_annotation.R`](../../annotation_data/01_annotation/kegg/kegg_level_annotation.R) |将 KO 结果映射到 KEGG pathway，并补充 pathway 层级分类|
| [`kegg_pathway_level_bar.R`](../../annotation_data/01_annotation/kegg/kegg_pathway_level_bar.R) |根据 pathway 分类统计结果绘制柱形图|

---

## 5.8 注意事项

1. KofamScan 的输入通常使用 Prokka 输出的 `.faa` 蛋白序列文件，因此需要先完成 Prokka 基因预测与蛋白序列导出。
    
2. KOfam 数据库中的 `profiles/` 和 `ko_list` 需要匹配使用，路径也需要在脚本中正确指定。
    
3. KEGG pathway 统计依赖额外映射表。不同数据库版本可能导致 KO、pathway 或功能描述略有差异，因此正式分析时应记录数据库版本或下载日期。
    
4. KofamScan 输出的是基于 HMM profile 的 KO 注释结果，适合用于功能潜力概括，但不应直接等同于基因实际表达或代谢活性。
    
5. 下游合并分析时，需要保证 gene ID、MAG ID、KO ID 和 pathway ID 在不同表格之间可以正确对应。

---

# 6. eggNOG-mapper / eggNOG 数据库注释

## 6.1 eggNOG-mapper 的作用

eggNOG-mapper 可用于蛋白序列的功能注释，常见输出包括：

* GO terms；
* COG categories；
* KEGG KOs；
* EC numbers；
* eggNOG ortholog groups；
* functional descriptions。

---

## 6.2 本仓库中的 eggNOG / GO 相关说明

eggNOG-mapper 的安装和数据库下载比较重，不适合在这份中文笔记中维护一套独立命令。本仓库当前将 eggNOG / GO 相关说明集中放在 GO 模块中：

- 模块说明：[`annotation_data/01_annotation/go/README.md`](../../annotation_data/01_annotation/go/README.md)
- 资源准备脚本：[`annotation_data/01_annotation/go/prepare_go_resources.sh`](../../annotation_data/01_annotation/go/prepare_go_resources.sh)
- GO 后处理脚本：[`annotation_data/01_annotation/go/run_GO.sh`](../../annotation_data/01_annotation/go/run_GO.sh)
- 资源准备总说明：[`annotation_data/01_annotation/RESOURCE_PREPARATION.md`](../../annotation_data/01_annotation/RESOURCE_PREPARATION.md)

需要特别注意：完整 eggNOG-mapper 注释可能需要较大的数据库、磁盘空间和计算资源。本 demo 更适合把 GO 部分视为可选模块；如果本地设备或网络条件不适合完整运行，可以只保留 GO 后处理说明或使用已经生成的公开安全示例结果。

---

## 6.3 eggNOG-mapper 输出整理

常用输出文件包括：

```text
*.emapper.annotations
*.emapper.seed_orthologs
*.emapper.hits
```

其中 `.emapper.annotations` 通常是后续整理 GO、COG、KEGG、EC 信息的主要文件。

整理时需要关注的列可能包括：

* query gene ID；
* seed ortholog；
* e-value；
* score；
* eggNOG OGs；
* COG category；
* GO terms；
* EC number；
* KEGG KO；
* KEGG pathway；
* functional description。

---

# 7. CAZyme / DIAMOND 注释

## 7.1 CAZyme 注释的作用

CAZyme 注释用于分析 MAGs 中与复杂碳水化合物合成、降解或修饰相关的酶类家族。

常见 CAZyme 大类包括：

| 缩写  | 类型                           |
| --- | ---------------------------- |
| GH  | Glycoside Hydrolases         |
| GT  | GlycosylTransferases         |
| AA  | Auxiliary Activities         |
| CE  | Carbohydrate Esterases       |
| PL  | Polysaccharide Lyases        |
| CBM | Carbohydrate-Binding Modules |

---

## 7.2 本仓库中的 CAZy / dbCAN 相关说明

CAZyme 注释涉及 DIAMOND、CAZy / dbCAN 相关数据库和后处理脚本。公开 repo 中的可复现说明以 CAZy 模块文档为准：

- 模块说明：[`annotation_data/01_annotation/cazy/README.md`](../../annotation_data/01_annotation/cazy/README.md)
- 资源准备脚本：[`annotation_data/01_annotation/cazy/prepare_cazy_resources.sh`](../../annotation_data/01_annotation/cazy/prepare_cazy_resources.sh)
- 运行脚本：[`annotation_data/01_annotation/cazy/run_cazy.sh`](../../annotation_data/01_annotation/cazy/run_cazy.sh)
- 依赖检查：[`annotation_data/01_annotation/check_annotation_dependencies.sh`](../../annotation_data/01_annotation/check_annotation_dependencies.sh)

中文笔记不再单独维护 DIAMOND 建库或 `blastp` 命令，避免参数和数据库路径与 repo 模块说明不一致。

## 7.3 CAZyme 结果整理

DIAMOND 输出通常还需要进一步整理：

* 过滤 e-value、identity、alignment length 或 coverage；
* 提取 CAZyme family；
* 按 MAG 统计各 family 数量；
* 按 CAZyme 大类统计数量；
* 整理为适合绘图的长表或宽表。

示例整理后表格：

```text
MAG_ID    CAZy_family    CAZy_class    gene_count
MAG_001   GH13           GH            5
MAG_001   GT2            GT            3
MAG_002   AA3            AA            2
```

---

# 8. COG、GO、KEGG、EC、RNA 注释结果整理

## 8.1 COG

COG，即 Clusters of Orthologous Groups of proteins，同源蛋白簇。

在 MAG 功能注释中，COG category 可用于概括基因功能类型，例如代谢、信息存储与处理、细胞过程等。

COG 信息常见来源包括：

* eggNOG-mapper 输出；
* 其他 COG / eggNOG 注释流程。

---

## 8.2 GO

GO 注释通常包括三个维度：

| GO 类别                  | 含义   |
| ---------------------- | ---- |
| Biological Process, BP | 生物过程 |
| Molecular Function, MF | 分子功能 |
| Cellular Component, CC | 细胞组分 |

eggNOG-mapper 输出中通常可以提取 GO terms，后续可以进一步统计每个 GO term 或每个 GO category 的基因数量。

示例整理后表格：

```text
MAG_ID    GO_ID        GO_category    GO_term                  gene_count
MAG_001   GO:0008150   BP             biological_process        12
MAG_001   GO:0003674   MF             molecular_function        8
```

---

## 8.3 KEGG

KEGG 注释常见单位包括：

* KO ID；
* KO description；
* KEGG pathway；
* KEGG module。

KofamScan 和 eggNOG-mapper 都可能产生 KEGG 相关注释，但不同工具的结果可能不完全一致。实际分析中需要明确采用哪一种作为主结果。

示例整理后表格：

```text
MAG_ID    Gene_ID        KO_ID      KO_description        Pathway_ID    Pathway_name
MAG_001   gene_00001     K00001     alcohol dehydrogenase map00010      Glycolysis / Gluconeogenesis
```

---

## 8.4 EC

EC number 是酶学委员会定义的酶分类编号，常用于描述酶催化功能。

EC 信息可能来自：

* eggNOG-mapper；
* KEGG KO 映射；
* Prokka 注释；
* 其他 enzyme annotation 数据库。

---

## 8.5 RNA 预测

Prokka 也会进行部分 RNA 相关注释，例如：

* rRNA；
* tRNA；
* tmRNA；
* 其他 ncRNA。

实际是否使用 RNA 注释结果，需要根据研究目标决定。

---

# 9. 注释结果与丰度 / taxonomy 合并分析

## 9.1 合并分析的核心

完成注释后，通常需要把以下几类信息通过 `MAG_ID` 合并：

1. representative MAG ID；
2. taxonomy；
3. abundance matrix；
4. functional annotation；
5. sample metadata / group information。

关键是保证所有表格中的 MAG ID 一致。

---

## 9.2 常见整理格式

### MAG taxonomy 表

```text
MAG_ID    Phylum    Class    Order    Family    Genus
MAG_001   ...       ...      ...      ...       ...
```

### MAG abundance 长表

```text
MAG_ID    Sample_ID    Group    Abundance
MAG_001   Sample_1     Group_A  0.123
MAG_001   Sample_2     Group_B  0.045
```

### MAG function presence / absence 表

```text
MAG_ID    Function_ID    Function_type    Presence
MAG_001   K00001         KEGG_KO          1
MAG_001   GH13           CAZyme           1
MAG_002   GO:0008150     GO               1
```

### MAG function count 表

```text
MAG_ID    Function_category    Gene_count
MAG_001   Carbohydrate metabolism    12
MAG_001   Signal transduction        5
```

---

# 10. 脚本整理建议

为了让流程可复现，建议每个脚本都记录以下信息：

```text
脚本名：xxx.sh / xxx.py / xxx.R
目的：做什么
输入：需要哪些文件
输出：生成哪些文件
运行命令：怎么运行
关键参数：哪些参数影响结果
注意事项：当时遇到过什么坑
```

本仓库目前已经整理的实际脚本入口包括：

|模块|脚本或说明|
|---|---|
|依赖检查|[`annotation_data/01_annotation/check_annotation_dependencies.sh`](../../annotation_data/01_annotation/check_annotation_dependencies.sh)|
|Prokka / COG|[`annotation_data/01_annotation/prokka/prokka.sh`](../../annotation_data/01_annotation/prokka/prokka.sh)|
|Prokka 资源准备|[`annotation_data/01_annotation/prokka/prepare_prokka_resources.sh`](../../annotation_data/01_annotation/prokka/prepare_prokka_resources.sh)|
|KOfam / KEGG|[`annotation_data/01_annotation/kegg/run_kegg_kofamscan.sh`](../../annotation_data/01_annotation/kegg/run_kegg_kofamscan.sh)|
|KOfam / KEGG 资源准备|[`annotation_data/01_annotation/kegg/prepare_kegg_resources.sh`](../../annotation_data/01_annotation/kegg/prepare_kegg_resources.sh)|
|GO / eggNOG 后处理|[`annotation_data/01_annotation/go/run_GO.sh`](../../annotation_data/01_annotation/go/run_GO.sh)|
|GO / eggNOG 资源准备|[`annotation_data/01_annotation/go/prepare_go_resources.sh`](../../annotation_data/01_annotation/go/prepare_go_resources.sh)|
|CAZy / dbCAN|[`annotation_data/01_annotation/cazy/run_cazy.sh`](../../annotation_data/01_annotation/cazy/run_cazy.sh)|
|CAZy / dbCAN 资源准备|[`annotation_data/01_annotation/cazy/prepare_cazy_resources.sh`](../../annotation_data/01_annotation/cazy/prepare_cazy_resources.sh)|
|注释结果收集|[`annotation_data/02_data_collect/run_data_collect.sh`](../../annotation_data/02_data_collect/run_data_collect.sh)|

dRep 去冗余在本仓库中暂时没有单独脚本，因此需要在项目记录中单独保存命令、输入 MAG 列表、quality table、ANI 阈值和输出 representative MAG ID。

---

# 11. 最关键的复现信息

公开分享笔记中不需要写个人路径，但仍然建议记录以下复现信息：

1. **软件环境与依赖检查**

优先运行 [`check_annotation_dependencies.sh`](../../annotation_data/01_annotation/check_annotation_dependencies.sh)，确认本仓库 annotation 模块需要的软件、脚本和资源文件是否齐全。如果在自己的环境中运行完整分析，也建议另行保存 conda environment export 或软件版本记录。

2. **数据库版本**

需要记录数据库来源和下载日期，例如：

```text
KOfam database: downloaded from KEGG FTP
eggNOG database: emapperdb version used by eggNOG-mapper
CAZyme database: database source and download date
```

本仓库中公开资源准备方式集中记录在 [`RESOURCE_PREPARATION.md`](../../annotation_data/01_annotation/RESOURCE_PREPARATION.md)，各模块的 prepare 脚本也应作为数据库来源和整理方式的主要依据。

3. **输入输出文件结构**

建议使用相对路径示例：

```text
bins/
metadata/
database/
results/
scripts/
```

4. **表格 ID 一致性**

下游合并分析最容易出问题的是 ID 不一致。需要确保以下文件中的 ID 可以互相对应：

```text
representative MAG ID
abundance matrix row names
taxonomy table MAG_ID
annotation result MAG_ID
metadata sample ID
```

---

# 12. 一句话总结

MAG 注释和下游分析的实操流程可以概括为：

```text
clean bins / MAGs
  → dRep 去冗余得到 representative MAGs
  → Prokka 预测基因和蛋白序列
  → KofamScan / eggNOG-mapper / DIAMOND 进行功能注释
  → 整理 KEGG、GO、COG、EC、CAZyme 等注释表
  → 合并 abundance、taxonomy 和 sample metadata
  → 进行统计分析和可视化
```
