#!/usr/bin/env Rscript

args <- commandArgs(trailingOnly = TRUE)

if (length(args) < 1) {
  stop("Usage: Rscript cazy_group_pheatmap_boxplot.R <cazy_output_dir>")
}

work_dir <- args[1]
setwd(work_dir)

library(pheatmap)
library(ggplot2)
library(reshape)

data <- read.table(
  "cazy_group.txt",
  header = TRUE,
  row.names = 1,
  sep = "\t",
  check.names = FALSE
)

if (nrow(data) == 0 || ncol(data) == 0) {
  stop("cazy_group.txt is empty or invalid.")
}

height_value <- ifelse(nrow(data) > 10, 7 + nrow(data) %/% 10, 7)
width_value <- ifelse(ncol(data) > 10, 7 + ncol(data) %/% 10, 7)

pdf("cazy_group_pheatmap.pdf", height = height_value, width = width_value)
pheatmap(data, scale = "column")
dev.off()

pdf("cazy_group_boxplot.pdf", height = 7, width = 8)

plot_data <- melt(t(data))

ggplot(plot_data, aes(x = X2, y = value, fill = X2)) +
  geom_boxplot() +
  labs(x = "", y = "CAZy number") +
  theme(
    plot.title = element_text(hjust = 0.5),
    legend.title = element_blank(),
    panel.grid = element_blank(),
    panel.background = element_rect(color = "black", fill = "transparent")
  )

dev.off()
