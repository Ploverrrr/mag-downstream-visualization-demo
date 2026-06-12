#!/usr/bin/env Rscript

# Public-safe plot script: multi-module trait space
#
# This script only reads public-safe demo inputs from outputs/.
# It does not read private project paths or private source data.

suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(readr)
  library(tibble)
  library(grid)
})

# -----------------------------
# Paths
# -----------------------------

script_dir <- getwd()

input_plotting_file <- file.path(script_dir, "outputs", "demo_trait_space_plotting_table.csv")
input_loadings_file <- file.path(script_dir, "outputs", "demo_trait_space_loadings.csv")

outputs_dir <- file.path(script_dir, "outputs")
figures_dir <- file.path(script_dir, "figures")

dir.create(outputs_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(figures_dir, recursive = TRUE, showWarnings = FALSE)

plotting_public_file <- file.path(outputs_dir, "multi_module_trait_space_plotting_table_public_safe.csv")
loadings_public_file <- file.path(outputs_dir, "multi_module_trait_space_loadings_public_safe.csv")
explanation_file <- file.path(outputs_dir, "multi_module_trait_space_public_safe_explanation.txt")

# -----------------------------
# Helpers
# -----------------------------

check_file <- function(path) {
  if (!file.exists(path)) {
    stop("Input file not found: ", path)
  }
}

to_logical_safe <- function(x) {
  if (is.logical(x)) {
    return(replace(x, is.na(x), FALSE))
  }
  tolower(as.character(x)) %in% c("true", "t", "1", "yes", "y")
}

save_plot_pair <- function(plot_object, filename_base, width = 7.2, height = 5.6) {
  pdf_file <- file.path(figures_dir, paste0(filename_base, ".pdf"))
  png_file <- file.path(figures_dir, paste0(filename_base, ".png"))

  ggsave(
    filename = pdf_file,
    plot = plot_object,
    width = width,
    height = height,
    units = "in",
    device = "pdf"
  )

  ggsave(
    filename = png_file,
    plot = plot_object,
    width = width,
    height = height,
    units = "in",
    dpi = 300
  )
}

# -----------------------------
# Read public-safe demo data
# -----------------------------

check_file(input_plotting_file)
check_file(input_loadings_file)

plotting_data <- readr::read_csv(input_plotting_file, show_col_types = FALSE)
loadings_data <- readr::read_csv(input_loadings_file, show_col_types = FALSE)

required_plotting_cols <- c(
  "mag_id",
  "taxon_label",
  "functional_type",
  "Axis1",
  "Axis2",
  "group_mean_abundance",
  "contribution_score",
  "highlighted",
  "selected_representative",
  "label"
)

required_loading_cols <- c(
  "module",
  "module_label",
  "Axis1_loading",
  "Axis2_loading",
  "loading_strength"
)

missing_plotting_cols <- setdiff(required_plotting_cols, names(plotting_data))
missing_loading_cols <- setdiff(required_loading_cols, names(loadings_data))

if (length(missing_plotting_cols) > 0) {
  stop(
    "Missing required plotting columns: ",
    paste(missing_plotting_cols, collapse = ", ")
  )
}

if (length(missing_loading_cols) > 0) {
  stop(
    "Missing required loading columns: ",
    paste(missing_loading_cols, collapse = ", ")
  )
}

plotting_data <- plotting_data %>%
  mutate(
    highlighted = to_logical_safe(highlighted),
    selected_representative = to_logical_safe(selected_representative),
    label = ifelse(is.na(label) | label == "", NA_character_, label),
    functional_type = ifelse(
      is.na(functional_type) | functional_type == "",
      "Background",
      functional_type
    )
  )

if (!"module_group" %in% names(loadings_data)) {
  loadings_data <- loadings_data %>%
    mutate(module_group = module)
}

if (!"selected_for_arrows" %in% names(loadings_data)) {
  if ("selected_for_annotation" %in% names(loadings_data)) {
    loadings_data <- loadings_data %>%
      mutate(selected_for_arrows = to_logical_safe(selected_for_annotation))
  } else {
    loadings_data <- loadings_data %>%
      arrange(desc(loading_strength)) %>%
      mutate(selected_for_arrows = row_number() <= min(6, n()))
  }
}

loadings_data <- loadings_data %>%
  mutate(
    selected_for_arrows = to_logical_safe(selected_for_arrows),
    module_label = ifelse(
      is.na(module_label) | module_label == "",
      module,
      module_label
    )
  )

# Save normalized public-safe plotting tables.
readr::write_csv(plotting_data, plotting_public_file)
readr::write_csv(loadings_data, loadings_public_file)

# -----------------------------
# Shared plot settings
# -----------------------------

axis_limits <- range(
  c(plotting_data$Axis1, plotting_data$Axis2),
  na.rm = TRUE
)

axis_padding <- diff(axis_limits) * 0.08

x_limits <- range(plotting_data$Axis1, na.rm = TRUE)
y_limits <- range(plotting_data$Axis2, na.rm = TRUE)

x_limits <- x_limits + c(-1, 1) * diff(x_limits) * 0.12
y_limits <- y_limits + c(-1, 1) * diff(y_limits) * 0.12

arrow_scale <- 1.85

loadings_plot_data <- loadings_data %>%
  filter(selected_for_arrows) %>%
  mutate(
    x_start = 0,
    y_start = 0,
    x_end = Axis1_loading * arrow_scale,
    y_end = Axis2_loading * arrow_scale,
    label_x = Axis1_loading * arrow_scale * 1.12,
    label_y = Axis2_loading * arrow_scale * 1.12
  )

base_theme <- theme_classic(base_size = 11) +
  theme(
    legend.position = "right",
    axis.title = element_text(size = 11),
    axis.text = element_text(size = 9),
    plot.title = element_text(size = 12, face = "bold"),
    plot.subtitle = element_text(size = 9),
    legend.title = element_text(size = 9),
    legend.text = element_text(size = 8)
  )

# -----------------------------
# Diagnostic plot 1: all demo points
# -----------------------------

diagnostic_trait_space_all_points_plot <- ggplot(
  plotting_data,
  aes(x = Axis1, y = Axis2)
) +
  geom_point(
    aes(size = group_mean_abundance, color = functional_type),
    alpha = 0.72
  ) +
  scale_size_continuous(
    name = "Demo abundance",
    range = c(1.2, 5.2)
  ) +
  labs(
    title = "Diagnostic demo trait space",
    subtitle = "All points are generated from public-safe simulated coordinates.",
    x = "Demo trait axis 1",
    y = "Demo trait axis 2",
    color = "Functional type"
  ) +
  coord_cartesian(xlim = x_limits, ylim = y_limits) +
  base_theme

save_plot_pair(
  diagnostic_trait_space_all_points_plot,
  "diagnostic_trait_space_all_points",
  width = 7.2,
  height = 5.4
)

# -----------------------------
# Diagnostic plot 2: base style
# -----------------------------

diagnostic_trait_space_base_style_plot <- ggplot(
  plotting_data,
  aes(x = Axis1, y = Axis2)
) +
  geom_point(
    data = plotting_data %>% filter(!highlighted),
    aes(size = group_mean_abundance),
    alpha = 0.30
  ) +
  geom_point(
    data = plotting_data %>% filter(highlighted),
    aes(size = group_mean_abundance, color = functional_type),
    alpha = 0.88
  ) +
  geom_label(
    data = plotting_data %>% filter(selected_representative, !is.na(label)),
    aes(label = label),
    size = 2.6,
    label.size = 0,
    alpha = 0.88,
    label.padding = unit(0.12, "lines")
  ) +
  scale_size_continuous(
    name = "Demo abundance",
    range = c(1.1, 5.4)
  ) +
  labs(
    title = "Demo multi-module trait space",
    subtitle = "Highlighted points and labels are selected from public-safe demo ranks.",
    x = "Demo trait axis 1",
    y = "Demo trait axis 2",
    color = "Functional type"
  ) +
  coord_cartesian(xlim = x_limits, ylim = y_limits) +
  base_theme

save_plot_pair(
  diagnostic_trait_space_base_style_plot,
  "diagnostic_trait_space_base_style",
  width = 7.2,
  height = 5.4
)

# -----------------------------
# Diagnostic plot 3: reference-layout public-safe version
# -----------------------------

demo_diagnostic_trait_space_reference_layout_plot <- diagnostic_trait_space_base_style_plot +
  theme(
    panel.border = element_rect(fill = NA, linewidth = 0.35),
    legend.position = "right"
  ) +
  labs(
    title = "Public-safe trait-space diagnostic",
    subtitle = "Coordinate structure and values are simulated; labels are demo identifiers."
  )

save_plot_pair(
  demo_diagnostic_trait_space_reference_layout_plot,
  "demo_diagnostic_trait_space_reference_layout",
  width = 7.2,
  height = 5.4
)

# -----------------------------
# Main plot: clean with module legend
# -----------------------------

multi_module_trait_space_clean_with_module_legend_plot <- ggplot(
  plotting_data,
  aes(x = Axis1, y = Axis2)
) +
  geom_hline(yintercept = 0, linewidth = 0.25, alpha = 0.35) +
  geom_vline(xintercept = 0, linewidth = 0.25, alpha = 0.35) +
  geom_point(
    data = plotting_data %>% filter(!highlighted),
    aes(size = group_mean_abundance),
    alpha = 0.20
  ) +
  geom_point(
    data = plotting_data %>% filter(highlighted),
    aes(size = group_mean_abundance, color = functional_type),
    alpha = 0.90
  ) +
  scale_size_continuous(
    name = "Demo abundance",
    range = c(1.1, 5.6)
  ) +
  labs(
    title = "Multi-module trait space",
    subtitle = "Public-safe demo showing figure style and interpretation workflow.",
    x = "Demo trait axis 1",
    y = "Demo trait axis 2",
    color = "Functional type"
  ) +
  coord_cartesian(xlim = x_limits, ylim = y_limits) +
  base_theme

save_plot_pair(
  multi_module_trait_space_clean_with_module_legend_plot,
  "multi_module_trait_space_clean_with_module_legend",
  width = 7.4,
  height = 5.5
)

# -----------------------------
# Main plot with loading arrows
# -----------------------------

multi_module_trait_space_with_loadings_arrows_plot <- multi_module_trait_space_clean_with_module_legend_plot +
  geom_segment(
    data = loadings_plot_data,
    aes(
      x = x_start,
      y = y_start,
      xend = x_end,
      yend = y_end
    ),
    inherit.aes = FALSE,
    arrow = arrow(length = unit(0.14, "cm")),
    linewidth = 0.35,
    alpha = 0.55
  ) +
  geom_text(
    data = loadings_plot_data,
    aes(
      x = label_x,
      y = label_y,
      label = module_label
    ),
    inherit.aes = FALSE,
    size = 2.5,
    alpha = 0.88
  ) +
  labs(
    title = "Multi-module trait space with module arrows",
    subtitle = "Arrows are simulated demo loading directions."
  )

save_plot_pair(
  multi_module_trait_space_with_loadings_arrows_plot,
  "multi_module_trait_space_with_loadings_arrows",
  width = 7.6,
  height = 5.6
)

# -----------------------------
# Readability-fix arrow version
# -----------------------------

multi_module_trait_space_with_loadings_arrows_readability_fix_plot <-
  multi_module_trait_space_clean_with_module_legend_plot +
  geom_segment(
    data = loadings_plot_data,
    aes(
      x = x_start,
      y = y_start,
      xend = x_end,
      yend = y_end
    ),
    inherit.aes = FALSE,
    arrow = arrow(length = unit(0.13, "cm")),
    linewidth = 0.30,
    alpha = 0.42
  ) +
  geom_label(
    data = loadings_plot_data,
    aes(
      x = label_x,
      y = label_y,
      label = module_label
    ),
    inherit.aes = FALSE,
    size = 2.35,
    label.size = 0,
    alpha = 0.82,
    label.padding = unit(0.10, "lines")
  ) +
  labs(
    title = "Multi-module trait space with readable module arrows",
    subtitle = "Public-safe simulated coordinates and loading arrows."
  )

save_plot_pair(
  multi_module_trait_space_with_loadings_arrows_readability_fix_plot,
  "multi_module_trait_space_with_loadings_arrows_readability_fix",
  width = 7.6,
  height = 5.6
)

# -----------------------------
# Toned-down arrow version
# -----------------------------

multi_module_trait_space_with_loadings_arrows_toned_down_arrows_plot <-
  multi_module_trait_space_clean_with_module_legend_plot +
  geom_segment(
    data = loadings_plot_data,
    aes(
      x = x_start,
      y = y_start,
      xend = x_end,
      yend = y_end
    ),
    inherit.aes = FALSE,
    arrow = arrow(length = unit(0.11, "cm")),
    linewidth = 0.25,
    alpha = 0.28
  ) +
  geom_text(
    data = loadings_plot_data,
    aes(
      x = label_x,
      y = label_y,
      label = module_label
    ),
    inherit.aes = FALSE,
    size = 2.35,
    alpha = 0.72
  ) +
  labs(
    title = "Multi-module trait space with toned-down arrows",
    subtitle = "Arrow directions and point coordinates are fully simulated for demo use."
  )

save_plot_pair(
  multi_module_trait_space_with_loadings_arrows_toned_down_arrows_plot,
  "multi_module_trait_space_with_loadings_arrows_toned_down_arrows",
  width = 7.6,
  height = 5.6
)

# -----------------------------
# Explanation
# -----------------------------

explanation_text <- c(
  "Public-safe multi-module trait-space demo.",
  "",
  "This folder demonstrates the plotting workflow and figure style using generated demo data.",
  "The public plotting script reads only outputs/demo_trait_space_plotting_table.csv and outputs/demo_trait_space_loadings.csv.",
  "",
  "Privacy and safety notes:",
  "- MAG identifiers are replaced with demo IDs.",
  "- Taxon labels are replaced with toy labels.",
  "- Functional groups are replaced with generic demo categories.",
  "- Trait-space coordinates are fully simulated and do not reuse original PC1/PC2 values.",
  "- Loading arrows are fully simulated and do not reuse original loading directions.",
  "- Abundance and contribution values are regenerated as demo values.",
  "",
  "The figures should be interpreted as workflow/style demonstrations, not as scientific results."
)

writeLines(explanation_text, explanation_file)

message("Generated public-safe trait-space figures:")
message("  - ", file.path(figures_dir, "diagnostic_trait_space_all_points.pdf"))
message("  - ", file.path(figures_dir, "diagnostic_trait_space_base_style.pdf"))
message("  - ", file.path(figures_dir, "demo_diagnostic_trait_space_reference_layout.pdf"))
message("  - ", file.path(figures_dir, "multi_module_trait_space_clean_with_module_legend.pdf"))
message("  - ", file.path(figures_dir, "multi_module_trait_space_with_loadings_arrows.pdf"))
message("  - ", file.path(figures_dir, "multi_module_trait_space_with_loadings_arrows_readability_fix.pdf"))
message("  - ", file.path(figures_dir, "multi_module_trait_space_with_loadings_arrows_toned_down_arrows.pdf"))
message("Generated public-safe outputs:")
message("  - ", plotting_public_file)
message("  - ", loadings_public_file)
message("  - ", explanation_file)
message("Done.")
