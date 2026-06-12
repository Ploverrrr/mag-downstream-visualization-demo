#!/usr/bin/env Rscript

args <- commandArgs(trailingOnly = TRUE)

if (length(args) < 1) {
  stop("Usage: Rscript cazy_group_pie.R <cazy_output_dir>")
}

work_dir <- args[1]
setwd(work_dir)

library(RColorBrewer)

data <- read.table(
  "cazy_group.txt",
  header = TRUE,
  sep = "\t",
  check.names = FALSE
)

if (!"CAZy_ID" %in% colnames(data)) {
  stop("cazy_group.txt must contain column: CAZy_ID")
}

dir.create("cazy_group_pie", showWarnings = FALSE)

bin_cols <- setdiff(colnames(data), "CAZy_ID")

for (bin_id in bin_cols) {
  values <- data[[bin_id]]

  if (sum(values) == 0) {
    next
  }

  output_file <- file.path("cazy_group_pie", paste0(bin_id, ".pdf"))

  percent <- round(values / sum(values) * 100, 1)
  labels <- paste(data$CAZy_ID, "(", percent, "% )")

  pdf(output_file, height = 7, width = 7)
  pie(
    values,
    main = bin_id,
    labels = labels,
    border = "white",
    col = brewer.pal(6, "Set3")
  )
  dev.off()
}
