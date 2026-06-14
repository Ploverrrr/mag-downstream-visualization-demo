# MAG/bin FASTA Inputs

Place local MAG/bin genome FASTA files in this folder before running the annotation workflow.

This folder is intentionally empty in the public repository. Private MAGs, unpublished genome bins, raw reads, assemblies, and sequence-derived intermediate files are not redistributed here.

## Expected Files

The Prokka workflow reads genome files directly from this folder:

```text
annotation_data/01_annotation/bin_raw/
├── bin.001.fa
├── bin.002.fna
└── bin.003.fasta
```

Supported filename extensions:

- `.fa`
- `.fasta`
- `.fna`

Use stable, analysis-safe MAG IDs in filenames. The filename stem becomes the MAG/bin ID used by downstream annotation outputs.

## Public Or Toy Inputs

For a public reproducibility test, use only MAG/bin FASTA files that are clearly redistributable or generated as toy examples. Do not place private project MAGs in this repository.

If you use public genomes, document their source, accession, license or terms of use, and download date outside this folder or in your own project notes.

## Downstream Outputs

The Prokka workflow writes annotation results under:

```text
annotation_data/01_annotation/result/prokka/
annotation_data/01_annotation/result/cog/
```

Those outputs are also treated as local working results unless they have been explicitly sanitized and documented for public release.
