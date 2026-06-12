#!/usr/bin/env Rscript

# Public-safe optional rule-based strategy-space figure
#
# RStudio usage:
#   source("plot_rule_based_strategy_space_public_safe.R")
#   print(strategy_space_main_plot)
#
# Command-line usage:
#   Rscript plot_rule_based_strategy_space_public_safe.R
#
# Inputs:
#   outputs/demo_strategy_space_mag_scores.csv
#   outputs/demo_strategy_space_background_diagnosis.csv
#
# Main outputs:
#   figures/rule_based_strategy_space_main.pdf/png
#   figures/rule_based_strategy_space_labelled.pdf/png
#
# Diagnostic outputs:
#   outputs/demo_diagnostic_rule_based_strategy_space_reference_layout.pdf/png
#   outputs/rule_based_strategy_space_plot_data_public_safe.csv
#   outputs/rule_based_strategy_space_public_safe_explanation.txt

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

score_file <- file.path(output_dir, "demo_strategy_space_mag_scores.csv")
diagnosis_file <- file.path(output_dir, "demo_strategy_space_background_diagnosis.csv")

if (!file.exists(score_file)) {
  stop("Missing input file: ", score_file)
}

if (!file.exists(diagnosis_file)) {
  stop("Missing input file: ", diagnosis_file)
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

strategy_data <- read.csv(score_file, check.names = FALSE)
diagnosis_data <- read.csv(diagnosis_file, check.names = FALSE)

required_score_cols <- c(
  "mag_id",
  "taxon_label",
  "strategy_type",
  "strategy_axis_1",
  "strategy_axis_2",
  "demo_group_abundance",
  "demo_composite_score",
  "demo_contribution_index",
  "highlighted",
  "selected_representative",
  "label"
)

missing_score_cols <- setdiff(required_score_cols, names(strategy_data))

if (length(missing_score_cols) > 0) {
  stop("Missing columns in strategy score table: ", paste(missing_score_cols, collapse = ", "))
}

strategy_data$highlighted <- as_bool(strategy_data$highlighted)
strategy_data$selected_representative <- as_bool(strategy_data$selected_representative)

strategy_data$label <- ifelse(
  is.na(strategy_data$label) | strategy_data$label == "" | strategy_data$label == "NA",
  NA_character_,
  strategy_data$label
)

# -----------------------------
# Public-safe order and palette
# -----------------------------

strategy_type_order <- c(
  "Strategy type C",
  "Strategy type B",
  "Strategy type A",
  "Background"
)

present_types <- unique(strategy_data$strategy_type)

strategy_type_levels <- c(
  strategy_type_order[strategy_type_order %in% present_types],
  setdiff(present_types, strategy_type_order)
)

strategy_data$strategy_type <- factor(
  strategy_data$strategy_type,
  levels = strategy_type_levels
)

strategy_palette <- c(
  "Strategy type A" = "#5E82AD",
  "Strategy type B" = "#6E69A6",
  "Strategy type C" = "#C9653E",
  "Background" = "#B8B8B8"
)

unexpected_types <- setdiff(unique(as.character(strategy_data$strategy_type)), names(strategy_palette))

if (length(unexpected_types) > 0) {
  extra_cols <- rep("#7A7A7A", length(unexpected_types))
  names(extra_cols) <- unexpected_types
  strategy_palette <- c(strategy_palette, extra_cols)
}

# -----------------------------
# Derived plotting fields
# -----------------------------

strategy_data <- strategy_data %>%
  mutate(
    point_size_sqrt = sqrt(pmax(demo_group_abundance, 0)),
    label_text = ifelse(
      selected_representative,
      paste0(mag_id, " | ", taxon_label),
      NA_character_
    )
  )

# Keep explicit public-safe labels from input when present.
has_input_label <- !is.na(strategy_data$label) & strategy_data$label != ""
strategy_data$label_text[has_input_label & strategy_data$selected_representative] <- strategy_data$label[
  has_input_label & strategy_data$selected_representative
]

background_data <- strategy_data %>%
  filter(!highlighted)

highlight_data <- strategy_data %>%
  filter(highlighted)

label_data <- strategy_data %>%
  filter(selected_representative & !is.na(label_text))

# Axis limits
axis1_range <- range(strategy_data$strategy_axis_1, na.rm = TRUE)
axis2_range <- range(strategy_data$strategy_axis_2, na.rm = TRUE)

axis1_pad <- diff(axis1_range) * 0.12
axis2_pad <- diff(axis2_range) * 0.12

x_limits <- c(axis1_range[1] - axis1_pad, axis1_range[2] + axis1_pad)
y_limits <- c(axis2_range[1] - axis2_pad, axis2_range[2] + axis2_pad)

# Size legend
positive_abundance <- strategy_data$demo_group_abundance[strategy_data$demo_group_abundance > 0]

if (length(positive_abundance) >= 3) {
  size_breaks_raw <- as.numeric(quantile(
    positive_abundance,
    probs = c(0.25, 0.50, 0.75),
    na.rm = TRUE
  ))
} else {
  size_breaks_raw <- pretty(strategy_data$demo_group_abundance, n = 3)
  size_breaks_raw <- size_breaks_raw[size_breaks_raw > 0]
}

size_breaks_raw <- unique(round(size_breaks_raw, 3))
size_breaks <- sqrt(size_breaks_raw)

# Save public-safe plotting table.
write.csv(
  strategy_data,
  file.path(output_dir, "rule_based_strategy_space_plot_data_public_safe.csv"),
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
# Main strategy-space plot
# -----------------------------

strategy_space_main_plot <- ggplot() +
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
      x = strategy_axis_1,
      y = strategy_axis_2,
      size = point_size_sqrt
    ),
    shape = 21,
    fill = "#D0D0D0",
    color = "white",
    stroke = 0,
    alpha = 0.42
  ) +

  # Highlighted demo MAGs
  geom_point(
    data = highlight_data,
    aes(
      x = strategy_axis_1,
      y = strategy_axis_2,
      fill = strategy_type,
      size = point_size_sqrt
    ),
    shape = 21,
    color = "grey20",
    stroke = 0.30,
    alpha = 0.90
  ) +

  scale_fill_manual(
    values = strategy_palette,
    drop = FALSE,
    name = "Highlighted type"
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
    title = "Rule-based MAG strategy space",
    subtitle = "Grey points: all demo MAGs; colored points: selected representative strategy types",
    x = "Strategy axis 1",
    y = "Strategy axis 2",
    caption = "Axes and values are regenerated public-safe demo scores. This figure demonstrates the optional rule-based strategy-space workflow."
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

strategy_space_labelled_plot <- strategy_space_main_plot

if (requireNamespace("ggrepel", quietly = TRUE)) {
  strategy_space_labelled_plot <- strategy_space_labelled_plot +
    ggrepel::geom_label_repel(
      data = label_data,
      aes(
        x = strategy_axis_1,
        y = strategy_axis_2,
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
      seed = 60603,
      max.overlaps = Inf,
      show.legend = FALSE
    )
} else {
  strategy_space_labelled_plot <- strategy_space_labelled_plot +
    geom_label(
      data = label_data,
      aes(
        x = strategy_axis_1,
        y = strategy_axis_2,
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

  type_counts <- strategy_data %>%
    count(strategy_type, name = "MAG_count") %>%
    arrange(match(strategy_type, strategy_type_levels))

  type_cols <- strategy_palette[as.character(type_counts$strategy_type)]
  type_cols[is.na(type_cols)] <- "#B8B8B8"

  # Panel 1: type count check
  barplot(
    height = type_counts$MAG_count,
    names.arg = as.character(type_counts$strategy_type),
    col = type_cols,
    border = NA,
    las = 2,
    ylab = "MAG count",
    main = "Strategy type size check",
    cex.main = 1.20,
    cex.lab = 1.00,
    cex.axis = 0.90,
    cex.names = 0.75
  )

  # Panel 2: axis-space check
  point_cols <- ifelse(
    strategy_data$highlighted,
    strategy_palette[as.character(strategy_data$strategy_type)],
    "#B8B8B8"
  )
  point_cols[is.na(point_cols)] <- "#B8B8B8"

  point_cols <- ifelse(
    strategy_data$highlighted,
    adjustcolor(point_cols, alpha.f = 0.78),
    adjustcolor(point_cols, alpha.f = 0.36)
  )

  point_cex <- scales::rescale(
    strategy_data$demo_group_abundance,
    to = c(0.45, 1.35),
    from = range(strategy_data$demo_group_abundance, na.rm = TRUE)
  )

  plot(
    strategy_data$strategy_axis_1,
    strategy_data$strategy_axis_2,
    pch = 16,
    col = point_cols,
    cex = point_cex,
    xlab = "Strategy axis 1",
    ylab = "Strategy axis 2",
    main = "Background and highlighted MAG check",
    cex.main = 1.20,
    cex.lab = 1.00,
    cex.axis = 0.90
  )
  abline(h = 0, v = 0, col = "grey72", lwd = 1)

  # Panel 3: contribution dominance check
  ranked <- strategy_data %>%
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

  # Panel 4: selected representative location check
  plot(
    strategy_data$strategy_axis_1,
    strategy_data$strategy_axis_2,
    pch = 16,
    col = adjustcolor("#B8B8B8", alpha.f = 0.36),
    cex = 0.8,
    xlab = "Strategy axis 1",
    ylab = "Strategy axis 2",
    main = "Selected representative check",
    cex.main = 1.20,
    cex.lab = 1.00,
    cex.axis = 0.90
  )
  abline(h = 0, v = 0, col = "grey72", lwd = 1)

  selected <- strategy_data %>%
    filter(selected_representative)

  selected_cols <- strategy_palette[as.character(selected$strategy_type)]
  selected_cols[is.na(selected_cols)] <- "#C9653E"

  points(
    selected$strategy_axis_1,
    selected$strategy_axis_2,
    pch = 16,
    col = selected_cols,
    cex = 1.05
  )

  text(
    selected$strategy_axis_1,
    selected$strategy_axis_2,
    labels = selected$mag_id,
    pos = 3,
    cex = 0.68,
    col = "grey25",
    offset = 0.35
  )
}

# -----------------------------
# Save outputs
# -----------------------------

save_pdf_png(
  strategy_space_main_plot,
  basename = "rule_based_strategy_space_main",
  target_dir = figure_dir,
  width = 6.25,
  height = 4.45
)

save_pdf_png(
  strategy_space_labelled_plot,
  basename = "rule_based_strategy_space_labelled",
  target_dir = figure_dir,
  width = 6.45,
  height = 4.55
)

save_reference_layout_diagnostic_plot(
  file.path(output_dir, "demo_diagnostic_rule_based_strategy_space_reference_layout.pdf"),
  device = "pdf"
)

save_reference_layout_diagnostic_plot(
  file.path(output_dir, "demo_diagnostic_rule_based_strategy_space_reference_layout.png"),
  device = "png"
)

# -----------------------------
# Public-safe explanation
# -----------------------------

explanation <- c(
  "public-safe optional rule-based strategy-space explanation",
  "==========================================================",
  "",
  "1. Purpose",
  "- This optional figure demonstrates a rule-based MAG strategy-space visualization.",
  "- It uses anonymized MAG IDs, generic strategy types, regenerated axis values, and regenerated abundance/contribution scores.",
  "",
  "2. Main visual layers",
  "- Grey points show all demo MAGs.",
  "- Colored points show highlighted demo MAGs assigned to public-safe strategy types.",
  "- Point size represents demo mean abundance.",
  "- The labelled version marks selected representative demo MAGs.",
  "",
  "3. Public-safe boundaries",
  "- No original MAG identifiers, private sample groups, gene names, contaminant names, or project-specific mechanism labels are retained.",
  "- Strategy axes are public-safe regenerated demo axes.",
  "- Values are for workflow demonstration only.",
  "",
  "4. Interpretation boundary",
  "- This module is optional and demonstrates figure design rather than standard MAG downstream analysis.",
  "- Demo values should not be interpreted as biological or environmental results."
)

writeLines(
  explanation,
  file.path(output_dir, "rule_based_strategy_space_public_safe_explanation.txt")
)

if (interactive()) {
  print(strategy_space_main_plot)
}

message("Done.")
message("Main RStudio preview: print(strategy_space_main_plot)")
message("Labelled preview: print(strategy_space_labelled_plot)")
message("Reference-layout demo diagnostic written to: outputs/demo_diagnostic_rule_based_strategy_space_reference_layout.pdf/png")
