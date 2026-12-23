# 用功能标记比较微生物基因组

[English](README.md) · [更多图件](#demo-图形)

哪些功能标记能区分不同的宏基因组组装基因组（MAG）类群？这个示例使用模拟数据，以 Python 整理注释表，使用 R 汇总和绘图。

![不同类群的功能标记分布](analysis_figure/03_publication_style_integrated_figures/02_functional_type_marker_panel/figures/functional_type_marker_panel_main.png)

每行对应一个类群。颜色越深，携带该标记的基因组占比越高。圆点越大，该标记的加权出现率越高。

[输入表](analysis_figure/03_publication_style_integrated_figures/02_functional_type_marker_panel/outputs/demo_functional_type_marker_summary.csv) · [绘图代码](analysis_figure/03_publication_style_integrated_figures/02_functional_type_marker_panel/plot_functional_type_marker_panel_public_safe.R)

## 项目重点

- 整理 Prokka / COG、KEGG / KOfam、GO / eggNOG、CAZy 和可选系统发育相关注释模块；
- 将每个 MAG 的注释输出收集成适合画图的汇总表；
- 支持 toy / public-safe metadata、abundance 和 weighted functional matrix；
- 提供 MAG abundance、taxonomy、function、marker panel、candidate space 和 tree annotation 等可视化模板；
- 说明哪些文件因为体积、版权、隐私或数据敏感性不能直接放入公开仓库。

## 仓库结构

```text
.
├── annotation_data/
│   ├── 01_annotation/          # 注释流程脚本和模板
│   └── 02_data_collect/        # 注释结果收集和 toy metadata 脚本
├── docs/
│   ├── en/                     # 英文流程说明
│   └── zh/                     # 中文流程说明
└── analysis_figure/
    ├── 01_standard_abundance_taxonomy_figures/   # abundance / taxonomy 图形模板
    ├── 02_standard_function_figures/             # function summary 图形模板
    ├── 03_publication_style_integrated_figures/  # 已包含的 public-safe demo 图
    └── 90_optional_hgt_module/                   # 已包含的 public-safe tree layout 示例
```

## 从哪里开始看

文档入口：

- [Documentation Index](docs/README.md)
- [中文文档目录](docs/zh/README.md)
- [环境与依赖说明](docs/zh/环境与依赖说明.md)
- [Demo 复现路线图](docs/zh/Demo_复现路线图.md)
- [Binning / MAG 分析全流程理解笔记](docs/zh/Binning_MAG_分析全流程理解笔记.md)
- [MAG 注释与环境配置实操笔记](docs/zh/MAG_注释与环境配置实操笔记.md)

英文说明：

- [Environment Guide](docs/en/environment.md)
- [Demo Reproduction Guide](docs/en/demo_reproduction_guide.md)
- [Binning / MAG Workflow Overview](docs/en/binning_mag_workflow_overview.md)
- [MAG Annotation And Downstream Workflow Notes](docs/en/mag_annotation_downstream_workflow_notes.md)

核心模块入口：

- [Annotation workflow overview](annotation_data/01_annotation/README.md)
- [Annotation resource preparation](annotation_data/01_annotation/RESOURCE_PREPARATION.md)
- [Data collection workflow](annotation_data/02_data_collect/README.md)
- [Figure module overview](analysis_figure/README.md)

## Demo 图形

这个仓库已经包含一些 public-safe demo 图，用于展示图形风格和模块组织方式。这些图不代表真实生物学结论。

**MAG trait-space visualization**

![Integrated MAG trait-space visualization](analysis_figure/03_publication_style_integrated_figures/01_multi_module_trait_space/figures/multi_module_trait_space_with_loadings_arrows_readability_fix.png)

**MAG candidate-space visualization**

![MAG-level candidate-space visualization](analysis_figure/03_publication_style_integrated_figures/04_candidate_coordinate_space/figures/candidate_coordinate_space_main.png)

**带注释条的系统发育树**

![Phylogenetic tree with annotation bars](analysis_figure/90_optional_hgt_module/01_rectangular_tree_annotation_bars/figures/demo_hgt_rectangular_tree_annotation_bars.png)

**环形 tree-ring 可视化**

![Circular HGT-context tree-ring visualization](analysis_figure/90_optional_hgt_module/02_circular_tree_six_rings/figures/demo_hgt_circular_tree_log_scaled_fixed_label_radius_six_ring_with_legend.png)

## 快速运行 demo 图

从仓库根目录开始运行。已包含 demo 输入的图形主要位于 `analysis_figure/03_publication_style_integrated_figures/` 和 `analysis_figure/90_optional_hgt_module/`。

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

`analysis_figure/01_standard_abundance_taxonomy_figures/` 和 `analysis_figure/02_standard_function_figures/` 是标准图形模板，需要先准备兼容的 `analysis_figure/data/` 输入表。

## 注释与数据收集

`annotation_data/01_annotation/` 中的脚本是注释流程模板。它们需要本地 MAG 输入和本地准备好的数据库或映射表。运行前建议先使用依赖检查脚本：

```bash
bash annotation_data/01_annotation/check_annotation_dependencies.sh
```

也可以按模块检查：

```bash
bash annotation_data/01_annotation/check_annotation_dependencies.sh --module prokka
bash annotation_data/01_annotation/check_annotation_dependencies.sh --module kegg
bash annotation_data/01_annotation/check_annotation_dependencies.sh --module cazy
bash annotation_data/01_annotation/check_annotation_dependencies.sh --module go
bash annotation_data/01_annotation/check_annotation_dependencies.sh --module phylo
```

外部数据库、映射表和资源准备方式见：

- [Annotation resource preparation](annotation_data/01_annotation/RESOURCE_PREPARATION.md)

注释结果收集模块见：

- [Data collection workflow](annotation_data/02_data_collect/README.md)

示例：

```bash
bash annotation_data/02_data_collect/run_data_collect.sh \
  --project-root annotation_data \
  --analysis-root analysis_figure \
  --samples 6 \
  --groups 2
```

如果使用真实本地 abundance / design 表，不需要把它们改名成 demo 文件，而是显式传入：

```bash
bash annotation_data/02_data_collect/run_data_collect.sh \
  --project-root annotation_data \
  --analysis-root analysis_figure \
  --abundance-file /path/to/abundance.csv \
  --design-file /path/to/design.csv
```

## 公开安全与数据隐私

这个仓库设计为可以公开上传到 GitHub，因此不应包含：

- 私有 MAG / bin FASTA、FAA、FNA、FASTQ、BAM、SAM 或组装中间文件；
- 私有注释输出或真实样本 ID；
- 本地绝对路径；
- raw sequencing data；
- 外部注释数据库；
- 版权或再分发权限不明确的数据库映射表；
- 未发表研究图或真实科学结论。

仓库中包含的 demo 图和表格是 toy / sanitized 示例，只用于展示 workflow organization 和 visualization style。

## 有意排除的资源

如果要在本地运行完整注释模板，需要自行准备：

- Prokka 数据库和本地 Prokka 输出；
- COG annotation / category mapping tables；
- KOfam profile database 和 `ko_list`；
- KEGG 或 KO-to-pathway mapping tables；
- eggNOG / emapper databases 和 GO mapping tables；
- CAZy / DIAMOND databases；
- CheckM、BacMet、GTDB 或其他外部参考数据库。

这些资源可能很大，或者有版权、数据库许可、隐私和再分发限制，因此被 `.gitignore` 排除，不应直接提交到公开仓库。

## 环境需求

核心 demo 依赖：

- Bash
- Python 3 with `pandas`
- R packages such as `ggplot2`, `dplyr`, `readr`, `tibble`, `stringr`, and `tidyr`

可选 tree 模块可能需要：

- `ape`
- `ggtree`
- `treeio`
- `ggnewscale`

注释模板根据模块不同，可能需要 Prokka、KofamScan、eggNOG-mapper、DIAMOND、PhyloPhlAn 和 Circos 等外部命令行工具。

## 这个项目展示的能力

- 科学分析 workflow 的公开化整理；
- MAG 下游注释和可视化模块组织；
- R / Python / Bash 的组合使用；
- 从私有研究流程提取 public-safe demo 的能力；
- 对外部数据库、raw sequence files 和敏感研究输出的保守处理；
- 面向 GitHub portfolio 的文档结构设计。

## License And Reuse

代码使用 MIT License，见 [LICENSE](LICENSE)。

仓库中的 demo data 和 demo figures 仅用于流程展示，不应被解释为真实生物学结果，也不应用于科学推断。

## Limitations

- 这不是 raw-read 到 MAG 的端到端流程；
- included demo figures 不是生物学结论；
- 标准图形模板需要兼容的 public / toy 或本地生成输入表；
- 软件环境目前以文档和脚本说明为主，未来可以进一步补充 `environment.yml`、`renv.lock` 或 container；
- 未来可以考虑用一个完全公开、许可清楚的小型 MAG / bin 数据集做端到端验证示例。
