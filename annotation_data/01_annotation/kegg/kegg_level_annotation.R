#!/usr/bin/env Rscript

args <- commandArgs(trailingOnly = TRUE)

if (length(args) < 3) {
  stop("Usage: Rscript kegg_level_annotation.R <input_file> <pathway_annotation_file> <output_file>")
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

normalize_pathway_id_col <- function(df) {
  candidate_cols <- c(
    "pathway_id", "Pathway_ID", "PATHWAY_ID",
    "pathway", "Pathway", "PATHWAY",
    "map_id", "map", "Map",
    "id", "ID"
  )

  matched <- intersect(candidate_cols, colnames(df))

  if (length(matched) > 0) {
    colnames(df)[colnames(df) == matched[1]] <- "pathway_id"
  } else {
    colnames(df)[1] <- "pathway_id"
  }

  return(df)
}

data <- normalize_pathway_id_col(data)
annotation <- normalize_pathway_id_col(annotation)

result <- merge(data, annotation, by = "pathway_id", all.x = TRUE)

write.table(
  result,
  file = output_file,
  sep = "\t",
  row.names = FALSE,
  quote = FALSE
)
