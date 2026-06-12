#!/usr/bin/env Rscript

args <- commandArgs(trailingOnly = TRUE)

if (length(args) < 1) {
  stop("Usage: Rscript cazy_all.R <cazy_output_dir>")
}

work_dir <- args[1]
setwd(work_dir)

files <- list.files(pattern = "\\.sum$")

if (length(files) == 0) {
  stop("No .sum files found in CAZy output directory.")
}

all_ids <- c()
tables <- list()

for (file in files) {
  bin_id <- sub("\\.sum$", "", file)

  x <- read.table(
    file,
    sep = "\t",
    stringsAsFactors = FALSE,
    header = TRUE,
    quote = "",
    comment.char = ""
  )

  if (!all(c("entries", "count") %in% colnames(x))) {
    stop(paste("Input .sum file must contain columns: entries and count:", file))
  }

  part <- data.frame(
    CAZy_ID = x$entries,
    count = x$count,
    stringsAsFactors = FALSE
  )

  colnames(part)[2] <- bin_id

  tables[[bin_id]] <- part
  all_ids <- unique(c(all_ids, x$entries))
}

origin <- data.frame(CAZy_ID = all_ids, stringsAsFactors = FALSE)

for (bin_id in names(tables)) {
  origin <- merge(origin, tables[[bin_id]], by = "CAZy_ID", all = TRUE)
}

origin[is.na(origin)] <- 0

if (ncol(origin) > 1) {
  origin$sum <- rowSums(origin[, 2:ncol(origin), drop = FALSE])
  result <- origin[order(origin$sum, decreasing = TRUE), ]
} else {
  result <- origin
}

write.table(
  result,
  file = "cazy_all.txt",
  sep = "\t",
  row.names = FALSE,
  quote = FALSE
)
