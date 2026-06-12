#!/usr/bin/env Rscript

args <- commandArgs(trailingOnly = TRUE)

if (length(args) < 3) {
  stop("Usage: Rscript prokka_cog_count_annotation.R <input_cog_sum_file> <cog_category_file> <output_file>")
}

input_file <- args[1]
db_file <- args[2]
output_file <- args[3]

data <- read.table(input_file, sep = "\t", header = TRUE, stringsAsFactors = FALSE)
db <- read.table(db_file, sep = "\t", header = TRUE, stringsAsFactors = FALSE)

result <- merge(data, db, by = "func", all.x = TRUE)

write.table(
  result,
  file = output_file,
  quote = FALSE,
  row.names = FALSE,
  sep = "\t"
)
