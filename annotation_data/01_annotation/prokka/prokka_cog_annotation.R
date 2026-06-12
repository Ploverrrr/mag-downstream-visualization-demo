#!/usr/bin/env Rscript

args <- commandArgs(trailingOnly = TRUE)

if (length(args) < 3) {
  stop("Usage: Rscript prokka_cog_annotation.R <input_cog_file> <cog_anno_file> <output_file>")
}

input_file <- args[1]
db_file <- args[2]
output_file <- args[3]

data <- read.table(input_file, sep = "\t", header = TRUE, stringsAsFactors = FALSE, quote = "")
db <- read.table(db_file, sep = "\t", header = TRUE, stringsAsFactors = FALSE, quote = "")

result <- merge(data, db, by = "COG", all.x = TRUE)

write.table(
  result,
  file = output_file,
  sep = "\t",
  row.names = FALSE,
  quote = FALSE
)
