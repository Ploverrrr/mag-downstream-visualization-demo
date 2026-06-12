#!/usr/bin/env Rscript

# COG category summary
#
# RStudio usage:
#   source("plot_cog_category_summary.R")
#   print(cog_category_summary_plot)
#
# Command-line usage:
#   Rscript plot_cog_category_summary.R
#
# Input:
#   ../../data/cog_weighted_long.csv
#   ../../data/cog_category_annotation.csv
#
# Output:
#   outputs/cog_category_summary.csv
#   outputs/cog_category_summary_by_group.csv
#   figures/cog_category_summary_barplot.pdf
#   figures/cog_category_summary_barplot.png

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

cog_long_file <- file.path(data_dir, "cog_weighted_long.csv")
cog_annotation_file <- file.path(data_dir, "cog_category_annotation.csv")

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

save_plot_pdf_png <- function(plot, basename, width = 10, height = 6, dpi = 300) {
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
  possible_feature_cols <- c("feature_id", "cog_category", "category", "COG_category", "cog_id")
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
      "Cannot detect sample column in COG long table. Available columns: ",
      paste(names(df), collapse = ", ")
    )
  }

  if (is.na(value_col)) {
    value_candidates <- setdiff(names(df), c(feature_col, sample_col, "group"))
    numeric_candidates <- value_candidates[sapply(df[value_candidates], is.numeric)]

    if (length(numeric_candidates) == 0) {
      stop(
        "Cannot detect value column in COG long table. Available columns: ",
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

cog_long_raw <- smart_read(cog_long_file)
cols <- detect_columns(cog_long_raw)

cog_long <- cog_long_raw %>%
  rename(
    cog_category = all_of(cols$feature_col),
    sample_id = all_of(cols$sample_col),
    weighted_abundance = all_of(cols$value_col)
  ) %>%
  mutate(
    cog_category = as.character(cog_category),
    sample_id = as.character(sample_id),
    weighted_abundance = as.numeric(weighted_abundance),
    weighted_abundance = ifelse(is.na(weighted_abundance), 0, weighted_abundance)
  )

if (!"group" %in% names(cog_long)) {
  stop("cog_weighted_long.csv must contain a group column.")
}

cog_long <- cog_long %>%
  mutate(group = factor(group, levels = unique(group)))

if (file.exists(cog_annotation_file)) {
  cog_annotation <- smart_read(cog_annotation_file)

  names(cog_annotation)[1] <- "cog_category"

  # Try to find a description column.
  description_candidates <- setdiff(names(cog_annotation), "cog_category")
  description_col <- description_candidates[
    str_detect(tolower(description_candidates), "description|name|annotation")
  ][1]

  if (is.na(description_col) && length(description_candidates) > 0) {
    description_col <- description_candidates[1]
  }

  cog_annotation <- cog_annotation %>%
    mutate(cog_category = as.character(cog_category)) %>%
    select(cog_category, cog_description = all_of(description_col))
} else {
  cog_annotation <- tibble(
    cog_category = unique(cog_long$cog_category),
    cog_description = unique(cog_long$cog_category)
  )
}

# -----------------------------
# Summarise COG categories
# -----------------------------

category_summary <- cog_long %>%
  group_by(cog_category) %>%
  summarise(
    total_weighted_abundance = sum(weighted_abundance, na.rm = TRUE),
    mean_weighted_abundance = mean(weighted_abundance, na.rm = TRUE),
    max_weighted_abundance = max(weighted_abundance, na.rm = TRUE),
    n_samples_nonzero = sum(weighted_abundance > 0, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  left_join(cog_annotation, by = "cog_category") %>%
  mutate(
    cog_description = ifelse(
      is.na(cog_description) | cog_description == "",
      cog_category,
      cog_description
    ),
    category_label = paste0(cog_category, " | ", cog_description)
  ) %>%
  arrange(desc(total_weighted_abundance), cog_category)

summary_by_group <- cog_long %>%
  group_by(cog_category, group) %>%
  summarise(
    mean_weighted_abundance = mean(weighted_abundance, na.rm = TRUE),
    total_weighted_abundance = sum(weighted_abundance, na.rm = TRUE),
    n_samples = n(),
    n_samples_nonzero = sum(weighted_abundance > 0, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  left_join(
    category_summary %>% select(cog_category, cog_description, category_label, category_total = total_weighted_abundance),
    by = "cog_category"
  )

category_order <- category_summary %>%
  arrange(total_weighted_abundance) %>%
  pull(category_label)

summary_by_group <- summary_by_group %>%
  mutate(
    category_label = factor(category_label, levels = category_order),
    group = factor(group, levels = levels(cog_long$group)),
    log10_mean_weighted_abundance = log10(mean_weighted_abundance + pseudocount)
  )

# -----------------------------
# Save intermediate tables
# -----------------------------

write_csv(
  category_summary,
  file.path(output_dir, "cog_category_summary.csv")
)

write_csv(
  summary_by_group,
  file.path(output_dir, "cog_category_summary_by_group.csv")
)

# -----------------------------
# Plot
# -----------------------------

cog_category_summary_plot <- ggplot(
  summary_by_group,
  aes(
    x = mean_weighted_abundance,
    y = category_label,
    fill = group
  )
) +
  geom_col(
    position = position_dodge(width = 0.72),
    width = 0.65,
    color = "grey30",
    linewidth = 0.15
  ) +
  scale_x_continuous(
    labels = label_number(accuracy = 0.01),
    expand = expansion(mult = c(0, 0.05))
  ) +
  labs(
    title = "COG category weighted abundance summary",
    subtitle = "Mean weighted abundance by group for each COG functional category.",
    x = "Mean weighted abundance",
    y = "COG category",
    fill = "Group"
  ) +
  theme_bw(base_size = 11) +
  theme(
    panel.grid.major.y = element_blank(),
    panel.grid.minor = element_blank(),
    axis.text.y = element_text(size = 7.2),
    legend.position = "right",
    plot.title = element_text(face = "bold", hjust = 0),
    plot.subtitle = element_text(size = 10, color = "grey35")
  )

# RStudio preview:
# If the plot does not appear automatically after source(),
# run this line manually in the Console:
#   print(cog_category_summary_plot)
if (interactive()) {
  print(cog_category_summary_plot)
}

save_plot_pdf_png(
  cog_category_summary_plot,
  basename = "cog_category_summary_barplot",
  width = 10,
  height = 6.8,
  dpi = 300
)

message("Done.")
message("For RStudio preview, run: print(cog_category_summary_plot)")