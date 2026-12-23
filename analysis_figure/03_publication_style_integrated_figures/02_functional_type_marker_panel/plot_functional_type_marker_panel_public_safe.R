#!/usr/bin/env Rscript

# Public-safe functional-type marker panel
#
# RStudio usage:
#   source("plot_functional_type_marker_panel_public_safe.R")
#   print(main_plot)
#
# Command-line usage:
#   Rscript plot_functional_type_marker_panel_public_safe.R
#
# Inputs:
#   outputs/demo_functional_type_marker_summary.csv
#   outputs/demo_functional_type_classification_rule.csv
#   outputs/demo_marker_component_definitions.csv
#   outputs/demo_top_mag_marker_matrix.csv
#
# Main outputs:
#   figures/functional_type_marker_panel_main.pdf/png
#   figures/functional_type_classification_rule.pdf/png
#   figures/marker_component_definitions.pdf/png
#   figures/top_mag_marker_supplement.pdf/png
#
# Diagnostic output:
#   outputs/demo_diagnostic_functional_type_marker_panel_reference_layout.pdf/png

suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(grid)
})

# -----------------------------
# Paths
# -----------------------------

output_dir <- "outputs"
figure_dir <- "figures"

dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(figure_dir, recursive = TRUE, showWarnings = FALSE)

marker_summary_file <- file.path(output_dir, "demo_functional_type_marker_summary.csv")
classification_rule_file <- file.path(output_dir, "demo_functional_type_classification_rule.csv")
marker_definition_file <- file.path(output_dir, "demo_marker_component_definitions.csv")
top_matrix_file <- file.path(output_dir, "demo_top_mag_marker_matrix.csv")

required_files <- c(
  marker_summary_file,
  classification_rule_file,
  marker_definition_file,
  top_matrix_file
)

missing_files <- required_files[!file.exists(required_files)]

if (length(missing_files) > 0) {
  stop("Missing input files: ", paste(missing_files, collapse = ", "))
}

# -----------------------------
# Helper functions
# -----------------------------

wrap_text <- function(x, width = 30) {
  vapply(
    as.character(x),
    function(s) paste(strwrap(s, width = width), collapse = "\n"),
    character(1)
  )
}

as_bool <- function(x) {
  if (is.logical(x)) {
    return(replace(x, is.na(x), FALSE))
  }

  y <- tolower(as.character(x))
  y %in% c("true", "t", "1", "yes", "y")
}

save_pdf_png <- function(plot, basename, target_dir, width, height, dpi = 320) {
  ggsave(
    file.path(target_dir, paste0(basename, ".pdf")),
    plot,
    width = width,
    height = height,
    units = "in",
    device = "pdf"
  )

  ggsave(
    file.path(target_dir, paste0(basename, ".png")),
    plot,
    width = width,
    height = height,
    units = "in",
    dpi = dpi,
    bg = "white"
  )
}

ensure_name <- function(data, position, new_name) {
  if (!(new_name %in% names(data))) {
    names(data)[position] <- new_name
  }

  data
}

# -----------------------------
# Read public-safe demo tables
# -----------------------------

marker_summary <- read.csv(marker_summary_file, check.names = FALSE)
classification_rule <- read.csv(classification_rule_file, check.names = FALSE)
marker_definition <- read.csv(marker_definition_file, check.names = FALSE)
top_matrix <- read.csv(top_matrix_file, check.names = FALSE)

# Enforce public-safe column names by position.
# This avoids keeping any private-derived legacy field names in the plot script.
marker_summary <- ensure_name(marker_summary, 9, "demo_group_weighted_prevalence")
marker_summary <- ensure_name(marker_summary, 10, "overall_weighted_prevalence")

top_matrix <- ensure_name(top_matrix, 6, "demo_group_abundance")
top_matrix <- ensure_name(top_matrix, 7, "demo_composite_score")
top_matrix <- ensure_name(top_matrix, 8, "demo_contribution_index")

# -----------------------------
# Required-column checks
# -----------------------------

required_marker_summary_cols <- c(
  "internal_code",
  "functional_type",
  "marker",
  "marker_label",
  "module_group",
  "MAG_count",
  "MAG_total",
  "proportion",
  "demo_group_weighted_prevalence",
  "overall_weighted_prevalence",
  "source_column"
)

required_rule_cols <- c(
  "functional_type",
  "package_alpha",
  "package_beta",
  "rule",
  "package_components",
  "internal_code",
  "MAG_count"
)

required_definition_cols <- c(
  "marker_label",
  "module_group",
  "what_is_shown",
  "component_definition",
  "source_columns",
  "MAG_positive_count"
)

required_top_cols <- c(
  "MAG_ID",
  "MAG_taxon",
  "taxon",
  "internal_code",
  "functional_type",
  "demo_group_abundance",
  "demo_composite_score",
  "demo_contribution_index"
)

missing_marker_summary_cols <- setdiff(required_marker_summary_cols, names(marker_summary))
missing_rule_cols <- setdiff(required_rule_cols, names(classification_rule))
missing_definition_cols <- setdiff(required_definition_cols, names(marker_definition))
missing_top_cols <- setdiff(required_top_cols, names(top_matrix))

if (length(missing_marker_summary_cols) > 0) {
  stop("Missing columns in marker summary: ", paste(missing_marker_summary_cols, collapse = ", "))
}

if (length(missing_rule_cols) > 0) {
  stop("Missing columns in classification rule: ", paste(missing_rule_cols, collapse = ", "))
}

if (length(missing_definition_cols) > 0) {
  stop("Missing columns in marker definition: ", paste(missing_definition_cols, collapse = ", "))
}

if (length(missing_top_cols) > 0) {
  stop("Missing columns in top MAG matrix: ", paste(missing_top_cols, collapse = ", "))
}

# -----------------------------
# Public-safe order and palettes
# -----------------------------

type_order <- c(
  "Functional type C",
  "Functional type B",
  "Functional type A",
  "Background"
)

type_palette <- c(
  "Functional type C" = "#C9653E",
  "Functional type B" = "#6E69A6",
  "Functional type A" = "#5E82AD",
  "Background" = "#B8B8B8"
)

module_order <- unique(marker_summary$module_group)

module_palette <- c(
  "Module group A" = "#4C9A8A",
  "Module group B" = "#6A8C3A",
  "Module group C" = "#6E69A6",
  "Module group D" = "#5C5C5C",
  "Module group E" = "#8B8B8B"
)

unexpected_modules <- setdiff(unique(marker_summary$module_group), names(module_palette))

if (length(unexpected_modules) > 0) {
  extra_cols <- rep("#8B8B8B", length(unexpected_modules))
  names(extra_cols) <- unexpected_modules
  module_palette <- c(module_palette, extra_cols)
}

marker_levels <- marker_summary %>%
  distinct(marker, marker_label, module_group) %>%
  arrange(match(module_group, module_order), marker_label) %>%
  pull(marker_label)

marker_summary$functional_type <- factor(
  marker_summary$functional_type,
  levels = rev(type_order)
)

marker_summary$module_group <- factor(
  marker_summary$module_group,
  levels = module_order
)

marker_summary$marker_label <- factor(
  marker_summary$marker_label,
  levels = marker_levels
)

# Save public-safe copies used by plotting.
write.csv(
  marker_summary,
  file.path(output_dir, "functional_type_marker_summary_public_safe.csv"),
  row.names = FALSE,
  fileEncoding = "UTF-8"
)

write.csv(
  classification_rule,
  file.path(output_dir, "functional_type_classification_rule_public_safe.csv"),
  row.names = FALSE,
  fileEncoding = "UTF-8"
)

write.csv(
  marker_definition,
  file.path(output_dir, "marker_component_definitions_public_safe.csv"),
  row.names = FALSE,
  fileEncoding = "UTF-8"
)

write.csv(
  top_matrix,
  file.path(output_dir, "top_mag_marker_matrix_public_safe.csv"),
  row.names = FALSE,
  fileEncoding = "UTF-8"
)

# -----------------------------
# Main marker-support plot
# -----------------------------

main_plot <- ggplot(
  marker_summary,
  aes(x = marker_label, y = functional_type)
) +
  geom_tile(
    fill = "grey97",
    color = "white",
    linewidth = 0.45
  ) +
  geom_point(
    aes(
      fill = proportion,
      size = demo_group_weighted_prevalence
    ),
    shape = 21,
    color = "grey30",
    stroke = 0.18,
    alpha = 0.95
  ) +
  facet_grid(
    . ~ module_group,
    labeller = labeller(module_group = function(x) sub("Module group ", "Group ", x)),
    scales = "free_x",
    space = "free_x"
  ) +
  scale_fill_gradient(
    low = "#F7F7F7",
    high = "#3D6FA6",
    limits = c(0, 1),
    name = "MAG proportion"
  ) +
  scale_size_continuous(
    range = c(1.5, 6.2),
    limits = c(0, 1),
    breaks = c(0.25, 0.5, 0.75, 1),
    name = "Demo-group\nweighted prevalence"
  ) +
  labs(
    title = "Marker evidence supporting MAG functional types",
    x = NULL,
    y = NULL,
    caption = "Rows are public-safe functional types; columns are generic marker groups. Values are regenerated demo values for workflow demonstration."
  ) +
  theme_classic(base_size = 9.2) +
  theme(
    plot.title = element_text(face = "bold", size = 10.2, hjust = 0),
    axis.text.x = element_text(size = 6.7, color = "grey20", angle = 42, hjust = 1),
    axis.text.y = element_text(size = 8.3, color = "grey20"),
    strip.background = element_rect(fill = "grey94", color = NA),
    strip.text.x = element_text(size = 6.8, color = "grey20", face = "bold"),
    legend.title = element_text(size = 7.4),
    legend.text = element_text(size = 6.9),
    legend.key.height = unit(0.32, "cm"),
    legend.key.width = unit(0.32, "cm"),
    plot.caption = element_text(size = 6.2, color = "grey35", hjust = 0),
    plot.margin = margin(6, 8, 6, 6)
  )

# -----------------------------
# Classification rule table plot
# -----------------------------

classification_rule$functional_type <- factor(
  classification_rule$functional_type,
  levels = type_order
)

rule_plot_table <- classification_rule %>%
  transmute(
    functional_type,
    `package alpha` = package_alpha,
    `package beta` = package_beta,
    `rule` = rule,
    `n MAG` = as.character(MAG_count)
  ) %>%
  pivot_longer(
    -functional_type,
    names_to = "field",
    values_to = "text"
  )

rule_plot_table$functional_type <- factor(
  rule_plot_table$functional_type,
  levels = rev(type_order)
)

rule_plot_table$field <- factor(
  rule_plot_table$field,
  levels = c("package alpha", "package beta", "rule", "n MAG")
)

rule_plot_table$text_wrapped <- ifelse(
  rule_plot_table$field == "rule",
  wrap_text(rule_plot_table$text, width = 31),
  rule_plot_table$text
)

rule_plot <- ggplot(
  rule_plot_table,
  aes(x = field, y = functional_type)
) +
  geom_tile(
    fill = "grey98",
    color = "white",
    linewidth = 0.55
  ) +
  geom_tile(
    data = rule_plot_table %>% filter(field == "rule"),
    aes(fill = functional_type),
    color = "white",
    linewidth = 0.55,
    alpha = 0.16
  ) +
  geom_text(
    aes(label = text_wrapped),
    size = 2.75,
    color = "grey18",
    lineheight = 0.92
  ) +
  scale_fill_manual(
    values = type_palette,
    guide = "none"
  ) +
  labs(
    title = "Functional type definitions",
    subtitle = "Classification is based on two public-safe marker packages.",
    x = NULL,
    y = NULL,
    caption = "Package alpha and package beta are generic placeholders used for public workflow demonstration."
  ) +
  theme_classic(base_size = 9) +
  theme(
    plot.title = element_text(face = "bold", size = 10.5, hjust = 0),
    plot.subtitle = element_text(size = 7.6, color = "grey30", hjust = 0),
    axis.text.x = element_text(face = "bold", size = 7.4, color = "grey20"),
    axis.text.y = element_text(face = "bold", size = 8.0, color = "grey20"),
    axis.line = element_blank(),
    axis.ticks = element_blank(),
    plot.caption = element_text(size = 6.5, color = "grey35", hjust = 0),
    plot.margin = margin(7, 9, 7, 7)
  )

# -----------------------------
# Marker definition table plot
# -----------------------------

definition_plot_table <- marker_definition %>%
  transmute(
    marker = marker_label,
    module = module_group,
    `shown as` = what_is_shown,
    `component definition` = component_definition,
    `n MAG` = as.character(MAG_positive_count)
  ) %>%
  pivot_longer(
    cols = c("shown as", "component definition", "n MAG"),
    names_to = "field",
    values_to = "text"
  )

definition_plot_table$marker <- factor(
  definition_plot_table$marker,
  levels = rev(marker_levels)
)

definition_plot_table$field <- factor(
  definition_plot_table$field,
  levels = c("shown as", "component definition", "n MAG")
)

definition_plot_table$text_wrapped <- ifelse(
  definition_plot_table$field == "component definition",
  wrap_text(definition_plot_table$text, 45),
  wrap_text(definition_plot_table$text, 24)
)

definition_plot <- ggplot(
  definition_plot_table,
  aes(x = field, y = marker)
) +
  geom_tile(
    fill = "grey98",
    color = "white",
    linewidth = 0.45
  ) +
  geom_text(
    aes(label = text_wrapped),
    size = 2.35,
    color = "grey18",
    lineheight = 0.9
  ) +
  labs(
    title = "Marker definitions used in the heatmap",
    subtitle = "This table defines public-safe marker columns used in the marker-support plot.",
    x = NULL,
    y = NULL,
    caption = "All marker names and component definitions are generic placeholders for public workflow demonstration."
  ) +
  theme_classic(base_size = 8.6) +
  theme(
    plot.title = element_text(face = "bold", size = 10.2, hjust = 0),
    plot.subtitle = element_text(size = 7.4, color = "grey30", hjust = 0),
    axis.text.x = element_text(face = "bold", size = 7.2, color = "grey20"),
    axis.text.y = element_text(face = "bold", size = 7.2, color = "grey20"),
    axis.line = element_blank(),
    axis.ticks = element_blank(),
    plot.caption = element_text(size = 6.2, color = "grey35", hjust = 0),
    plot.margin = margin(7, 9, 7, 7)
  )

# -----------------------------
# Top-MAG supplement plot
# -----------------------------

marker_cols <- grep("^marker_[0-9]+$", names(top_matrix), value = TRUE)

if (length(marker_cols) == 0) {
  stop("No marker columns found in top MAG matrix.")
}

marker_lookup <- marker_summary %>%
  distinct(marker, marker_label, module_group)

top_matrix <- top_matrix %>%
  arrange(desc(demo_contribution_index), desc(demo_group_abundance)) %>%
  head(20)

top_matrix$MAG_taxon <- factor(
  top_matrix$MAG_taxon,
  levels = rev(top_matrix$MAG_taxon)
)

top_long <- tidyr::pivot_longer(
  top_matrix,
  cols = all_of(marker_cols),
  names_to = "marker",
  values_to = "present"
) %>%
  left_join(
    marker_lookup,
    by = "marker"
  )

top_long$MAG_taxon <- factor(
  top_long$MAG_taxon,
  levels = levels(top_matrix$MAG_taxon)
)

top_long$module_group <- factor(
  top_long$module_group,
  levels = module_order
)

top_long$marker_label <- factor(
  top_long$marker_label,
  levels = marker_levels
)

top_long$present <- factor(
  as_bool(top_long$present),
  levels = c(FALSE, TRUE)
)

top_plot <- ggplot(
  top_long,
  aes(x = marker_label, y = MAG_taxon)
) +
  geom_tile(
    aes(fill = present),
    color = "white",
    linewidth = 0.28
  ) +
  facet_grid(
    . ~ module_group,
    labeller = labeller(module_group = function(x) sub("Module group ", "Group ", x)),
    scales = "free_x",
    space = "free_x"
  ) +
  scale_fill_manual(
    values = c("FALSE" = "#F1F1F1", "TRUE" = "#222222"),
    labels = c("Absent", "Present"),
    name = "Marker"
  ) +
  labs(
    title = "Marker presence in selected demo MAGs",
    x = NULL,
    y = NULL,
    caption = "Demo MAGs are ranked by regenerated group abundance × demo composite score."
  ) +
  theme_classic(base_size = 8.4) +
  theme(
    plot.title = element_text(face = "bold", size = 9.6, hjust = 0),
    axis.text.x = element_text(size = 6.3, color = "grey20", angle = 42, hjust = 1),
    axis.text.y = element_text(size = 6.6, color = "grey20"),
    strip.background = element_rect(fill = "grey94", color = NA),
    strip.text.x = element_text(size = 6.4, color = "grey20", face = "bold"),
    legend.title = element_text(size = 7.2),
    legend.text = element_text(size = 6.8),
    plot.caption = element_text(size = 5.9, color = "grey35", hjust = 0),
    plot.margin = margin(6, 8, 6, 6)
  )

# -----------------------------
# Reference-layout diagnostic figure
# -----------------------------

save_reference_layout_diagnostic_plot <- function(file_path, device = c("pdf", "png")) {
  device <- match.arg(device)

  if (device == "pdf") {
    pdf(file_path, width = 12, height = 8.5)
  } else {
    png(file_path, width = 12, height = 8.5, units = "in", res = 320, bg = "white")
  }

  old_par <- par(no.readonly = TRUE)

  on.exit({
    par(old_par)
    dev.off()
  })

  par(
    mfrow = c(2, 2),
    mar = c(4.7, 4.8, 3.2, 1.5),
    family = "sans"
  )

  # Panel 1: functional type MAG counts
  type_counts <- classification_rule %>%
    arrange(match(functional_type, type_order))

  bar_cols <- type_palette[as.character(type_counts$functional_type)]
  bar_cols[is.na(bar_cols)] <- "#B8B8B8"

  barplot(
    height = type_counts$MAG_count,
    names.arg = type_counts$functional_type,
    col = bar_cols,
    border = NA,
    las = 2,
    ylab = "MAG count",
    main = "Functional type size check",
    cex.main = 1.20,
    cex.lab = 1.00,
    cex.axis = 0.90,
    cex.names = 0.75
  )

  # Panel 2: marker prevalence distribution
  hist(
    marker_summary$proportion,
    breaks = seq(0, 1, by = 0.1),
    col = "grey72",
    border = "white",
    xlab = "MAG proportion",
    ylab = "Marker × type count",
    main = "Marker prevalence distribution",
    cex.main = 1.20,
    cex.lab = 1.00,
    cex.axis = 0.90
  )

  # Panel 3: marker summary heatmap proxy
  heat_df <- marker_summary %>%
    mutate(
      type_id = as.numeric(functional_type),
      marker_id = as.numeric(marker_label)
    )

  plot(
    heat_df$marker_id,
    heat_df$type_id,
    pch = 21,
    bg = gray(1 - heat_df$proportion * 0.75),
    col = "grey35",
    cex = 0.7 + heat_df$demo_group_weighted_prevalence * 1.8,
    xaxt = "n",
    yaxt = "n",
    xlab = "Marker",
    ylab = "Functional type",
    main = "Main panel data check",
    cex.main = 1.20,
    cex.lab = 1.00
  )

  axis(
    1,
    at = seq_along(levels(marker_summary$marker_label)),
    labels = levels(marker_summary$marker_label),
    las = 2,
    cex.axis = 0.65
  )

  axis(
    2,
    at = seq_along(levels(marker_summary$functional_type)),
    labels = levels(marker_summary$functional_type),
    las = 2,
    cex.axis = 0.70
  )

  box()

  # Panel 4: top demo MAG contribution check
  top_ranked <- top_matrix %>%
    arrange(desc(demo_contribution_index), desc(demo_group_abundance)) %>%
    head(20)

  barplot(
    height = rev(top_ranked$demo_contribution_index),
    names.arg = rev(top_ranked$MAG_ID),
    horiz = TRUE,
    col = "#5E82AD",
    border = NA,
    xlab = "Demo contribution index",
    main = "Selected demo MAG ranking check",
    cex.main = 1.20,
    cex.lab = 1.00,
    cex.axis = 0.85,
    cex.names = 0.65,
    las = 1
  )
}

# -----------------------------
# Save figures
# -----------------------------

save_pdf_png(
  main_plot,
  basename = "functional_type_marker_panel_main",
  target_dir = figure_dir,
  width = 7.25,
  height = 3.45
)

save_pdf_png(
  top_plot,
  basename = "top_mag_marker_supplement",
  target_dir = figure_dir,
  width = 7.25,
  height = 5.75
)

save_reference_layout_diagnostic_plot(
  file.path(output_dir, "demo_diagnostic_functional_type_marker_panel_reference_layout.pdf"),
  device = "pdf"
)

save_reference_layout_diagnostic_plot(
  file.path(output_dir, "demo_diagnostic_functional_type_marker_panel_reference_layout.png"),
  device = "png"
)

# -----------------------------
# Public-safe explanation
# -----------------------------

explanation <- c(
  "public-safe functional-type marker panel explanation",
  "====================================================",
  "",
  "1. Purpose",
  "- This figure demonstrates a publication-style marker-support panel for MAG functional types.",
  "- It uses public-safe functional type names, generic marker labels, generic module groups, and regenerated demo values.",
  "",
  "2. Main visual layers",
  "- The main panel summarizes marker prevalence across functional types.",
  "- Point fill represents MAG proportion.",
  "- Point size represents demo-group weighted prevalence.",
  "- The classification-rule figure documents how the public-safe functional types are defined.",
  "- The marker-definition figure documents what each public-safe marker column means.",
  "- The top-MAG supplement shows marker presence/absence in selected demo MAGs.",
  "",
  "3. Public-safe boundaries",
  "- No original MAG IDs, private sample groups, contaminant names, gene names, or project-specific mechanism claims are retained.",
  "- Marker labels are generic placeholders.",
  "- Values are regenerated demo values for workflow demonstration.",
  "",
  "4. Interpretation boundary",
  "- These outputs demonstrate figure design and reproducible plotting workflow.",
  "- The demo values should not be interpreted as biological or environmental results."
)

writeLines(
  explanation,
  file.path(output_dir, "functional_type_marker_panel_public_safe_explanation.txt")
)

if (interactive()) {
  print(main_plot)
}

message("Done.")
message("Main RStudio preview: print(main_plot)")
message("Auxiliary preview:")
message("  print(top_plot)")
message("Reference-layout demo diagnostic written to: outputs/demo_diagnostic_functional_type_marker_panel_reference_layout.pdf/png")
