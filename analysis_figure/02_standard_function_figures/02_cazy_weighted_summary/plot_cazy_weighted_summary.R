#!/usr/bin/env Rscript

# CAZy weighted function summary
#
# RStudio usage:
#   source("plot_cazy_weighted_summary.R")
#   print(cazy_weighted_summary_plot)
#
# Command-line usage:
#   Rscript plot_cazy_weighted_summary.R
#
# Input:
#   ../../data/cazy_weighted_long.csv
#   ../../data/cazy_annotation_long.csv
#
# Output:
#   outputs/cazy_family_summary.csv
#   outputs/cazy_top_families_by_group.csv
#   outputs/cazy_class_summary_by_group.csv
#   figures/cazy_weighted_summary_bubble.pdf
#   figures/cazy_weighted_summary_bubble.png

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

cazy_long_file <- file.path(data_dir, "cazy_weighted_long.csv")
cazy_annotation_file <- file.path(data_dir, "cazy_annotation_long.csv")

top_n_families <- 30
pseudocount <- 1e-9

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

save_plot_pdf_png <- function(plot, basename, width = 9, height = 8, dpi = 300) {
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

detect_columns <- function(df) {
  possible_feature_cols <- c("feature_id", "cazy_family", "family", "CAZy_family", "cazy_id")
  possible_sample_cols <- c("sample_id", "sample", "SampleID")
  possible_value_cols <- c("weighted_abundance", "abundance", "value", "weighted_value")

  feature_col <- intersect(possible_feature_cols, names(df))[1]
  sample_col <- intersect(possible_sample_cols, names(df))[1]
  value_col <- intersect(possible_value_cols, names(df))[1]

  if (is.na(feature_col)) {
    feature_col <- names(df)[1]
  }

  if (is.na(sample_col)) {
    stop(
      "Cannot detect sample column in CAZy long table. Available columns: ",
      paste(names(df), collapse = ", ")
    )
  }

  if (is.na(value_col)) {
    value_candidates <- setdiff(names(df), c(feature_col, sample_col, "group"))
    numeric_candidates <- value_candidates[sapply(df[value_candidates], is.numeric)]

    if (length(numeric_candidates) == 0) {
      stop(
        "Cannot detect value column in CAZy long table. Available columns: ",
        paste(names(df), collapse = ", ")
      )
    }

    value_col <- numeric_candidates[1]
  }

  list(
    feature_col = feature_col,
    sample_col = sample_col,
    value_col = value_col
  )
}

infer_cazy_class <- function(family) {
  str_extract(family, "^[A-Z]+")
}

# -----------------------------
# Read input data
# -----------------------------

cazy_long_raw <- smart_read(cazy_long_file)
cols <- detect_columns(cazy_long_raw)

cazy_long <- cazy_long_raw %>%
  rename(
    cazy_family = all_of(cols$feature_col),
    sample_id = all_of(cols$sample_col),
    weighted_abundance = all_of(cols$value_col)
  ) %>%
  mutate(
    cazy_family = as.character(cazy_family),
    sample_id = as.character(sample_id),
    weighted_abundance = as.numeric(weighted_abundance),
    weighted_abundance = ifelse(is.na(weighted_abundance), 0, weighted_abundance)
  )

if (!"group" %in% names(cazy_long)) {
  stop("cazy_weighted_long.csv must contain a group column.")
}

cazy_long <- cazy_long %>%
  mutate(
    group = factor(group, levels = unique(group)),
    cazy_class = infer_cazy_class(cazy_family),
    cazy_class = ifelse(is.na(cazy_class) | cazy_class == "", "Other", cazy_class)
  )

# Annotation file is optional enrichment.
# The main CAZy class is inferred from family prefix, so the plot can still run without using descriptions.
if (file.exists(cazy_annotation_file)) {
  cazy_annotation <- smart_read(cazy_annotation_file)
} else {
  cazy_annotation <- tibble()
}

# -----------------------------
# Summarise family and class
# -----------------------------

family_summary <- cazy_long %>%
  group_by(cazy_family, cazy_class) %>%
  summarise(
    total_weighted_abundance = sum(weighted_abundance, na.rm = TRUE),
    mean_weighted_abundance = mean(weighted_abundance, na.rm = TRUE),
    max_weighted_abundance = max(weighted_abundance, na.rm = TRUE),
    n_samples_nonzero = sum(weighted_abundance > 0, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  arrange(desc(total_weighted_abundance), desc(max_weighted_abundance))

top_families <- family_summary %>%
  slice_head(n = top_n_families) %>%
  pull(cazy_family)

plot_data <- cazy_long %>%
  filter(cazy_family %in% top_families) %>%
  group_by(cazy_family, cazy_class, group) %>%
  summarise(
    mean_weighted_abundance = mean(weighted_abundance, na.rm = TRUE),
    total_weighted_abundance = sum(weighted_abundance, na.rm = TRUE),
    n_samples = n(),
    n_samples_nonzero = sum(weighted_abundance > 0, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  left_join(
    family_summary %>% select(cazy_family, family_total = total_weighted_abundance),
    by = "cazy_family"
  ) %>%
  mutate(
    log10_mean_weighted_abundance = log10(mean_weighted_abundance + pseudocount)
  )

class_summary_by_group <- cazy_long %>%
  group_by(cazy_class, group) %>%
  summarise(
    mean_weighted_abundance = mean(weighted_abundance, na.rm = TRUE),
    total_weighted_abundance = sum(weighted_abundance, na.rm = TRUE),
    n_families = n_distinct(cazy_family),
    .groups = "drop"
  ) %>%
  arrange(cazy_class, group)

family_order <- family_summary %>%
  filter(cazy_family %in% top_families) %>%
  arrange(total_weighted_abundance) %>%
  pull(cazy_family)

class_order <- family_summary %>%
  filter(cazy_family %in% top_families) %>%
  group_by(cazy_class) %>%
  summarise(class_total = sum(total_weighted_abundance), .groups = "drop") %>%
  arrange(desc(class_total)) %>%
  pull(cazy_class)

plot_data <- plot_data %>%
  mutate(
    cazy_family = factor(cazy_family, levels = family_order),
    cazy_class = factor(cazy_class, levels = class_order),
    group = factor(group, levels = levels(cazy_long$group))
  )

# -----------------------------
# Save intermediate tables
# -----------------------------

write_csv(
  family_summary,
  file.path(output_dir, "cazy_family_summary.csv")
)

write_csv(
  plot_data,
  file.path(output_dir, "cazy_top_families_by_group.csv")
)

write_csv(
  class_summary_by_group,
  file.path(output_dir, "cazy_class_summary_by_group.csv")
)

# -----------------------------
# Plot
# -----------------------------

cazy_weighted_summary_plot <- ggplot(
  plot_data,
  aes(
    x = group,
    y = cazy_family,
    size = mean_weighted_abundance,
    fill = log10_mean_weighted_abundance
  )
) +
  geom_point(
    shape = 21,
    color = "grey25",
    alpha = 0.88,
    stroke = 0.25
  ) +
  facet_grid(
    cazy_class ~ .,
    scales = "free_y",
    space = "free_y"
  ) +
  scale_size_area(
    max_size = 8,
    name = "Mean weighted\nabundance"
  ) +
  scale_fill_gradient(
    low = "grey92",
    high = "grey20",
    name = "log10(mean + 1e-9)"
  ) +
  labs(
    title = "CAZy weighted family summary",
    subtitle = paste0(
      "Top ",
      top_n_families,
      " CAZy families ranked by total weighted abundance; facets show CAZy classes."
    ),
    x = "Group",
    y = "CAZy family"
  ) +
  theme_bw(base_size = 11) +
  theme(
    panel.grid.major = element_line(color = "grey90", linewidth = 0.25),
    panel.grid.minor = element_blank(),
    axis.text.x = element_text(angle = 35, hjust = 1),
    axis.text.y = element_text(size = 7.5),
    strip.background = element_rect(fill = "grey92", color = "grey70"),
    strip.text.y = element_text(face = "bold", angle = 0),
    legend.position = "right",
    plot.title = element_text(face = "bold", hjust = 0),
    plot.subtitle = element_text(size = 10, color = "grey35")
  )

# RStudio preview:
# If the plot does not appear automatically after source(),
# run this line manually in the Console:
#   print(cazy_weighted_summary_plot)
if (interactive()) {
  print(cazy_weighted_summary_plot)
}

save_plot_pdf_png(
  cazy_weighted_summary_plot,
  basename = "cazy_weighted_summary_bubble",
  width = 9,
  height = 9,
  dpi = 300
)

message("Done.")
message("For RStudio preview, run: print(cazy_weighted_summary_plot)")
