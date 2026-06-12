#!/usr/bin/env Rscript

args <- commandArgs(trailingOnly = TRUE)

if (length(args) < 2) {
  stop("Usage: Rscript emapper_go_bar.R <input_go_annotation_file> <output_pdf>")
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
  comment.char = "",
  check.names = FALSE
)

if (!"Count" %in% colnames(data)) {
  stop("Input file must contain column: Count")
}

label_col <- "GO"
for (candidate in c("term", "Term", "GO_term", "go_term", "name", "Name", "description", "Description")) {
  if (candidate %in% colnames(data)) {
    label_col <- candidate
    break
  }
}

fill_col <- NULL
for (candidate in c("ontology", "Ontology", "category", "Category", "level_1", "class")) {
  if (candidate %in% colnames(data)) {
    fill_col <- candidate
    break
  }
}

data$plot_label <- data[[label_col]]
data <- data[order(data$Count, decreasing = FALSE), ]

if (!is.null(fill_col)) {
  p <- ggplot(data, aes_string(x = "plot_label", y = "Count", fill = fill_col)) +
    geom_bar(stat = "identity") +
    coord_flip() +
    labs(x = "GO term", y = "Count", fill = fill_col)
} else {
  p <- ggplot(data, aes_string(x = "plot_label", y = "Count")) +
    geom_bar(stat = "identity") +
    coord_flip() +
    labs(x = "GO term", y = "Count")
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
