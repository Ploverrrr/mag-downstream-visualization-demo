#!/usr/bin/env Rscript

# Top MAG abundance heatmap
#
# RStudio usage:
#   source("plot_top_mag_abundance_heatmap.R")
#   print(top_mag_abundance_heatmap_plot)
#
# Command-line usage:
#   Rscript plot_top_mag_abundance_heatmap.R
#
# Input:
#   ../../data/abundance_demo.csv
#   ../../data/design_demo.csv
#   ../../data/taxonomy_demo.csv
#
# Output:
#   outputs/top_mag_abundance_heatmap_data.csv
#   outputs/top_mag_annotation.csv
#   figures/top_mag_abundance_heatmap.pdf
#   figures/top_mag_abundance_heatmap.png

suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(readr)
  library(stringr)
  library(scales)
})

# -----------------------------
# Parameters
# -----------------------------

data_dir <- file.path("..", "..", "data")
output_dir <- "outputs"
figure_dir <- "figures"

abundance_file <- file.path(data_dir, "abundance_demo.csv")
design_file <- file.path(data_dir, "design_demo.csv")
taxonomy_file <- file.path(data_dir, "taxonomy_demo.csv")

top_n_mags <- 10
taxonomy_rank_for_label <- "genus"

# Transformation for heatmap color:
#   "relative" = use relative abundance directly
#   "log10"    = log10(relative abundance + pseudocount)
value_transform <- "log10"
pseudocount <- 1e-6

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

save_plot_pdf_png <- function(plot, basename, width = 8, height = 6, dpi = 300) {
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

clean_taxon <- function(x) {
  x <- ifelse(is.na(x) | x == "" | x == "NA", "Unclassified", x)
  x <- str_replace_all(x, "^[a-z]__", "")
  x
}

# -----------------------------
# Read input data
# -----------------------------

abundance <- smart_read(abundance_file) %>%
  safe_first_col_to_mag_id()

design <- smart_read(design_file)

taxonomy <- smart_read(taxonomy_file) %>%
  safe_first_col_to_mag_id()

if (!all(c("sample_id", "group") %in% names(design))) {
  stop("design table must contain columns: sample_id, group")
}

if (!taxonomy_rank_for_label %in% names(taxonomy)) {
  stop(
    "taxonomy rank '", taxonomy_rank_for_label, "' not found in taxonomy table. Available columns: ",
    paste(names(taxonomy), collapse = ", ")
  )
}

# -----------------------------
# Align abundance and design
# -----------------------------

sample_cols <- setdiff(names(abundance), "mag_id")
common_samples <- intersect(sample_cols, design$sample_id)

if (length(common_samples) == 0) {
  stop("No common samples found between abundance table and design table.")
}

design <- design %>%
  filter(sample_id %in% common_samples) %>%
  mutate(
    sample_id = factor(sample_id, levels = sample_id),
    group = factor(group, levels = unique(group))
  )

abundance <- abundance %>%
  select(mag_id, all_of(as.character(design$sample_id)))

# -----------------------------
# Select top MAGs
# -----------------------------

abundance_long <- abundance %>%
  pivot_longer(
    cols = -mag_id,
    names_to = "sample_id",
    values_to = "abundance"
  ) %>%
  mutate(
    abundance = as.numeric(abundance),
    abundance = ifelse(is.na(abundance), 0, abundance)
  ) %>%
  group_by(sample_id) %>%
  mutate(
    sample_total = sum(abundance, na.rm = TRUE),
    relative_abundance = ifelse(sample_total > 0, abundance / sample_total, 0)
  ) %>%
  ungroup()

top_mags <- abundance_long %>%
  group_by(mag_id) %>%
  summarise(
    mean_relative_abundance = mean(relative_abundance, na.rm = TRUE),
    max_relative_abundance = max(relative_abundance, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  arrange(desc(mean_relative_abundance), desc(max_relative_abundance)) %>%
  slice_head(n = top_n_mags)

taxonomy_label <- taxonomy %>%
  select(mag_id, taxon_label = all_of(taxonomy_rank_for_label)) %>%
  mutate(
    taxon_label = clean_taxon(taxon_label)
  )

top_mag_annotation <- top_mags %>%
  left_join(taxonomy_label, by = "mag_id") %>%
  mutate(
    taxon_label = ifelse(is.na(taxon_label), "Unclassified", taxon_label),
    mag_label = paste0(mag_id, " | ", taxon_label)
  )

plot_data <- abundance_long %>%
  filter(mag_id %in% top_mag_annotation$mag_id) %>%
  left_join(top_mag_annotation %>% select(mag_id, mag_label), by = "mag_id") %>%
  left_join(design, by = "sample_id") %>%
  mutate(
    plot_value = if (value_transform == "log10") {
      log10(relative_abundance + pseudocount)
    } else if (value_transform == "relative") {
      relative_abundance
    } else {
      relative_abundance
    }
  )

mag_order <- top_mag_annotation %>%
  arrange(mean_relative_abundance) %>%
  pull(mag_label)

plot_data <- plot_data %>%
  mutate(
    mag_label = factor(mag_label, levels = mag_order),
    sample_id = factor(sample_id, levels = levels(design$sample_id)),
    group = factor(group, levels = levels(design$group))
  )

# -----------------------------
# Save intermediate tables
# -----------------------------

write_csv(
  plot_data,
  file.path(output_dir, "top_mag_abundance_heatmap_data.csv")
)

write_csv(
  top_mag_annotation,
  file.path(output_dir, "top_mag_annotation.csv")
)

# -----------------------------
# Plot
# -----------------------------

fill_label <- ifelse(
  value_transform == "log10",
  "log10(relative abundance + 1e-6)",
  "Relative abundance"
)

top_mag_abundance_heatmap_plot <- ggplot(
  plot_data,
  aes(x = sample_id, y = mag_label, fill = plot_value)
) +
  geom_tile(color = "white", linewidth = 0.35) +
  facet_grid(
    . ~ group,
    scales = "free_x",
    space = "free_x"
  ) +
  scale_fill_gradient(
    low = "grey95",
    high = "grey20",
    name = fill_label
  ) +
  labs(
    title = "Top MAG abundance heatmap",
    subtitle = paste0(
      "Top ",
      top_n_mags,
      " MAGs ranked by mean relative abundance across samples."
    ),
    x = "Sample",
    y = "MAG"
  ) +
  theme_bw(base_size = 11) +
  theme(
    panel.grid = element_blank(),
    axis.text.x = element_text(angle = 45, hjust = 1, vjust = 1),
    axis.text.y = element_text(size = 8),
    strip.background = element_rect(fill = "grey92", color = "grey70"),
    strip.text = element_text(face = "bold"),
    legend.position = "right",
    plot.title = element_text(face = "bold", hjust = 0),
    plot.subtitle = element_text(size = 10, color = "grey35")
  )

# RStudio preview:
# If the plot does not appear automatically after source(),
# run this line manually in the Console:
#   print(top_mag_abundance_heatmap_plot)
if (interactive()) {
  print(top_mag_abundance_heatmap_plot)
}

save_plot_pdf_png(
  top_mag_abundance_heatmap_plot,
  basename = "top_mag_abundance_heatmap",
  width = 8.5,
  height = 6,
  dpi = 300
)

message("Done.")
message("For RStudio preview, run: print(top_mag_abundance_heatmap_plot)")