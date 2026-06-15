# Demo 复现路线图

这份文档说明如何复现仓库中 public-safe 的部分，以及如何在本地 MAG annotation 输出齐全的情况下继续扩展到标准图形和完整下游流程。

这个仓库不是 raw reads 到 MAG 的端到端流程，也不包含私有 MAG / bin FASTA、raw sequencing data 或外部 annotation 数据库。可以直接复现的是 public-safe figure demo；完整 annotation 和标准图形需要本地输入。

## 复现层级

| 层级 | 可以运行什么 | 需要什么输入 |
|---|---|---|
| Level 1 | 已包含输入的 public-safe demo figures | 各 demo 模块自带的 toy / sanitized inputs |
| Level 2 | 标准 figure templates | `analysis_figure/data/` 中的兼容表格 |
| Level 3 | 从 annotation outputs 收集画图表 | `annotation_data/01_annotation/result/` 下的本地或 toy annotation outputs |
| Level 4 | 本地完整 annotation templates | 本地 MAG / bin FASTA 和本地数据库 |

建议先从 Level 1 开始。只有当本地输入准备好后，再继续进入更高层级。

## Level 1：重跑已包含输入的 Public-Safe 图

这些模块已经包含 public-safe 输入，可以直接重跑。

从仓库根目录开始：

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

预期结果：

- 图形输出到每个模块自己的 `figures/` 文件夹；
- 派生 demo 表格保留在每个模块自己的 `outputs/` 文件夹；
- 不需要私有数据或外部数据库。

如果缺少 R package，先看 [环境与依赖说明](./环境与依赖说明.md)。

## Level 2：运行标准图形模板

标准图形模块位于：

```text
analysis_figure/01_standard_abundance_taxonomy_figures/
analysis_figure/02_standard_function_figures/
```

这些模块读取共享输入：

```text
analysis_figure/data/
```

常见输入包括：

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

如果这些文件不存在，可以通过 Level 3 从本地 annotation outputs 生成，也可以手动准备兼容的 public-safe 表格。

运行示例：

```bash
cd analysis_figure/01_standard_abundance_taxonomy_figures/01_taxonomy_composition
Rscript plot_taxonomy_composition.R
```

每个模块的具体输入和输出请看对应模块 README。

## Level 3：从 Annotation Outputs 收集画图表

data collection wrapper 会把 annotation summaries 收集到 `analysis_figure/data/`。

从仓库根目录运行：

```bash
bash annotation_data/02_data_collect/run_data_collect.sh \
  --project-root annotation_data \
  --analysis-root analysis_figure
```

这一步期待 annotation 输出位于：

```text
annotation_data/01_annotation/result/
```

常见上游目录包括：

```text
annotation_data/01_annotation/result/kegg/
annotation_data/01_annotation/result/cazy/
annotation_data/01_annotation/result/cog/
```

如果没有提供 abundance 或 design 文件，wrapper 会生成 public-safe demo metadata：

```text
analysis_figure/data/abundance_demo.csv
analysis_figure/data/design_demo.csv
analysis_figure/data/taxonomy_demo.csv
```

如果是真实本地分析，建议把真实 abundance 和 design 表放在本地私有位置，然后显式传入：

```bash
bash annotation_data/02_data_collect/run_data_collect.sh \
  --project-root annotation_data \
  --analysis-root analysis_figure \
  --abundance-file /path/to/abundance.csv \
  --design-file /path/to/design.csv
```

不要为了运行 demo 而把真实私有数据改名成 demo 文件再提交。

## Level 4：运行本地 Annotation Templates

annotation 模块位于：

```text
annotation_data/01_annotation/
```

典型顺序是：

```text
bin_raw/
  -> prokka/
      -> kegg/
      -> cazy/
      -> go/
      -> phylo/
  -> result/
```

运行 annotation 前，先检查本地输入、软件和资源占位：

```bash
bash annotation_data/01_annotation/check_annotation_dependencies.sh
```

在 `annotation_data/01_annotation/` 下准备本地资源：

```bash
bash prokka/prepare_prokka_resources.sh
bash kegg/prepare_kegg_resources.sh
bash cazy/prepare_cazy_resources.sh
bash go/prepare_go_resources.sh
bash phylo/prepare_phylo_resources.sh
```

然后按各模块 README 运行：

- [Prokka module](../../annotation_data/01_annotation/prokka/README.md)
- [KEGG / KOfam module](../../annotation_data/01_annotation/kegg/README.md)
- [CAZy module](../../annotation_data/01_annotation/cazy/README.md)
- [GO module](../../annotation_data/01_annotation/go/README.md)
- [Phylo module](../../annotation_data/01_annotation/phylo/README.md)

完整 annotation 需要本地 MAG / bin FASTA 和本地数据库，这些不会随公开仓库提供。

## 推荐本地完整流程

真实本地项目可以按下面的顺序：

```text
1. 将本地 MAG / bin FASTA 放入 annotation_data/01_annotation/bin_raw/
2. 使用 prepare_*_resources.sh 准备 annotation 资源
3. 运行 check_annotation_dependencies.sh
4. 运行 Prokka，生成 .faa、.gff 和 COG summaries
5. 运行 KEGG / KOfam、CAZy，以及可选 GO / phylo 模块
6. 使用 annotation_data/02_data_collect/run_data_collect.sh 收集 annotation 输出
7. 如果需要 weighted function，显式传入本地 abundance / design 表
8. 运行 analysis_figure/ 下的标准图形模块
9. 只提交 public-safe scripts、docs 和 sanitized demo outputs
```

## 公开提交前检查

提交输出前，确认不要加入：

- 真实 MAG / bin sequence files；
- 私有 abundance 或 metadata tables；
- 私有 annotation result folders；
- 外部数据库或再分发权限不明确的 mapping tables；
- 本地绝对路径；
- 未发表科学结论或 manuscript-sensitive figures。

这个仓库的边界是 workflow 和 visualization demo。公开提交应该保留这个边界。
