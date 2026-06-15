# Binning / MAG 分析全流程理解笔记

> 本文是从个人学习笔记整理而来的公开仓库中文文档草稿，用于解释 MAG / binning 分析与下游分析的基本逻辑。
> 文中路径、文件名和命令结构尽量使用通用示例，不包含私有项目路径或真实样本信息。

> 这是一份关于宏基因组 binning / MAG 分析流程的学习笔记，主要用于理解从宏基因组测序数据到 MAG 下游分析的大致逻辑。
> 具体项目中不一定会完整执行所有步骤。有些研究可能从 raw reads 开始，有些则可能直接从 clean bins、MAGs 或注释结果开始做下游分析。

---

# 01 Binning / MAG 分析是什么？

## 1.1 分析对象

宏基因组测序得到的是一个复杂微生物群落中所有生物的混合 DNA 片段。

如果只做常规物种组成或功能基因统计，通常只能知道：

* 样本里有哪些微生物类群；
* 样本里有哪些功能基因；
* 某些基因或通路在不同样本中的丰度如何变化。

但是这类结果通常停留在“群落整体水平”，很难回答：

* 某一类微生物基因组上到底携带了哪些功能？
* 某些功能基因是否集中在特定微生物类群中？
* 哪些 MAG 在某些环境条件下更丰富？
* 某个 MAG 的分类地位、功能潜力和生态分布之间是什么关系？

因此，binning / MAG 分析的目标是：

> 从混合宏基因组数据中，将可能属于同一或相近微生物基因组的 contigs / scaffolds 聚到一起，重建出 draft genomes，也就是 metagenome-assembled genomes，简称 MAGs。

---

## 1.2 核心概念

| 概念                 | 含义                                                 |
| ------------------ | -------------------------------------------------- |
| Raw reads          | 测序仪直接产生的原始 reads                                   |
| Clean reads        | 经过质量控制后的 reads                                     |
| Contig             | reads 组装后得到的连续序列片段                                 |
| Scaffold           | 进一步连接或整理后的组装片段，有时和 contig 在流程中混用                   |
| Bin                | 根据序列组成和丰度模式聚类得到的一组 contigs / scaffolds             |
| MAG                | Metagenome-assembled genome，宏基因组组装基因组，通常指质量较好的 bin |
| Clean bin          | 经过质量筛选、污染度较低、完整度相对可接受的 bin                         |
| Representative MAG | 多个相似 MAG 去冗余后保留下来的代表性 MAG                          |
| Abundance matrix   | 以 MAG / bin 为行、样本为列的丰度矩阵                           |

---

## 1.3 Binning 的基本依据

Binning 的基本逻辑是：同一个微生物基因组来源的 contigs / scaffolds 通常具有相似的序列特征和丰度变化模式。

常用信息包括：

1. **序列组成特征**
   例如 GC 含量、四核苷酸频率 tetranucleotide frequency 等。

2. **丰度 / 覆盖度信息**
   将不同样本的 clean reads 回贴到 contigs 上，可以得到每条 contig 在不同样本中的 coverage / depth。来自同一个基因组的 contigs 往往在不同样本中具有相似的丰度变化模式。

3. **序列长度信息**
   太短的 contigs 信息量不足，容易造成错误分箱。因此一些工具会设置最小 contig 长度阈值。

---

## 1.4 为什么要做 MAG 分析？

MAG 分析的价值不是单纯“多得到几个基因组”，而是可以把分类、功能和丰度联系到同一个基因组对象上。

例如，在环境微生物研究中，可以进一步分析：

* 哪些 MAG 在特定样本或环境条件下丰度更高；
* 哪些 MAG 携带特定功能基因；
* 某些功能是否集中在特定分类群中；
* 功能基因是广泛分布的背景潜力，还是集中在少数关键 MAG 中；
* MAG 的分类地位、功能潜力和环境分布之间是否存在对应关系。

这也是 genome-resolved metagenomics 的核心价值。

---

# 02 从 clean reads 到 contigs：Assembly

## 2.1 输入数据

上游流程通常从 clean reads 开始。

Clean reads 是经过质量控制后的测序数据，一般已经去除了：

* 低质量 reads；
* 接头序列；
* 过短 reads；
* 其他不符合要求的序列。

## 2.2 组装目的

宏基因组组装的目标是将大量短 reads 拼接成更长的 contigs。

contigs 越长，越有利于：

* 更准确地预测基因；
* 更准确地进行 binning；
* 更可靠地进行功能注释；
* 更好地判断某些功能是否位于同一个基因组背景中。

## 2.3 常见工具

常见组装工具包括：

* MEGAHIT；
* metaSPAdes；
* 其他宏基因组组装工具。

## 2.4 Co-assembly 与 sample-wise assembly

在实际项目中，可能有两种组装策略。

### Co-assembly

将多个样本或多个组别的 reads 合并后一起组装。

优点是可能提高低丰度物种的组装效果；缺点是计算量更大，且可能增加复杂性。

### Sample-wise / group-wise assembly

每个样本或每个组别单独组装。

优点是样本来源更清楚；缺点是不同样本之间可能得到重复或相似的 MAGs，后续通常需要去冗余。

---

# 03 从 contigs 到 bins：Mapping、Depth 与 Binning

## 3.1 为什么需要 mapping？

分箱不仅依赖 contig 的序列组成特征，还依赖不同样本中的 coverage / depth 信息。

因此，需要将 clean reads 重新比对回组装得到的 contigs 上，计算每条 contig 在各个样本中的深度。

---

## 3.2 常见流程

一个常见流程是：

1. 使用 Bowtie2 等工具将 clean reads mapping 到 contigs。
2. 使用 Samtools 对 mapping 结果进行格式转换、排序等处理。
3. 根据 mapping 结果计算 contigs depth。
4. 使用 MetaBAT2 等工具进行宏基因组分箱。
5. 在较完整的流程中，也可能同时使用多个 binning 工具，例如 MetaBAT2、MaxBin2、CONCOCT 等。
6. 如果使用多个 binning 结果，后续常会用 DAS Tool、MetaWRAP bin refinement 或 anvi'o 等方法整合和优化 bins。

因此，单个 binning 工具的输出通常可以作为基础结果，但在真实项目中，bin refinement 往往是提高 MAG 质量的重要步骤。

---

## 3.3 分箱逻辑

MetaBAT2 等分箱工具会综合使用：

* contig / scaffold 的四核苷酸频率；
* contig / scaffold 在不同样本中的 coverage / depth；
* contig / scaffold 的长度信息。

根据这些特征，将可能来自同一基因组的 contigs 聚到一起，形成 bins。

---

## 3.4 输出结果

这一步通常输出多个 bin fasta 文件，例如：

```text
bin.1.fa
bin.2.fa
bin.3.fa
...
```

每个 bin 文件中包含一组被认为属于同一或相近基因组的 contigs / scaffolds。

---

# 04 Bin / MAG 质量评估与 clean bins

## 4.1 为什么要做质量评估？

分箱得到的 bin 不一定都是可靠的 draft genome。

常见问题包括：

* bin 不完整，只包含目标基因组的一部分；
* bin 被污染，混入了其他微生物来源的 contigs；
* 某些 bin 太碎，难以用于可靠的下游分析；
* 同一个物种或近缘物种可能在不同样本或组别中重复出现。

因此，需要对 bins 进行质量评估。

---

## 4.2 常见质量指标

| 指标                   | 含义                          |
| -------------------- | --------------------------- |
| Completeness         | 完整度，表示该 bin 可能包含了目标基因组的多少比例 |
| Contamination        | 污染度，表示该 bin 中可能混入了多少其他来源序列  |
| Strain heterogeneity | 近缘菌株混杂程度，部分工具会提供            |
| N50                  | 组装连续性指标                     |
| Genome size          | bin / MAG 的总长度              |
| Number of contigs    | bin 中 contigs 数量            |
| GC content           | GC 含量                       |

---

## 4.3 CheckM / CheckM2 等工具的作用

CheckM 或 CheckM2 常用于估计 MAG / bin 的 completeness 和 contamination。

它的基本思想是利用谱系特异性的 marker genes 判断一个 bin 是否完整，以及是否存在多拷贝 marker genes 所暗示的污染。

在真实项目中，还可能结合其他工具进一步检查 MAG 质量和分类一致性。例如：

* GUNC 可用于识别可能存在跨谱系污染或嵌合问题的 genomes；
* GTDB-Tk 常用于按照 GTDB taxonomy 对 MAG 进行标准化分类；
* 一些流程还会结合 contig coverage、GC 分布、taxonomy 信号和手动检查来判断异常 bins。

---

## 4.4 Clean bins 的含义

Clean bins 通常指经过质量筛选后的 bins。

不同研究可能使用不同筛选标准。例如，一些研究会使用类似下面的阈值筛选中等质量以上的 MAGs：

```text
Completeness >= 50%
Contamination <= 10%
```

具体阈值应根据项目设计、研究目的或领域标准确定。

如果后续要做系统发育分析、代谢通路重建、代表基因组展示或高可信度生态解释，通常会优先使用更高质量的 MAGs，例如完整度更高、污染度更低、contig 数量更少的一批。

---

# 05 Bin 可视化：理解分箱结果

## 5.1 可视化目的

Bin 可视化的目的不是直接得出生态学结论，而是帮助理解分箱结果是否大致合理。

它可以帮助观察：

* bin 是由哪些 contigs 组成的；
* bin 内部 contigs 是否具有相似的 GC / depth 特征；
* 某些 bin 是否可能存在异常 contigs；
* 分箱结果是否存在明显混杂。

---

## 5.2 常见可视化信息

| 变量               | 含义                       |
| ---------------- | ------------------------ |
| GC content       | contig 的 GC 含量           |
| Depth / coverage | contig 的测序深度或覆盖度         |
| Contig length    | contig 长度                |
| Bin ID           | contig 所属 bin            |
| Taxonomy         | contig 或 bin 的分类信息，如果有的话 |

---

## 5.3 GC-depth 散点图思路

一种常见可视化方式是绘制 contig 层面的散点图：

* 每个点代表一个 contig / scaffold；
* 横轴可以是 GC content；
* 纵轴可以是 depth / coverage；
* 点的颜色可以表示 bin ID；
* 点的大小可以表示 contig length。

如果一个 bin 内部的大部分 contigs 在 GC 和 depth 上比较一致，通常说明这个 bin 的内部一致性较好。反之，如果某些 contigs 明显偏离主体，可能需要进一步检查。

---

# 06 全集去冗余：从多个 bins 到 representative MAGs

## 6.1 为什么需要去冗余？

当 bins 来自多个样本或多个组别时，可能出现以下情况：

* 同一个物种在多个样本中都被组装和分箱出来；
* 多个 bin 彼此高度相似；
* 如果不去冗余，后续统计时会重复计算相似 MAG；
* 功能注释、进化树和丰度比较会受到重复 MAG 的影响。

因此，需要将所有 clean bins 放在一起进行去冗余，得到一套非冗余的 representative MAGs。

通常建议先进行基本质量筛选，再把通过筛选的 MAGs 用于去冗余。否则低质量或污染较高的 bins 可能影响 cluster 的代表基因组选择。

---

## 6.2 dRep 的作用

`dRep` 可以对大量 genomes / MAGs 进行比较和去冗余。

它会根据基因组之间的相似度进行聚类，并在每个 cluster 中选择质量较好的 genome 作为 representative genome / representative MAG。

基本逻辑是：

```text
相似 MAGs 聚为一类
  → 根据质量评分选择代表性 MAG
  → 得到非冗余 MAG 集合
```

---

## 6.3 ANI 阈值

ANI 即 average nucleotide identity，平均核苷酸一致性。

在 MAG 去冗余中，常用 95% ANI 作为 species-level 的近似阈值。

也就是说，如果多个 MAGs 之间 ANI 高于 95%，可以将它们视为同一物种水平的相似基因组集合，并从中选择一个代表性 MAG。

需要注意的是，95% ANI 是常用的 species-level 操作阈值，不等于严格的物种定义。不同研究领域、数据库体系或研究目的可能会采用不同的阈值或补充判断标准。

---

## 6.4 代表性 MAG 的选择

代表性 MAG 通常不是随机选择，而是根据质量指标打分。

常见评分逻辑包括：

```text
Completeness - 5 × Contamination
```

完整度越高、污染度越低的 MAG 更可能被选为代表。

---

# 07 丰度定量：建立 MAG × Sample 丰度矩阵

## 7.1 为什么需要丰度矩阵？

得到 representative MAGs 后，还需要知道它们在不同样本中的丰度。

否则只能说：

* 这个 MAG 有什么功能；
* 这个 MAG 属于什么分类。

但很难回答：

* 它在哪些样本中更丰富；
* 它是否在某些环境条件下富集；
* 某类功能是否主要由高丰度 MAG 贡献；
* MAG 丰度与环境变量之间是否存在关系。

---

## 7.2 常见操作

通常需要将所有样本的 clean reads mapping 到 representative MAGs 集合上。

常见工具或流程包括：

* CoverM；
* MetaWRAP `quant_bins`；
* Salmon 相关流程；
* 其他 coverage / abundance profiling 工具。

真实项目中还需要注意基因组长度标准化、测序深度标准化、multi-mapping reads 的处理方式，以及 coverage breadth 等指标。不同工具的默认设置不同，因此丰度矩阵在合并和比较前需要确认其计算定义。

---

## 7.3 输出结果

最终需要得到一个统一的丰度矩阵：

```text
Rows    = representative MAGs
Columns = samples
Values  = abundance values
```

这个矩阵是后续做生态学比较和可视化的基础。

---

## 7.4 丰度值可能是什么？

丰度矩阵中的数值可能是：

* relative abundance；
* TPM-like value；
* coverage；
* reads per million 标准化值；
* 其他由软件或分析流程定义的 abundance 指标。

具体含义必须根据使用的软件说明或数据交付说明确认。

不同类型的 abundance values 不能简单混用。例如 coverage、relative abundance 和 TPM-like value 的含义并不相同；如果要做跨样本比较、相关性分析或可视化，应先确认它们是否经过了相同的归一化处理。

---

# 08 Taxonomy 与功能注释

## 8.1 Taxonomy assignment

Taxonomy assignment 的目的是给每个 MAG 分配分类信息，例如：

```text
Domain → Phylum → Class → Order → Family → Genus → Species
```

这一步可以帮助回答：

* 高丰度 MAG 属于哪些类群；
* 某些功能潜力是否集中在特定分类群中；
* 进化树或热图中不同 MAG 的分类背景是什么；
* 某些环境响应类群是否具有一致的功能特征。

MAG 分类常用 GTDB-Tk 等工具完成。GTDB-Tk 会基于 GTDB taxonomy 给 MAG 分配较标准化的分类结果，因此在 genome-resolved metagenomics 中非常常见。

---

## 8.2 功能注释的目的

功能注释的核心目标是解释每个 MAG 的基因组功能潜力。

这里的“功能潜力”需要和真实活性区分开：基因组中存在某个基因或通路，并不等于该功能在某个样本中一定表达、活跃或产生了生态效应。

常见分析内容包括：

* KEGG KO / pathway；
* GO term；
* COG functional categories；
* CAZyme family；
* EC number；
* 特定代谢途径相关基因；
* 环境适应或抗性相关基因。

---

## 8.3 常见注释工具和数据库

| 分析内容                 | 常见工具 / 数据库                   | 说明                                  |
| -------------------- | ---------------------------- | ----------------------------------- |
| 基因预测与基础注释            | Prokka                       | 预测 CDS、rRNA、tRNA 等，并生成 `.faa` 等下游输入 |
| KEGG KO 注释           | KofamScan / KOfam            | 将蛋白序列注释到 KO                         |
| GO / COG / KEGG 综合注释 | eggNOG-mapper / eggNOG       | 可获得 GO、COG、KEGG 等多类注释               |
| CAZyme 注释            | DIAMOND + CAZy / dbCAN 相关数据库 | 分析碳水化合物活性酶家族                        |
| EC 注释                | ENZYME / eggNOG / KEGG 相关输出  | 分析酶功能分类                             |

---

# 09 从注释结果到生态学解释

## 9.1 只做注释还不够

MAG 注释的结果本身只是“基因组潜力”的清单。

真正的生态学解释需要把以下信息合并起来：

1. MAG taxonomy；
2. MAG abundance；
3. MAG functional annotation；
4. sample group；
5. environmental variables。

只有这样才能从“某个基因存在”推进到：

* 哪些 MAG 是关键贡献者；
* 哪些功能在特定环境条件下可能更重要；
* 哪些功能是广泛分布的背景潜力；
* 哪些功能与高丰度 MAG 或特定环境梯度有关；
* 是否存在 genome-resolved ecological pattern。

需要注意的是，MAG abundance 与 gene presence 的结合通常支持的是“潜力”和“关联”层面的解释。除非结合宏转录组、宏蛋白组、代谢物或实验验证，否则不应直接写成某个 MAG 已经在环境中执行了某项功能，或者某个功能导致了某个环境变化。

---

## 9.2 可以形成的分析视角

### 方向 1：MAG abundance pattern

分析不同样本或组别中哪些 MAG 更高丰度。

### 方向 2：Taxonomy + abundance

分析高丰度或差异 MAG 属于哪些类群。

### 方向 3：Function + MAG

分析每个 MAG 携带哪些功能基因或通路。

### 方向 4：Function + abundance

分析某些功能是否由高丰度 MAG 贡献，还是只存在于低丰度 MAG 中。

### 方向 5：Function + environmental variables

将 MAG 丰度、功能注释和环境变量结合，判断功能潜力是否与环境梯度有关。

---

# 10 写作时如何准确描述自己的工作范围

在实际项目、报告或作品集中，需要区分“理解完整流程”和“自己实际完成的步骤”。

如果只参与了 clean bins 之后的下游分析，不建议写成：

```text
我从原始 reads 开始完成了宏基因组组装、分箱、质检、丰度定量和功能注释全流程。
```

更准确的写法可以是：

```text
本分析基于经过质量控制的 clean bins / MAGs，进一步进行去冗余、功能注释、结果整理和下游可视化分析。
```

或者：

```text
上游 assembly、binning 和 quality assessment 已完成。本分析主要从 clean bins / representative MAGs 开始，重点关注 functional annotation、abundance/taxonomy integration and downstream visualization.
```

这样既能说明自己理解完整流程，也不会夸大实际操作范围。

---

# 11 一句话总结

Binning / MAG 分析的完整逻辑可以概括为：

```text
Clean reads
  → assembly 得到 contigs
  → reads mapping 计算 contig depth
  → 根据序列组成和丰度模式进行 binning
  → 可选：整合多个 binning 结果并进行 bin refinement
  → 评估 bin 质量
  → 得到 clean bins / MAGs
  → 多组 MAGs 去冗余得到 representative MAGs
  → 建立 MAG × sample 丰度矩阵
  → 补充 taxonomy 和功能注释
  → 整合 abundance、taxonomy、function 和环境变量进行生态学解释
```

如果项目是从 clean bins 或 representative MAGs 开始，实际工作流程可以概括为：

```text
Clean bins / representative MAGs
  → 去冗余或整理 MAG 集合
  → 批量功能注释
  → 注释结果整理
  → 结合丰度和 taxonomy 做下游分析与可视化
```
