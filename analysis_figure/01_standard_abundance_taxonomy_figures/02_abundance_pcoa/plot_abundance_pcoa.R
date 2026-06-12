#!/usr/bin/env Rscript

# MAG abundance PCoA plot
#
# RStudio usage:
#   source("plot_abundance_pcoa.R")
#   print(abundance_pcoa_plot)
#
# Command-line usage:
#   Rscript plot_abundance_pcoa.R
#
# Input:
#   ../../data/abundance_demo.csv
#   ../../data/design_demo.csv
#
# Output:
#   outputs/pcoa_coordinates.csv
#   outputs/permanova_stats.csv
#   figures/abundance_pcoa_bray_curtis.pdf
#   figures/abundance_pcoa_bray_curtis.png
#
# Note:
#   This script follows a standard ordination workflow.
#   With very small demo datasets, group ellipses and PERMANOVA results may be unstable.
#   Treat statistical annotations as workflow demonstration rather than biological evidence.
#   This demo dataset contains only six samples.
#   stat_ellipse() may issue "Too few points to calculate an ellipse" warnings.
#   This is expected for small toy data and does not indicate a workflow failure.
#   Re-run with larger real or public datasets for publication-style ordination.


suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(readr)
  library(vegan)
})

# -----------------------------
# Parameters
# -----------------------------

data_dir <- file.path("..", "..", "data")
output_dir <- "outputs"
figure_dir <- "figures"

abundance_file <- file.path(data_dir, "abundance_demo.csv")
design_file <- file.path(data_dir, "design_demo.csv")

distance_method <- "bray"

dir.create(output_dir, showWarnings = FALSE, recursive = TRUE)
dir.create(figure_dir, showWarnings = FALSE, recursive = TRUE)

# -----------------------------
# Helper functions
# -----------------------------

smart_read <- function(file_path) {
  if (!file.exists(file_path)) {
    stop("Input file not found: ", file_path)
  }

  first_line <- readLines(file_path, n = 1, warn = FALSE)

  if (grepl("\t", first_line)) {
    readr::read_tsv(file_path, show_col_types = FALSE)
  } else {
    readr::read_csv(file_path, show_col_types = FALSE)
  }
}

safe_first_col_to_mag_id <- function(df) {
  names(df)[1] <- "mag_id"
  df
}

save_plot_pdf_png <- function(plot, basename, width = 7.2, height = 5.8, dpi = 300) {
  pdf_file <- file.path(figure_dir, paste0(basename, ".pdf"))
  png_file <- file.path(figure_dir, paste0(basename, ".png"))

  ggsave(
    filename = pdf_file,
    plot = plot,
    width = width,
    height = height,
    device = "pdf"
  )

  ggsave(
    filename = png_file,
    plot = plot,
    width = width,
    height = height,
    dpi = dpi,
    bg = "white"
  )

  message("Saved: ", pdf_file)
  message("Saved: ", png_file)
}

# -----------------------------
# Read input data
# -----------------------------

abundance <- smart_read(abundance_file) %>%
  safe_first_col_to_mag_id()

design <- smart_read(design_file)

if (!all(c("sample_id", "group") %in% names(design))) {
  stop("design table must contain columns: sample_id, group")
}

# -----------------------------
# Align abundance and design
# -----------------------------

sample_cols <- setdiff(names(abundance), "mag_id")
common_samples <- intersect(sample_cols, design$sample_id)

if (length(common_samples) < 3) {
  stop("PCoA requires at least 3 matched samples. Matched samples found: ", length(common_samples))
}

design <- design %>%
  filter(sample_id %in% common_samples) %>%
  mutate(
    sample_id = factor(sample_id, levels = sample_id),
    group = factor(group, levels = unique(group))
  )

abundance <- abundance %>%
  select(mag_id, all_of(as.character(design$sample_id)))

# MAG x sample -> sample x MAG
abundance_matrix <- abundance %>%
  as.data.frame()

rownames(abundance_matrix) <- abundance_matrix$mag_id

abundance_matrix <- abundance_matrix %>%
  select(-mag_id) %>%
  t() %>%
  as.data.frame()

abundance_matrix <- abundance_matrix[as.character(design$sample_id), , drop = FALSE]

abundance_matrix[] <- lapply(abundance_matrix, function(x) {
  x <- as.numeric(x)
  x[is.na(x)] <- 0
  x
})

# Remove MAG columns with zero abundance across all samples
nonzero_cols <- colSums(abundance_matrix, na.rm = TRUE) > 0
abundance_matrix <- abundance_matrix[, nonzero_cols, drop = FALSE]

if (ncol(abundance_matrix) < 2) {
  stop("PCoA requires at least 2 non-zero MAG/features after filtering.")
}

# -----------------------------
# Bray-Curtis distance and PCoA
# -----------------------------

distance_matrix <- vegan::vegdist(abundance_matrix, method = distance_method)

pcoa_result <- cmdscale(
  distance_matrix,
  eig = TRUE,
  k = 2
)

if (any(is.na(pcoa_result$points))) {
  stop("PCoA produced NA coordinates. Please check abundance input.")
}

eigenvalues <- pcoa_result$eig
positive_eigenvalues <- eigenvalues[eigenvalues > 0]

pc1_var <- ifelse(
  length(positive_eigenvalues) > 0,
  round(100 * eigenvalues[1] / sum(positive_eigenvalues), 1),
  NA
)

pc2_var <- ifelse(
  length(positive_eigenvalues) > 1,
  round(100 * eigenvalues[2] / sum(positive_eigenvalues), 1),
  NA
)

pcoa_coordinates <- data.frame(
  sample_id = rownames(pcoa_result$points),
  PCoA1 = pcoa_result$points[, 1],
  PCoA2 = pcoa_result$points[, 2],
  stringsAsFactors = FALSE
) %>%
  left_join(design, by = "sample_id") %>%
  mutate(
    sample_id = factor(sample_id, levels = levels(design$sample_id)),
    group = factor(group, levels = levels(design$group))
  )

write_csv(
  pcoa_coordinates,
  file.path(output_dir, "pcoa_coordinates.csv")
)

# -----------------------------
# PERMANOVA
# -----------------------------

permanova_result <- vegan::adonis2(
  distance_matrix ~ group,
  data = design,
  permutations = 999
)

permanova_table <- as.data.frame(permanova_result)
permanova_table$term <- rownames(permanova_table)
rownames(permanova_table) <- NULL

permanova_table <- permanova_table %>%
  select(term, everything())

write_csv(
  permanova_table,
  file.path(output_dir, "permanova_stats.csv")
)

group_row <- permanova_table %>%
  filter(term == "group")

permanova_label <- if (nrow(group_row) == 1) {
  r2_value <- group_row$R2[1]
  p_value <- group_row$`Pr(>F)`[1]

  paste0(
    "PERMANOVA: R² = ",
    round(r2_value, 3),
    ", P = ",
    signif(p_value, 3)
  )
} else {
  "PERMANOVA: not available"
}

# -----------------------------
# Plot
# -----------------------------

abundance_pcoa_plot <- ggplot(
  pcoa_coordinates,
  aes(x = PCoA1, y = PCoA2, color = group, fill = group)
) +
  stat_ellipse(
    geom = "polygon",
    type = "t",
    alpha = 0.12,
    linewidth = 0.4,
    show.legend = FALSE
  ) +
  stat_ellipse(
    type = "t",
    linewidth = 0.7,
    show.legend = FALSE
  ) +
  geom_point(
    size = 3.6,
    shape = 21,
    stroke = 0.8,
    color = "grey20"
  ) +
  geom_text(
    aes(label = sample_id),
    size = 3.2,
    vjust = -1,
    show.legend = FALSE
  ) +
  annotate(
    "text",
    x = min(pcoa_coordinates$PCoA1, na.rm = TRUE),
    y = max(pcoa_coordinates$PCoA2, na.rm = TRUE),
    label = permanova_label,
    hjust = 0,
    vjust = 1,
    size = 3.5
  ) +
  labs(
    title = "MAG abundance PCoA",
    subtitle = paste0(
      "Distance: ",
      stringr::str_to_title(distance_method),
      "-Curtis. Small demo datasets may yield unstable ellipses and PERMANOVA statistics."
    ),
    x = paste0("PCoA1 (", pc1_var, "%)"),
    y = paste0("PCoA2 (", pc2_var, "%)"),
    color = "Group",
    fill = "Group"
  ) +
  theme_bw(base_size = 12) +
  theme(
    panel.grid.minor = element_blank(),
    legend.position = "right",
    plot.title = element_text(face = "bold", hjust = 0),
    plot.subtitle = element_text(size = 10, color = "grey35")
  )

# RStudio preview:
# If the plot does not appear automatically after source(),
# run this line manually in the Console:
#   print(abundance_pcoa_plot)
if (interactive()) {
  print(abundance_pcoa_plot)
}

save_plot_pdf_png(
  abundance_pcoa_plot,
  basename = "abundance_pcoa_bray_curtis",
  width = 7.2,
  height = 5.8,
  dpi = 300
)

message("Done.")
message("For RStudio preview, run: print(abundance_pcoa_plot)")
