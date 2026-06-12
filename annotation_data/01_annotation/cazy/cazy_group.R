#!/usr/bin/env Rscript

args <- commandArgs(trailingOnly = TRUE)

if (length(args) < 1) {
  stop("Usage: Rscript cazy_group.R <cazy_output_dir>")
}

work_dir <- args[1]
setwd(work_dir)

files <- list.files(pattern = "\\.clean$")

if (length(files) == 0) {
  stop("No .clean files found in CAZy output directory.")
}

origin <- data.frame(CAZy_ID = c("AA", "CBM", "CE", "GH", "GT", "PL"))

for (file in files) {
  bin_id <- sub("\\.clean$", "", file)

  x <- read.table(
    file,
    sep = "\t",
    stringsAsFactors = FALSE,
    header = TRUE,
    quote = "",
    comment.char = ""
  )

  if (ncol(x) < 1) {
    next
  }

  tab <- as.data.frame(table(x[[1]]), stringsAsFactors = FALSE)
  colnames(tab) <- c("CAZy_ID", bin_id)

  origin <- merge(origin, tab, by = "CAZy_ID", all = TRUE)
}

origin[is.na(origin)] <- 0

write.table(
  origin,
  file = "cazy_group.txt",
  sep = "\t",
  row.names = FALSE,
  quote = FALSE
)
