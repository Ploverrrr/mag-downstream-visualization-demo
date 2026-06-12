#!/usr/bin/env Rscript

args <- commandArgs(trailingOnly = TRUE)

if (length(args) < 2) {
  stop("Usage: Rscript prokka_fun_count.R <input_tsv_dir> <output_file>")
}

input_dir <- args[1]
output_file <- args[2]

files <- list.files(input_dir, pattern = "\\.tsv$", full.names = TRUE)

if (length(files) == 0) {
  stop(paste("No .tsv files found in:", input_dir))
}

Bin_ID <- tools::file_path_sans_ext(basename(files))

ml <- lapply(files, function(f) {
  read.table(
    f,
    sep = "\t",
    na.strings = "",
    stringsAsFactors = FALSE,
    header = TRUE,
    quote = "",
    comment.char = ""
  )
})

count_non_na <- function(df, colname) {
  if (!colname %in% colnames(df)) {
    return(NA_integer_)
  }
  sum(!is.na(df[[colname]]) & df[[colname]] != "")
}

EC_num <- sapply(ml, count_non_na, colname = "EC_number")
COG_num <- sapply(ml, count_non_na, colname = "COG")
GENE_num <- sapply(ml, count_non_na, colname = "gene")

Total_num <- sapply(ml, function(df) {
  if (!"ftype" %in% colnames(df)) {
    return(NA_integer_)
  }
  length(df$ftype)
})

count_ftype <- function(df, target) {
  if (!"ftype" %in% colnames(df)) {
    return(NA_integer_)
  }
  sum(df$ftype == target, na.rm = TRUE)
}

CDS_num <- sapply(ml, count_ftype, target = "CDS")
rRNA_num <- sapply(ml, count_ftype, target = "rRNA")
tRNA_num <- sapply(ml, count_ftype, target = "tRNA")
tmRNA_num <- sapply(ml, count_ftype, target = "tmRNA")

prokka_result <- data.frame(
  Bin_ID,
  Total_num,
  EC_num,
  COG_num,
  GENE_num,
  CDS_num,
  tRNA_num,
  rRNA_num,
  tmRNA_num
)

write.table(
  prokka_result,
  file = output_file,
  sep = "\t",
  quote = FALSE,
  row.names = FALSE
)