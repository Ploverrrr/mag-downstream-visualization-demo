#!/usr/bin/env Rscript

args <- commandArgs(trailingOnly = TRUE)

if (length(args) < 3) {
  stop("Usage: Rscript kofamscan_annotation.R <input_file> <mapping_file> <output_file>")
}

input_file <- args[1]
mapping_file <- args[2]
output_file <- args[3]

data <- read.table(
  input_file,
  sep = "\t",
  header = TRUE,
  stringsAsFactors = FALSE,
  quote = "",
  comment.char = ""
)

mapping <- read.table(
  mapping_file,
  sep = "\t",
  header = TRUE,
  stringsAsFactors = FALSE,
  quote = "",
  comment.char = ""
)

if (!"k_id" %in% colnames(data)) {
  stop("Input file must contain column: k_id")
}

if (!"k_id" %in% colnames(mapping)) {
  stop("Mapping file must contain column: k_id")
}

result <- merge(data, mapping, by = "k_id", all.x = TRUE)

write.table(
  result,
  file = output_file,
  sep = "\t",
  row.names = FALSE,
  quote = FALSE
)
