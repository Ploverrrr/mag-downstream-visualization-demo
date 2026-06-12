#!/usr/bin/env Rscript

# KEGG weighted function summary
#
# RStudio usage:
#   source("plot_kegg_weighted_summary.R")
#   print(kegg_weighted_summary_plot)
#
# Command-line usage:
#   Rscript plot_kegg_weighted_summary.R
#
# Input:
#   ../../data/kegg_weighted_long.csv
#
# Output:
#   outputs/kegg_top_features_by_group.csv
#   outputs/kegg_feature_summary.csv
#   figures/kegg_weighted_summary_bubble.pdf
#   figures/kegg_weighted_summary_bubble.png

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

kegg_long_file <- file.path(data_dir, "kegg_weighted_long.csv")

top_n_features <- 30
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

save_plot_pdf_png <- function(plot, basename, width = 8.5, height = 8, dpi = 300) {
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
  possible_feature_cols <- c("feature_id", "ko", "KO", "kegg_id", "function_id")
  possible_sample_cols <- c("sample_id", "sample", "SampleID")
  possible_value_cols <- c("weighted_abundance", "abundance", "value", "weighted_value")

  feature_col <- intersect(possible_feature_cols, names(df))[1]
  sample_col <- intersect(possible_sample_cols, names(df))[1]
  value_col <- intersect(possible_value_cols, names(df))[1]

  if (is.na(feature_col)) {
    feature_col <- names(df)[1]
  }

  if (is.na(sample_col)) {
    feature_col_candidates <- setdiff(names(df), feature_col)
    stop(
      "Cannot detect sample column in KEGG long table. Available columns: ",
      paste(names(df), collapse = ", ")
    )
  }

  if (is.na(value_col)) {
    value_candidates <- setdiff(names(df), c(feature_col, sample_col, "group"))
    numeric_candidates <- value_candidates[sapply(df[value_candidates], is.numeric)]

    if (length(numeric_candidates) == 0) {
      stop(
        "Cannot detect value column in KEGG long table. Available columns: ",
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

# -----------------------------
# Read input data
# -----------------------------

kegg_long_raw <- smart_read(kegg_long_file)
cols <- detect_columns(kegg_long_raw)

kegg_long <- kegg_long_raw %>%
  rename(
    feature_id = all_of(cols$feature_col),
    sample_id = all_of(cols$sample_col),
    weighted_abundance = all_of(cols$value_col)
  ) %>%
  mutate(
    feature_id = as.character(feature_id),
    sample_id = as.character(sample_id),
    weighted_abundance = as.numeric(weighted_abundance),
    weighted_abundance = ifelse(is.na(weighted_abundance), 0, weighted_abundance)
  )

if (!"group" %in% names(kegg_long)) {
  message("No group column found in kegg_weighted_long.csv. Inferring group from sample_id is not supported here.")
  stop("Please include group column in kegg_weighted_long.csv or use kegg_weighted_by_group.csv instead.")
}

kegg_long <- kegg_long %>%
  mutate(group = factor(group, levels = unique(group)))

# -----------------------------
# Summarise top KEGG features
# -----------------------------

feature_summary <- kegg_long %>%
  group_by(feature_id) %>%
  summarise(
    total_weighted_abundance = sum(weighted_abundance, na.rm = TRUE),
    mean_weighted_abundance = mean(weighted_abundance, na.rm = TRUE),
    max_weighted_abundance = max(weighted_abundance, na.rm = TRUE),
    n_samples_nonzero = sum(weighted_abundance > 0, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  arrange(desc(total_weighted_abundance), desc(max_weighted_abundance))

top_features <- feature_summary %>%
  slice_head(n = top_n_features) %>%
  pull(feature_id)

plot_data <- kegg_long %>%
  filter(feature_id %in% top_features) %>%
  group_by(feature_id, group) %>%
  summarise(
    mean_weighted_abundance = mean(weighted_abundance, na.rm = TRUE),
    total_weighted_abundance = sum(weighted_abundance, na.rm = TRUE),
    n_samples = n(),
    n_samples_nonzero = sum(weighted_abundance > 0, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  left_join(
    feature_summary %>% select(feature_id, feature_total = total_weighted_abundance),
    by = "feature_id"
  ) %>%
  mutate(
    log10_mean_weighted_abundance = log10(mean_weighted_abundance + pseudocount)
  )

feature_order <- feature_summary %>%
  filter(feature_id %in% top_features) %>%
  arrange(total_weighted_abundance) %>%
  pull(feature_id)

plot_data <- plot_data %>%
  mutate(
    feature_id = factor(feature_id, levels = feature_order),
    group = factor(group, levels = levels(kegg_long$group))
  )

# -----------------------------
# Save intermediate tables
# -----------------------------

write_csv(
  feature_summary,
  file.path(output_dir, "kegg_feature_summary.csv")
)

write_csv(
  plot_data,
  file.path(output_dir, "kegg_top_features_by_group.csv")
)

# -----------------------------
# Plot
# -----------------------------

kegg_weighted_summary_plot <- ggplot(
  plot_data,
  aes(
    x = group,
    y = feature_id,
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
    title = "KEGG weighted function summary",
    subtitle = paste0(
      "Top ",
      top_n_features,
      " KEGG features ranked by total weighted abundance."
    ),
    x = "Group",
    y = "KEGG feature"
  ) +
  theme_bw(base_size = 11) +
  theme(
    panel.grid.major = element_line(color = "grey90", linewidth = 0.25),
    panel.grid.minor = element_blank(),
    axis.text.x = element_text(angle = 35, hjust = 1),
    axis.text.y = element_text(size = 7.5),
    legend.position = "right",
    plot.title = element_text(face = "bold", hjust = 0),
    plot.subtitle = element_text(size = 10, color = "grey35")
  )

# RStudio preview:
# If the plot does not appear automatically after source(),
# run this line manually in the Console:
#   print(kegg_weighted_summary_plot)
if (interactive()) {
  print(kegg_weighted_summary_plot)
}

save_plot_pdf_png(
  kegg_weighted_summary_plot,
  basename = "kegg_weighted_summary_bubble",
  width = 8.5,
  height = 8.5,
  dpi = 300
)

message("Done.")
message("For RStudio preview, run: print(kegg_weighted_summary_plot)")