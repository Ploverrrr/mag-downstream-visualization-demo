#!/usr/bin/env Rscript

args <- commandArgs(trailingOnly = TRUE)

if (length(args) < 2) {
  stop("Usage: Rscript kegg_pathway_level_bar.R <input_file> <output_pdf>")
}

input_file <- args[1]
output_pdf <- args[2]

library(ggplot2)

data <- read.table(
  input_file,
  sep = "\t",
  header = TRUE,
  stringsAsFactors = FALSE,
  quote = "",
  comment.char = ""
)

required_cols <- c("pathway_id", "pathway_num")
missing_cols <- setdiff(required_cols, colnames(data))

if (length(missing_cols) > 0) {
  stop(paste("Missing required columns:", paste(missing_cols, collapse = ", ")))
}

label_col <- "pathway_id"
for (candidate in c("pathway_name", "description", "name")) {
  if (candidate %in% colnames(data)) {
    label_col <- candidate
    break
  }
}

fill_col <- NULL
for (candidate in c("level_1", "level1", "category", "class")) {
  if (candidate %in% colnames(data)) {
    fill_col <- candidate
    break
  }
}

data$plot_label <- data[[label_col]]
data <- data[order(data$pathway_num, decreasing = FALSE), ]

if (!is.null(fill_col)) {
  p <- ggplot(data, aes_string(x = "plot_label", y = "pathway_num", fill = fill_col)) +
    geom_bar(stat = "identity") +
    coord_flip() +
    labs(x = "KEGG pathway", y = "Count", fill = fill_col)
} else {
  p <- ggplot(data, aes_string(x = "plot_label", y = "pathway_num")) +
    geom_bar(stat = "identity") +
    coord_flip() +
    labs(x = "KEGG pathway", y = "Count")
}

p <- p +
  theme(
    panel.grid = element_blank(),
    panel.background = element_rect(color = "black", fill = "transparent")
  )

ggsave(
  plot = p,
  filename = output_pdf,
  height = 7,
  width = 8
)
