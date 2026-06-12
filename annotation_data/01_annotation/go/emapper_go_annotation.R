#!/usr/bin/env Rscript

args <- commandArgs(trailingOnly = TRUE)

if (length(args) < 3) {
  stop("Usage: Rscript emapper_go_annotation.R <input_go_count_file> <go_annotation_file> <output_file>")
}

input_file <- args[1]
annotation_file <- args[2]
output_file <- args[3]

data <- read.table(
  input_file,
  sep = "\t",
  header = TRUE,
  stringsAsFactors = FALSE,
  quote = "",
  comment.char = "",
  check.names = FALSE
)

annotation <- read.table(
  annotation_file,
  sep = "\t",
  header = TRUE,
  stringsAsFactors = FALSE,
  quote = "",
  comment.char = "",
  check.names = FALSE
)

normalize_go_col <- function(df) {
  candidate_cols <- c("GO", "go", "GO_ID", "go_id", "GO_terms", "GOs", "term")
  matched <- intersect(candidate_cols, colnames(df))

  if (length(matched) > 0) {
    colnames(df)[colnames(df) == matched[1]] <- "GO"
  } else {
    colnames(df)[1] <- "GO"
  }

  return(df)
}

data <- normalize_go_col(data)
annotation <- normalize_go_col(annotation)

result <- merge(data, annotation, by = "GO", all.x = TRUE)

write.table(
  result,
  file = output_file,
  sep = "\t",
  row.names = FALSE,
  quote = FALSE
)
