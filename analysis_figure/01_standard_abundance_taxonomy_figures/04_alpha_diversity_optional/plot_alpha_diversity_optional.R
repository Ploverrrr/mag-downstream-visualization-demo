#!/usr/bin/env Rscript

# Alpha diversity optional plot
#
# RStudio usage:
#   source("plot_alpha_diversity_optional.R")
#   print(alpha_diversity_plot)
#
# Command-line usage:
#   Rscript plot_alpha_diversity_optional.R
#
# Input:
#   ../../data/abundance_demo.csv
#   ../../data/design_demo.csv
#
# Output:
#   outputs/alpha_diversity_indices.csv
#   outputs/alpha_diversity_wilcox_tests.csv
#   figures/alpha_diversity_optional.pdf
#   figures/alpha_diversity_optional.png
#
# Note:
#   This is a standard alpha-diversity workflow.
#   With small toy datasets, statistical tests should be treated as workflow demonstration only.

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

# If abundance values are relative abundances, Observed/Chao1 are less interpretable.
# They are still included here to demonstrate the standard workflow.
include_richness_indices <- TRUE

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

run_pairwise_wilcox <- function(alpha_long) {
  group_levels <- levels(alpha_long$group)

  if (length(group_levels) < 2) {
    return(tibble(
      metric = character(),
      group_1 = character(),
      group_2 = character(),
      p_value = numeric(),
      note = character()
    ))
  }

  comparisons <- combn(group_levels, 2, simplify = FALSE)

  results <- list()

  for (metric_i in unique(alpha_long$metric)) {
    metric_data <- alpha_long %>%
      filter(metric == metric_i)

    for (comparison_i in comparisons) {
      g1 <- comparison_i[1]
      g2 <- comparison_i[2]

      x <- metric_data %>%
        filter(group == g1) %>%
        pull(value)

      y <- metric_data %>%
        filter(group == g2) %>%
        pull(value)

      test_result <- tryCatch(
        {
          wt <- wilcox.test(x, y, exact = FALSE)
          tibble(
            metric = metric_i,
            group_1 = g1,
            group_2 = g2,
            p_value = wt$p.value,
            note = "Wilcoxon rank-sum test; small demo sample size."
          )
        },
        error = function(e) {
          tibble(
            metric = metric_i,
            group_1 = g1,
            group_2 = g2,
            p_value = NA_real_,
            note = paste("Test failed:", e$message)
          )
        }
      )

      results[[length(results) + 1]] <- test_result
    }
  }

  bind_rows(results) %>%
    group_by(metric) %>%
    mutate(p_adjust_bh = p.adjust(p_value, method = "BH")) %>%
    ungroup()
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

# Remove all-zero MAGs
abundance_matrix <- abundance_matrix[, colSums(abundance_matrix, na.rm = TRUE) > 0, drop = FALSE]

if (ncol(abundance_matrix) == 0) {
  stop("No non-zero MAG/features available for alpha diversity.")
}

# -----------------------------
# Calculate alpha diversity
# -----------------------------

observed <- rowSums(abundance_matrix > 0, na.rm = TRUE)
shannon <- vegan::diversity(abundance_matrix, index = "shannon")
simpson <- vegan::diversity(abundance_matrix, index = "simpson")
inverse_simpson <- vegan::diversity(abundance_matrix, index = "invsimpson")

alpha_table <- tibble(
  sample_id = rownames(abundance_matrix),
  Observed = observed,
  Shannon = shannon,
  Simpson = simpson,
  Inverse_Simpson = inverse_simpson
)

# Chao1 requires count-like data. For relative abundance demo data, this is only a workflow placeholder.
if (isTRUE(include_richness_indices)) {
  count_like_matrix <- round(abundance_matrix * 10000)
  
  chao1 <- tryCatch(
  {
    estimateR_result <- vegan::estimateR(count_like_matrix)
    as.numeric(estimateR_result["S.chao1", ])
  },
  error = function(e) {
    rep(NA_real_, nrow(abundance_matrix))
  }
)

  alpha_table <- alpha_table %>%
    mutate(Chao1 = chao1)
}

alpha_table <- alpha_table %>%
  left_join(design, by = "sample_id") %>%
  relocate(sample_id, group)

write_csv(
  alpha_table,
  file.path(output_dir, "alpha_diversity_indices.csv")
)

alpha_long <- alpha_table %>%
  pivot_longer(
    cols = -c(sample_id, group),
    names_to = "metric",
    values_to = "value"
  ) %>%
  mutate(
    metric = factor(
      metric,
      levels = c("Observed", "Chao1", "Shannon", "Simpson", "Inverse_Simpson")
    ),
    sample_id = factor(sample_id, levels = levels(design$sample_id)),
    group = factor(group, levels = levels(design$group))
  ) %>%
  filter(!is.na(metric))

wilcox_results <- run_pairwise_wilcox(alpha_long)

write_csv(
  wilcox_results,
  file.path(output_dir, "alpha_diversity_wilcox_tests.csv")
)

# -----------------------------
# Plot
# -----------------------------

alpha_diversity_plot <- ggplot(
  alpha_long,
  aes(x = group, y = value, fill = group)
) +
  geom_boxplot(
    width = 0.58,
    outlier.shape = NA,
    alpha = 0.72,
    color = "grey25",
    linewidth = 0.35
  ) +
  geom_jitter(
    aes(color = group),
    width = 0.12,
    size = 2.4,
    alpha = 0.85,
    show.legend = FALSE
  ) +
  facet_wrap(
    ~ metric,
    scales = "free_y",
    nrow = 1
  ) +
  labs(
    title = "MAG alpha diversity overview",
    subtitle = "Small demo datasets are useful for workflow testing but not for strong statistical interpretation.",
    x = "Group",
    y = "Alpha diversity index",
    fill = "Group"
  ) +
  theme_bw(base_size = 11) +
  theme(
    panel.grid.major.x = element_blank(),
    panel.grid.minor = element_blank(),
    axis.text.x = element_text(angle = 35, hjust = 1),
    strip.background = element_rect(fill = "grey92", color = "grey70"),
    strip.text = element_text(face = "bold"),
    legend.position = "none",
    plot.title = element_text(face = "bold", hjust = 0),
    plot.subtitle = element_text(size = 10, color = "grey35")
  )

# RStudio preview:
# If the plot does not appear automatically after source(),
# run this line manually in the Console:
#   print(alpha_diversity_plot)
if (interactive()) {
  print(alpha_diversity_plot)
}

save_plot_pdf_png(
  alpha_diversity_plot,
  basename = "alpha_diversity_optional",
  width = 10,
  height = 4.8,
  dpi = 300
)

message("Done.")
message("For RStudio preview, run: print(alpha_diversity_plot)")