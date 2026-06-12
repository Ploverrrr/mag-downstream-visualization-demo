#!/usr/bin/env Rscript

# MAG taxonomy composition plot
#
# RStudio usage:
#   source("plot_taxonomy_composition.R")
#   print(taxonomy_composition_plot)
#
# Command-line usage:
#   Rscript plot_taxonomy_composition.R
#
# Input:
#   ../../data/abundance_demo.csv
#   ../../data/design_demo.csv
#   ../../data/taxonomy_demo.csv
#
# Output:
#   outputs/taxonomy_relative_abundance_by_sample.csv
#   outputs/taxonomy_relative_abundance_long.csv
#   figures/taxonomy_composition_by_sample.pdf
#   figures/taxonomy_composition_by_sample.png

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

taxonomy_rank <- "phylum"
top_n_taxa <- 8

abundance_file <- file.path(data_dir, "abundance_demo.csv")
design_file <- file.path(data_dir, "design_demo.csv")
taxonomy_file <- file.path(data_dir, "taxonomy_demo.csv")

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

save_plot_pdf_png <- function(plot, basename, width = 9, height = 5.5, dpi = 300) {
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

taxonomy <- smart_read(taxonomy_file) %>%
  safe_first_col_to_mag_id()

if (!all(c("sample_id", "group") %in% names(design))) {
  stop("design table must contain columns: sample_id, group")
}

if (!taxonomy_rank %in% names(taxonomy)) {
  stop(
    "taxonomy rank '", taxonomy_rank, "' not found in taxonomy table. Available columns: ",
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
# Build taxonomy abundance table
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
  )

taxonomy_clean <- taxonomy %>%
  select(mag_id, taxon = all_of(taxonomy_rank)) %>%
  mutate(
    taxon = ifelse(is.na(taxon) | taxon == "" | taxon == "NA", "Unclassified", taxon),
    taxon = str_replace_all(taxon, "^p__", ""),
    taxon = str_replace_all(taxon, "^d__", "")
  )

taxon_abundance <- abundance_long %>%
  left_join(taxonomy_clean, by = "mag_id") %>%
  mutate(taxon = ifelse(is.na(taxon), "Unclassified", taxon)) %>%
  group_by(sample_id, taxon) %>%
  summarise(
    abundance = sum(abundance, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  group_by(sample_id) %>%
  mutate(
    sample_total = sum(abundance, na.rm = TRUE),
    relative_abundance = ifelse(sample_total > 0, abundance / sample_total, 0)
  ) %>%
  ungroup() %>%
  select(sample_id, taxon, abundance, relative_abundance)

top_taxa <- taxon_abundance %>%
  group_by(taxon) %>%
  summarise(
    mean_relative_abundance = mean(relative_abundance, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  arrange(desc(mean_relative_abundance)) %>%
  slice_head(n = top_n_taxa) %>%
  pull(taxon)

taxon_abundance_plot <- taxon_abundance %>%
  mutate(
    taxon_plot = ifelse(taxon %in% top_taxa, taxon, "Others")
  ) %>%
  group_by(sample_id, taxon_plot) %>%
  summarise(
    abundance = sum(abundance, na.rm = TRUE),
    relative_abundance = sum(relative_abundance, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  left_join(design, by = "sample_id")

taxon_order <- taxon_abundance_plot %>%
  group_by(taxon_plot) %>%
  summarise(
    mean_relative_abundance = mean(relative_abundance, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  arrange(desc(mean_relative_abundance)) %>%
  pull(taxon_plot)

taxon_order <- c(setdiff(taxon_order, "Others"), "Others")

taxon_abundance_plot <- taxon_abundance_plot %>%
  mutate(
    taxon_plot = factor(taxon_plot, levels = rev(taxon_order)),
    sample_id = factor(sample_id, levels = levels(design$sample_id)),
    group = factor(group, levels = levels(design$group))
  )

# -----------------------------
# Save intermediate tables
# -----------------------------

write_csv(
  taxon_abundance,
  file.path(output_dir, "taxonomy_relative_abundance_long.csv")
)

relative_wide <- taxon_abundance_plot %>%
  select(sample_id, group, taxon_plot, relative_abundance) %>%
  pivot_wider(
    names_from = taxon_plot,
    values_from = relative_abundance,
    values_fill = 0
  )

write_csv(
  relative_wide,
  file.path(output_dir, "taxonomy_relative_abundance_by_sample.csv")
)

# -----------------------------
# Plot
# -----------------------------

taxonomy_composition_plot <- ggplot(
  taxon_abundance_plot,
  aes(x = sample_id, y = relative_abundance, fill = taxon_plot)
) +
  geom_col(width = 0.82, color = "white", linewidth = 0.15) +
  facet_grid(
    . ~ group,
    scales = "free_x",
    space = "free_x"
  ) +
  scale_y_continuous(
    labels = percent_format(accuracy = 1),
    expand = expansion(mult = c(0, 0.02))
  ) +
  labs(
    title = paste0("MAG taxonomy composition at ", taxonomy_rank, " level"),
    subtitle = paste0("Top ", top_n_taxa, " taxa are shown individually; remaining taxa are grouped as Others."),
    x = "Sample",
    y = "Relative abundance",
    fill = str_to_title(taxonomy_rank)
  ) +
  theme_bw(base_size = 12) +
  theme(
    panel.grid.major.x = element_blank(),
    panel.grid.minor = element_blank(),
    axis.text.x = element_text(angle = 45, hjust = 1, vjust = 1),
    strip.background = element_rect(fill = "grey92", color = "grey70"),
    strip.text = element_text(face = "bold"),
    legend.position = "right",
    plot.title = element_text(face = "bold", hjust = 0),
    plot.subtitle = element_text(size = 10, color = "grey35")
  )

# RStudio preview:
# If the plot does not appear automatically after source(),
# run this line manually in the Console:
#   print(taxonomy_composition_plot)
if (interactive()) {
  print(taxonomy_composition_plot)
}

# Save files
save_plot_pdf_png(
  taxonomy_composition_plot,
  basename = "taxonomy_composition_by_sample",
  width = 9,
  height = 5.5,
  dpi = 300
)

message("Done.")
message("For RStudio preview, run: print(taxonomy_composition_plot)")
