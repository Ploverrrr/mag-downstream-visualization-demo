#!/usr/bin/env Rscript

args <- commandArgs(trailingOnly = TRUE)

if (length(args) < 1) {
  stop("Usage: Rscript cazy_all_pie.R <cazy_output_dir>")
}

work_dir <- args[1]
setwd(work_dir)

library(RColorBrewer)

data <- read.table(
  "cazy_all.txt",
  header = TRUE,
  sep = "\t",
  row.names = 1,
  check.names = FALSE
)

if (nrow(data) == 0 || ncol(data) == 0) {
  stop("cazy_all.txt is empty or invalid.")
}

# Remove total sum column if present.
if ("sum" %in% colnames(data)) {
  data <- data[, setdiff(colnames(data), "sum"), drop = FALSE]
}

data_t <- data.frame(t(data), check.names = FALSE)
data_t$bin <- rownames(data_t)

dir.create("cazy_all_pie", showWarnings = FALSE)

family_cols <- setdiff(colnames(data_t), "bin")

for (family in family_cols) {
  input <- data.frame(
    count = data_t[[family]],
    bin = data_t$bin,
    stringsAsFactors = FALSE
  )

  input <- input[order(input$count, decreasing = TRUE), ]
  input <- input[input$count > 0, ]

  if (nrow(input) == 0) {
    next
  }

  top_n <- min(10, nrow(input))

  output_file <- file.path("cazy_all_pie", paste0(family, ".pdf"))
  labels <- paste(input$bin[1:top_n], "(", input$count[1:top_n], ")")

  pdf(output_file, height = 7, width = 7)
  pie(
    input$count[1:top_n],
    main = family,
    labels = labels,
    border = "white",
    col = brewer.pal(12, "Set3")
  )
  dev.off()
}
