#!/usr/bin/env Rscript

args <- commandArgs(trailingOnly = TRUE)

if (length(args) < 2) {
  stop("Usage: Rscript prokka_cog_count_annotation_bar.R <input_cog_sum_annotation_file> <output_pdf>")
}

input_file <- args[1]
output_pdf <- args[2]

library(ggplot2)

data <- read.table(input_file, header = TRUE, sep = "\t", stringsAsFactors = FALSE)

required_cols <- c("func", "Count", "level_1")
missing_cols <- setdiff(required_cols, colnames(data))

if (length(missing_cols) > 0) {
  stop(paste("Missing required columns:", paste(missing_cols, collapse = ", ")))
}

data_sort <- data[order(data[, 3], data[, 2], decreasing = FALSE), ]

p <- ggplot(data_sort, aes(x = func, y = Count, fill = level_1)) +
  geom_bar(stat = "identity") +
  coord_flip() +
  labs(x = "COG level 2", y = "Count", fill = "COG level 1") +
  scale_x_discrete(limits = factor(data_sort[, 1])) +
  theme(
    panel.grid = element_blank(),
    panel.background = element_rect(color = "black", fill = "transparent")
  )

ggsave(
  plot = p,
  filename = output_pdf,
  height = 7,
  width = 7
)
