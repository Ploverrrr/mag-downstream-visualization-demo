#!/usr/bin/env Rscript

# CAZy group stacked bar plot
# Input:  result/cazy/cazy_group.txt
# Output: result/cazy/cazy_group_stack.pdf
#
# Public-safe version:
# - no hard-coded private paths
# - robust to different numbers of MAGs / CAZy groups
# - no reshape::melt dependency

args <- commandArgs(trailingOnly = TRUE)

if (length(args) < 1) {
  stop("Usage: Rscript cazy_group_stack.R <cazy_output_dir>")
}

work_dir <- args[1]
input_file <- file.path(work_dir, "cazy_group.txt")
output_file <- file.path(work_dir, "cazy_group_stack.pdf")

if (!file.exists(input_file)) {
  stop(paste("Input file not found:", input_file))
}

suppressPackageStartupMessages({
  library(ggplot2)
})

data <- read.table(
  input_file,
  header = TRUE,
  sep = "\t",
  check.names = FALSE,
  stringsAsFactors = FALSE,
  quote = "",
  comment.char = ""
)

if (nrow(data) == 0 || ncol(data) < 2) {
  stop("cazy_group.txt must contain at least one ID column and one count column.")
}

# The first column is usually a MAG/bin ID or CAZy group ID.
id_col <- colnames(data)[1]
colnames(data)[1] <- "MAG"

# Treat remaining columns as CAZy group count columns.
value_cols <- setdiff(colnames(data), "MAG")

for (col in value_cols) {
  data[[col]] <- suppressWarnings(as.numeric(data[[col]]))
  data[[col]][is.na(data[[col]])] <- 0
}

# Remove MAG rows with all-zero CAZy group counts.
data$total_count <- rowSums(data[, value_cols, drop = FALSE])
data <- data[data$total_count > 0, , drop = FALSE]

if (nrow(data) == 0) {
  stop("No non-zero CAZy group counts found.")
}

data$total_count <- NULL

# Reshape with base R to avoid reshape/reshape2/tidyr compatibility issues.
long_list <- lapply(value_cols, function(group_name) {
  data.frame(
    MAG = data$MAG,
    CAZy_group = group_name,
    Count = data[[group_name]],
    stringsAsFactors = FALSE
  )
})

long_data <- do.call(rbind, long_list)
long_data$Count <- as.numeric(long_data$Count)
long_data <- long_data[long_data$Count > 0, , drop = FALSE]

if (nrow(long_data) == 0) {
  stop("No non-zero values available for plotting.")
}

# Preserve input order.
long_data$MAG <- factor(long_data$MAG, levels = unique(data$MAG))
long_data$CAZy_group <- factor(long_data$CAZy_group, levels = value_cols)

mag_n <- length(unique(long_data$MAG))
width_value <- max(7, mag_n * 0.55)

p <- ggplot(long_data, aes(x = MAG, y = Count, fill = CAZy_group)) +
  geom_bar(stat = "identity", width = 0.8) +
  theme_bw() +
  labs(
    x = "MAG",
    y = "CAZy family count",
    fill = "CAZy group"
  ) +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1),
    panel.grid.major.x = element_blank()
  )

ggsave(output_file, p, width = width_value, height = 5)

message("Generated: ", output_file)
