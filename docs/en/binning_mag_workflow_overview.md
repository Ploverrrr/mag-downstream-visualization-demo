# Binning / MAG Workflow Overview

This note explains the main logic of binning / MAG analysis and how it connects to downstream MAG interpretation. It is written as a public-facing workflow guide for this demo repository, not as a complete raw-read metagenomics pipeline.

The repository itself starts after MAG/bin generation and focuses on annotation organization, result collection, and visualization. Some real projects start from raw reads, while others start from clean bins, representative MAGs, abundance matrices, or annotation outputs.

## 1. What Binning / MAG Analysis Is

Metagenomic sequencing produces mixed DNA fragments from a complex microbial community. Standard community-level taxonomic or functional summaries can show which taxa or genes are present, but they do not always answer genome-resolved questions such as:

- which organism-level genome carries a given functional potential;
- whether a function is concentrated in specific microbial lineages;
- which MAGs are abundant under particular sample conditions;
- how taxonomy, functional potential, and abundance relate to one another.

Binning / MAG analysis attempts to group contigs or scaffolds that likely come from the same or closely related genomes. The resulting draft genomes are usually called metagenome-assembled genomes, or MAGs.

## 2. Core Terms

| Term | Meaning |
|---|---|
| Raw reads | Original sequencing reads from the instrument |
| Clean reads | Reads after quality control and filtering |
| Contig | A continuous assembled sequence from reads |
| Scaffold | A longer sequence structure built from connected contigs; often used loosely with contig in workflows |
| Bin | A group of contigs/scaffolds inferred to come from one genome or a close genome group |
| MAG | Metagenome-assembled genome, usually referring to a quality-screened bin |
| Clean bin | A bin retained after quality filtering |
| Representative MAG | A non-redundant representative selected from similar MAGs |
| Abundance matrix | A MAG-by-sample table of abundance or coverage values |

## 3. Basis Of Binning

Binning tools use the idea that contigs from the same genome often share sequence composition and abundance patterns.

Common signals include:

- **Sequence composition**, such as GC content and tetranucleotide frequency.
- **Coverage / depth**, usually calculated by mapping clean reads back to assembled contigs.
- **Contig length**, because very short contigs often contain too little information for reliable binning.

## 4. Assembly: Clean Reads To Contigs

Upstream metagenomic workflows often start from clean reads. These have usually been filtered to remove low-quality reads, adapters, short reads, or other unwanted sequences.

Metagenomic assembly joins short reads into longer contigs. Longer contigs generally improve gene prediction, binning, functional annotation, and interpretation of whether genes are located in the same genome context.

Common metagenomic assemblers include MEGAHIT, metaSPAdes, and related tools.

### Co-Assembly Versus Sample-Wise Assembly

Two common assembly strategies are:

- **Co-assembly**: reads from multiple samples or groups are assembled together. This may improve recovery of low-abundance genomes, but increases computational cost and community complexity.
- **Sample-wise or group-wise assembly**: samples or groups are assembled separately. This can keep sample origin clearer, but often produces redundant or highly similar MAGs across samples, so downstream dereplication is usually needed.

## 5. Mapping, Depth, And Binning

Binning often requires read mapping because coverage patterns across samples provide useful information beyond sequence composition.

A common workflow is:

1. Map clean reads to assembled contigs with tools such as Bowtie2.
2. Convert, sort, and index mapping outputs with tools such as Samtools.
3. Calculate contig depth / coverage.
4. Run one or more binning tools.
5. Optionally refine bins by integrating outputs from multiple binning tools.

Common binning tools include MetaBAT2, MaxBin2, and CONCOCT. In more complete projects, multiple binning results may be integrated or refined with DAS Tool, MetaWRAP bin refinement, anvi'o, or similar workflows. Single-tool binning output can be a useful starting point, but bin refinement is often important for improving MAG quality.

Typical binning outputs are FASTA files such as:

```text
bin.1.fa
bin.2.fa
bin.3.fa
```

Each file contains a group of contigs or scaffolds inferred to belong to the same genome or closely related genomes.

## 6. Quality Assessment And Clean Bins

Raw bins are not automatically reliable draft genomes. Common problems include:

- incomplete bins;
- contamination from unrelated organisms;
- fragmented bins with many short contigs;
- duplicated or highly similar bins from different samples.

Common quality metrics include completeness, contamination, strain heterogeneity, N50, genome size, number of contigs, and GC content.

CheckM and CheckM2 are commonly used to estimate completeness and contamination from marker genes. Real projects may also use additional checks:

- GUNC can help detect cross-lineage contamination or chimeric genomes.
- GTDB-Tk is commonly used for standardized MAG taxonomy assignment.
- Coverage, GC distribution, taxonomy signals, and manual inspection may be used to examine suspicious bins.

A common medium-quality screening threshold is:

```text
Completeness >= 50%
Contamination <= 10%
```

The exact threshold should match the project goal. Phylogenetic analysis, metabolic reconstruction, representative genome display, or high-confidence ecological interpretation usually benefits from stricter MAG quality criteria.

## 7. Dereplication To Representative MAGs

When bins are generated from multiple samples or groups, the same or closely related genome may be recovered multiple times. Without dereplication, downstream annotation, phylogenetic analysis, and abundance comparison may count similar genomes repeatedly.

Tools such as dRep compare genomes, cluster highly similar MAGs, and select a representative genome from each cluster based on quality scoring. A common quality score is:

```text
Completeness - 5 * Contamination
```

In MAG dereplication, 95% ANI is often used as an approximate species-level operational threshold. This is a practical cutoff, not a strict biological species definition. Different databases, research fields, or project aims may use different thresholds or additional criteria.

It is usually better to quality-filter MAGs before dereplication, because very low-quality or contaminated bins may affect cluster membership and representative selection.

## 8. MAG Abundance Matrix

After representative MAGs are selected, downstream analysis often needs their abundance across samples.

This usually involves mapping clean reads from each sample to the representative MAG collection and calculating abundance or coverage with tools such as CoverM, MetaWRAP `quant_bins`, Salmon-related workflows, or other profiling methods.

A typical output is:

```text
Rows    = representative MAGs
Columns = samples
Values  = abundance values
```

The values may represent relative abundance, TPM-like values, coverage, reads-per-million-style normalized values, or another software-defined metric. These values should not be mixed without checking their definitions. Genome length normalization, sequencing depth normalization, multi-mapping read handling, and coverage breadth can all affect interpretation.

## 9. Taxonomy And Functional Annotation

Taxonomy assignment gives each MAG a lineage such as:

```text
Domain -> Phylum -> Class -> Order -> Family -> Genus -> Species
```

GTDB-Tk is commonly used for MAG classification because it assigns genomes within the GTDB taxonomy framework.

Functional annotation describes the genomic functional potential of a MAG. Common annotation targets include:

- KEGG KO / pathway;
- GO terms;
- COG functional categories;
- CAZyme families;
- EC numbers;
- genes related to specific metabolic pathways, environmental adaptation, or resistance.

It is important to distinguish functional potential from actual activity. A gene or pathway encoded in a MAG does not prove that the function is expressed, active, or causing an ecological effect in a sample.

## 10. From Annotation To Ecological Interpretation

MAG annotation alone is a list of genome-level potential. Ecological interpretation usually requires combining:

1. MAG taxonomy;
2. MAG abundance;
3. MAG functional annotation;
4. sample groups;
5. environmental variables.

This can support questions such as:

- which MAGs are likely key contributors;
- whether a function is concentrated in high-abundance MAGs;
- whether functional potential is broadly distributed or lineage-specific;
- whether MAG abundance or functional potential is associated with environmental gradients.

However, MAG abundance plus gene presence usually supports association and potential, not direct activity or causality. Stronger claims require additional evidence, such as metatranscriptomics, metaproteomics, metabolomics, experimental validation, or other independent data.

## 11. Describing Scope Accurately

If a project starts from clean bins or representative MAGs, it should not be described as a full raw-read-to-MAG pipeline.

Instead of writing:

```text
I completed the whole metagenomic assembly, binning, quality assessment, abundance profiling, and functional annotation workflow from raw reads.
```

Use a more accurate description:

```text
This analysis started from quality-controlled clean bins / MAGs and focused on dereplication, functional annotation, result organization, and downstream visualization.
```

This distinction is important for a public portfolio repository: it shows that the full workflow is understood without overstating which steps were actually performed in this demo.

## 12. Summary

A complete binning / MAG workflow can be summarized as:

```text
Clean reads
  -> assembly to contigs
  -> read mapping and contig depth calculation
  -> binning from sequence composition and abundance patterns
  -> optional integration and refinement of multiple binning results
  -> bin quality assessment
  -> clean bins / MAGs
  -> dereplication to representative MAGs
  -> MAG-by-sample abundance matrix
  -> taxonomy and functional annotation
  -> integrated interpretation with abundance, taxonomy, function, and metadata
```

For this demo repository, the practical scope is closer to:

```text
Clean bins / representative MAGs
  -> annotation workflow organization
  -> annotation result collection
  -> abundance / taxonomy / function integration
  -> downstream figures and public-safe visualization examples
```
