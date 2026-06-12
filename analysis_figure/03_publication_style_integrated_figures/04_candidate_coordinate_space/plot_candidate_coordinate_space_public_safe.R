#!/usr/bin/env Rscript

# Public-safe candidate coordinate space figure
#
# RStudio usage:
#   source("plot_candidate_coordinate_space_public_safe.R")
#   print(candidate_coordinate_main_plot)
#   print(candidate_coordinate_labelled_plot)
#
# Command-line usage:
#   Rscript plot_candidate_coordinate_space_public_safe.R
#
# Inputs:
#   outputs/demo_candidate_coordinate_scores.csv
#   outputs/demo_candidate_coordinate_loadings.csv
#   outputs/demo_candidate_coordinate_diagnostics.csv
#
# Main outputs:
#   figures/candidate_coordinate_space_main.pdf/png
#   figures/candidate_coordinate_space_labelled.pdf/png
#
# Diagnostic outputs:
#   outputs/demo_diagnostic_candidate_coordinate_space_reference_layout.pdf/png
#   outputs/candidate_coordinate_space_plot_data_public_safe.csv
#   outputs/candidate_coordinate_space_loadings_public_safe.csv
#   outputs/candidate_coordinate_space_public_safe_explanation.txt

suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(grid)
  library(scales)
})

# -----------------------------
# Paths
# -----------------------------

output_dir <- "outputs"
figure_dir <- "figures"

dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(figure_dir, recursive = TRUE, showWarnings = FALSE)

score_file <- file.path(output_dir, "demo_candidate_coordinate_scores.csv")
loading_file <- file.path(output_dir, "demo_candidate_coordinate_loadings.csv")
diagnostic_file <- file.path(output_dir, "demo_candidate_coordinate_diagnostics.csv")

required_files <- c(score_file, loading_file, diagnostic_file)
missing_files <- required_files[!file.exists(required_files)]

if (length(missing_files) > 0) {
  stop("Missing input files: ", paste(missing_files, collapse = ", "))
}

# -----------------------------
# Helper functions
# -----------------------------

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

# -----------------------------
# Read public-safe demo data
# -----------------------------

candidate_data <- read.csv(score_file, check.names = FALSE)
loading_data <- read.csv(loading_file, check.names = FALSE)
diagnostic_data <- read.csv(diagnostic_file, check.names = FALSE)

required_score_cols <- c(
  "mag_id",
  "taxon_label",
  "candidate_type",
  "coordinate_axis_1",
  "coordinate_axis_2",
  "demo_group_abundance",
  "demo_contribution_index",
  "highlighted",
  "selected_representative",
  "label"
)

required_loading_cols <- c(
  "module",
  "module_label",
  "coordinate_axis_1_loading",
  "coordinate_axis_2_loading",
  "loading_strength",
  "selected_for_annotation"
)

missing_score_cols <- setdiff(required_score_cols, names(candidate_data))
missing_loading_cols <- setdiff(required_loading_cols, names(loading_data))

if (length(missing_score_cols) > 0) {
  stop("Missing columns in candidate score table: ", paste(missing_score_cols, collapse = ", "))
}

if (length(missing_loading_cols) > 0) {
  stop("Missing columns in candidate loading table: ", paste(missing_loading_cols, collapse = ", "))
}

candidate_data$highlighted <- as_bool(candidate_data$highlighted)
candidate_data$selected_representative <- as_bool(candidate_data$selected_representative)
loading_data$selected_for_annotation <- as_bool(loading_data$selected_for_annotation)

candidate_data$label <- ifelse(
  is.na(candidate_data$label) | candidate_data$label == "" | candidate_data$label == "NA",
  NA_character_,
  candidate_data$label
)

# -----------------------------
# Public-safe order and palette
# -----------------------------

candidate_type_order <- c(
  "Candidate type C",
  "Candidate type B",
  "Candidate type A",
  "Background"
)

present_types <- unique(candidate_data$candidate_type)

candidate_type_levels <- c(
  candidate_type_order[candidate_type_order %in% present_types],
  setdiff(present_types, candidate_type_order)
)

candidate_data$candidate_type <- factor(
  candidate_data$candidate_type,
  levels = candidate_type_levels
)

candidate_palette <- c(
  "Candidate type A" = "#5E82AD",
  "Candidate type B" = "#C9653E",
  "Candidate type C" = "#6E69A6",
  "Background" = "#B8B8B8"
)

unexpected_types <- setdiff(unique(as.character(candidate_data$candidate_type)), names(candidate_palette))

if (length(unexpected_types) > 0) {
  extra_cols <- rep("#7A7A7A", length(unexpected_types))
  names(extra_cols) <- unexpected_types
  candidate_palette <- c(candidate_palette, extra_cols)
}

module_palette <- c(
  "Module A" = "#4C9A8A",
  "Module B" = "#6A8C3A",
  "Module C" = "#6E69A6",
  "Module D" = "#8A7A3D",
  "Module E" = "#5C5C5C"
)

unexpected_modules <- setdiff(unique(loading_data$module), names(module_palette))

if (length(unexpected_modules) > 0) {
  extra_cols <- rep("#8B8B8B", length(unexpected_modules))
  names(extra_cols) <- unexpected_modules
  module_palette <- c(module_palette, extra_cols)
}

# -----------------------------
# Derived plotting fields
# -----------------------------

candidate_data <- candidate_data %>%
  mutate(
    point_size_sqrt = sqrt(pmax(demo_group_abundance, 0)),
    label_text = ifelse(
      selected_representative,
      paste0(mag_id, " | ", taxon_label),
      NA_character_
    )
  )

has_input_label <- !is.na(candidate_data$label) & candidate_data$label != ""

candidate_data$label_text[has_input_label & candidate_data$selected_representative] <- candidate_data$label[
  has_input_label & candidate_data$selected_representative
]

background_data <- candidate_data %>%
  filter(!highlighted)

highlight_data <- candidate_data %>%
  filter(highlighted)

label_data <- candidate_data %>%
  filter(selected_representative & !is.na(label_text))

loading_arrow <- loading_data %>%
  filter(selected_for_annotation) %>%
  arrange(desc(loading_strength))

arrow_scale <- 2.6

loading_arrow <- loading_arrow %>%
  mutate(
    arrow_x = coordinate_axis_1_loading * arrow_scale,
    arrow_y = coordinate_axis_2_loading * arrow_scale,
    label_x = arrow_x * 1.13,
    label_y = arrow_y * 1.13
  )

# Axis limits
axis1_range <- range(candidate_data$coordinate_axis_1, na.rm = TRUE)
axis2_range <- range(candidate_data$coordinate_axis_2, na.rm = TRUE)

axis1_pad <- diff(axis1_range) * 0.12
axis2_pad <- diff(axis2_range) * 0.12

x_limits <- c(axis1_range[1] - axis1_pad, axis1_range[2] + axis1_pad)
y_limits <- c(axis2_range[1] - axis2_pad, axis2_range[2] + axis2_pad)

positive_abundance <- candidate_data$demo_group_abundance[candidate_data$demo_group_abundance > 0]

if (length(positive_abundance) >= 3) {
  size_breaks_raw <- as.numeric(quantile(
    positive_abundance,
    probs = c(0.25, 0.50, 0.75),
    na.rm = TRUE
  ))
} else {
  size_breaks_raw <- pretty(candidate_data$demo_group_abundance, n = 3)
  size_breaks_raw <- size_breaks_raw[size_breaks_raw > 0]
}

size_breaks_raw <- unique(round(size_breaks_raw, 3))
size_breaks <- sqrt(size_breaks_raw)

# Save public-safe plotting tables.
write.csv(
  candidate_data,
  file.path(output_dir, "candidate_coordinate_space_plot_data_public_safe.csv"),
  row.names = FALSE,
  fileEncoding = "UTF-8"
)

write.csv(
  loading_data,
  file.path(output_dir, "candidate_coordinate_space_loadings_public_safe.csv"),
  row.names = FALSE,
  fileEncoding = "UTF-8"
)

# -----------------------------
# Theme
# -----------------------------

base_theme <- theme_classic(base_size = 10) +
  theme(
    plot.title = element_text(face = "bold", size = 10.4, hjust = 0),
    plot.subtitle = element_text(size = 7.6, color = "grey35", hjust = 0),
    axis.title = element_text(size = 9.2),
    axis.text = element_text(size = 8.1, color = "grey20"),
    legend.title = element_text(size = 7.6),
    legend.text = element_text(size = 7.1),
    legend.key.height = unit(0.30, "cm"),
    legend.key.width = unit(0.30, "cm"),
    panel.grid.major = element_line(color = "grey90", linewidth = 0.25),
    panel.grid.minor = element_blank(),
    plot.caption = element_text(size = 6.1, color = "grey35", hjust = 0),
    plot.margin = margin(6, 8, 6, 6)
  )

# -----------------------------
# Main candidate coordinate plot
# -----------------------------

candidate_coordinate_main_plot <- ggplot() +
  geom_hline(
    yintercept = 0,
    color = "grey72",
    linewidth = 0.32
  ) +
  geom_vline(
    xintercept = 0,
    color = "grey72",
    linewidth = 0.32
  ) +

  # All demo MAGs as background
  geom_point(
    data = background_data,
    aes(
      x = coordinate_axis_1,
      y = coordinate_axis_2,
      size = point_size_sqrt
    ),
    shape = 21,
    fill = "#D0D0D0",
    color = "white",
    stroke = 0,
    alpha = 0.42
  ) +

  # Highlighted candidate MAGs
  geom_point(
    data = highlight_data,
    aes(
      x = coordinate_axis_1,
      y = coordinate_axis_2,
      fill = candidate_type,
      size = point_size_sqrt
    ),
    shape = 21,
    color = "grey20",
    stroke = 0.30,
    alpha = 0.90
  ) +

  scale_fill_manual(
    values = candidate_palette,
    drop = FALSE,
    name = "Candidate type"
  ) +
  scale_size_continuous(
    range = c(0.8, 4.4),
    breaks = size_breaks,
    labels = size_breaks_raw,
    name = "Demo mean abundance"
  ) +
  guides(
    fill = guide_legend(
      override.aes = list(size = 2.8, alpha = 0.95),
      order = 1
    ),
    size = guide_legend(order = 2)
  ) +
  labs(
    title = "Candidate coordinate space",
    subtitle = "Grey points: all demo MAGs; colored points: highlighted candidate MAGs",
    x = "Candidate coordinate axis 1",
    y = "Candidate coordinate axis 2",
    caption = "Coordinates and values are regenerated public-safe demo values. This figure demonstrates candidate positioning and selection."
  ) +
  coord_cartesian(
    xlim = x_limits,
    ylim = y_limits,
    clip = "off"
  ) +
  base_theme

# -----------------------------
# Labelled version
# -----------------------------

candidate_coordinate_labelled_plot <- candidate_coordinate_main_plot

if (requireNamespace("ggrepel", quietly = TRUE)) {
  candidate_coordinate_labelled_plot <- candidate_coordinate_labelled_plot +
    ggrepel::geom_label_repel(
      data = label_data,
      aes(
        x = coordinate_axis_1,
        y = coordinate_axis_2,
        label = label_text
      ),
      size = 1.95,
      linewidth = 0.13,
      label.padding = unit(0.08, "lines"),
      fill = alpha("white", 0.86),
      color = "grey15",
      segment.color = "grey50",
      segment.size = 0.22,
      min.segment.length = 0,
      seed = 60604,
      max.overlaps = Inf,
      show.legend = FALSE
    )
} else {
  candidate_coordinate_labelled_plot <- candidate_coordinate_labelled_plot +
    geom_label(
      data = label_data,
      aes(
        x = coordinate_axis_1,
        y = coordinate_axis_2,
        label = label_text
      ),
      size = 1.95,
      linewidth = 0.13,
      label.padding = unit(0.08, "lines"),
      fill = alpha("white", 0.86),
      color = "grey15",
      show.legend = FALSE
    )
}

# -----------------------------
# Loading-arrow version
# -----------------------------

candidate_coordinate_with_loadings_plot <- candidate_coordinate_labelled_plot

if (nrow(loading_arrow) > 0) {
  candidate_coordinate_with_loadings_plot <- candidate_coordinate_with_loadings_plot +
    geom_segment(
      data = loading_arrow,
      aes(
        x = 0,
        y = 0,
        xend = arrow_x,
        yend = arrow_y,
        color = module
      ),
      inherit.aes = FALSE,
      arrow = arrow(length = unit(0.075, "in"), type = "closed"),
      linewidth = 0.36,
      alpha = 0.76
    ) +
    geom_label(
      data = loading_arrow,
      aes(
        x = label_x,
        y = label_y,
        label = module_label,
        color = module
      ),
      inherit.aes = FALSE,
      fill = alpha("white", 0.70),
      label.size = 0,
      label.padding = unit(0.08, "lines"),
      size = 2.25,
      lineheight = 0.9,
      show.legend = FALSE
    ) +
    scale_color_manual(values = module_palette, name = "Demo module")
}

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

  type_counts <- candidate_data %>%
    count(candidate_type, name = "MAG_count") %>%
    arrange(match(candidate_type, candidate_type_levels))

  type_cols <- candidate_palette[as.character(type_counts$candidate_type)]
  type_cols[is.na(type_cols)] <- "#B8B8B8"

  # Panel 1: candidate type size check
  barplot(
    height = type_counts$MAG_count,
    names.arg = as.character(type_counts$candidate_type),
    col = type_cols,
    border = NA,
    las = 2,
    ylab = "MAG count",
    main = "Candidate type size check",
    cex.main = 1.20,
    cex.lab = 1.00,
    cex.axis = 0.90,
    cex.names = 0.75
  )

  # Panel 2: coordinate-space check
  point_cols <- ifelse(
    candidate_data$highlighted,
    candidate_palette[as.character(candidate_data$candidate_type)],
    "#B8B8B8"
  )
  point_cols[is.na(point_cols)] <- "#B8B8B8"

  point_cols <- ifelse(
    candidate_data$highlighted,
    adjustcolor(point_cols, alpha.f = 0.78),
    adjustcolor(point_cols, alpha.f = 0.36)
  )

  point_cex <- scales::rescale(
    candidate_data$demo_group_abundance,
    to = c(0.45, 1.35),
    from = range(candidate_data$demo_group_abundance, na.rm = TRUE)
  )

  plot(
    candidate_data$coordinate_axis_1,
    candidate_data$coordinate_axis_2,
    pch = 16,
    col = point_cols,
    cex = point_cex,
    xlab = "Candidate coordinate axis 1",
    ylab = "Candidate coordinate axis 2",
    main = "Background and candidate check",
    cex.main = 1.20,
    cex.lab = 1.00,
    cex.axis = 0.90
  )
  abline(h = 0, v = 0, col = "grey72", lwd = 1)

  # Panel 3: contribution dominance check
  ranked <- candidate_data %>%
    arrange(desc(demo_contribution_index)) %>%
    mutate(rank_id = row_number())

  rank_cols <- rep("grey55", nrow(ranked))
  rank_cols[ranked$highlighted] <- "#C9653E"

  plot(
    ranked$rank_id,
    ranked$demo_contribution_index,
    type = "h",
    lwd = 2.1,
    col = rank_cols,
    xlab = "MAG rank by demo contribution",
    ylab = "Demo contribution index",
    main = "Contribution dominance check",
    cex.main = 1.20,
    cex.lab = 1.00,
    cex.axis = 0.90
  )

  points(
    ranked$rank_id[ranked$selected_representative],
    ranked$demo_contribution_index[ranked$selected_representative],
    pch = 16,
    col = "#C9653E",
    cex = 0.8
  )

  # Panel 4: loading direction check
  plot(
    0,
    0,
    type = "n",
    xlim = range(c(0, loading_arrow$arrow_x), na.rm = TRUE) * 1.25,
    ylim = range(c(0, loading_arrow$arrow_y), na.rm = TRUE) * 1.25,
    xlab = "Axis 1 loading",
    ylab = "Axis 2 loading",
    main = "Selected loading direction check",
    cex.main = 1.20,
    cex.lab = 1.00,
    cex.axis = 0.90
  )
  abline(h = 0, v = 0, col = "grey72", lwd = 1)

  if (nrow(loading_arrow) > 0) {
    arrows(
      x0 = 0,
      y0 = 0,
      x1 = loading_arrow$arrow_x,
      y1 = loading_arrow$arrow_y,
      length = 0.08,
      col = "#5E82AD",
      lwd = 1.5
    )

    text(
      loading_arrow$arrow_x,
      loading_arrow$arrow_y,
      labels = loading_arrow$module,
      pos = 3,
      cex = 0.70,
      col = "grey25",
      offset = 0.35
    )
  }
}

# -----------------------------
# Save outputs
# -----------------------------

save_pdf_png(
  candidate_coordinate_main_plot,
  basename = "candidate_coordinate_space_main",
  target_dir = figure_dir,
  width = 6.25,
  height = 4.45
)

save_pdf_png(
  candidate_coordinate_labelled_plot,
  basename = "candidate_coordinate_space_labelled",
  target_dir = figure_dir,
  width = 6.45,
  height = 4.55
)

save_pdf_png(
  candidate_coordinate_with_loadings_plot,
  basename = "candidate_coordinate_space_with_loadings",
  target_dir = figure_dir,
  width = 6.45,
  height = 4.55
)

save_reference_layout_diagnostic_plot(
  file.path(output_dir, "demo_diagnostic_candidate_coordinate_space_reference_layout.pdf"),
  device = "pdf"
)

save_reference_layout_diagnostic_plot(
  file.path(output_dir, "demo_diagnostic_candidate_coordinate_space_reference_layout.png"),
  device = "png"
)

# -----------------------------
# Public-safe explanation
# -----------------------------

explanation <- c(
  "public-safe candidate coordinate-space explanation",
  "==================================================",
  "",
  "1. Purpose",
  "- This figure demonstrates a candidate-coordinate visualization for selecting representative MAGs.",
  "- It uses anonymized MAG IDs, generic candidate types, regenerated coordinates, and regenerated abundance/contribution values.",
  "",
  "2. Main visual layers",
  "- Grey points show all demo MAGs.",
  "- Colored points show highlighted candidate MAGs.",
  "- Point size represents demo mean abundance.",
  "- The labelled version marks selected representative demo MAGs.",
  "- The loading version adds generic module directions as optional interpretation aids.",
  "",
  "3. Public-safe boundaries",
  "- No original MAG identifiers, private sample groups, gene names, contaminant names, or project-specific mechanism labels are retained.",
  "- Coordinates and module labels are public-safe regenerated demo values.",
  "",
  "4. Interpretation boundary",
  "- This module demonstrates figure design and candidate-selection workflow.",
  "- Demo values should not be interpreted as biological or environmental results."
)

writeLines(
  explanation,
  file.path(output_dir, "candidate_coordinate_space_public_safe_explanation.txt")
)

if (interactive()) {
  print(candidate_coordinate_main_plot)
}

message("Done.")
message("Main RStudio preview: print(candidate_coordinate_main_plot)")
message("Labelled preview: print(candidate_coordinate_labelled_plot)")
message("With-loadings preview: print(candidate_coordinate_with_loadings_plot)")
message("Reference-layout demo diagnostic written to: outputs/demo_diagnostic_candidate_coordinate_space_reference_layout.pdf/png")
