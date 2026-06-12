#!/usr/bin/env Rscript

# Public-safe rectangular tree with annotation bars
#
# Command-line usage:
#   Rscript plot_hgt_rectangular_tree_public_safe.R
#
# Inputs:
#   outputs/demo_hgt_tree.nwk
#   outputs/demo_hgt_tree_metadata.csv
#   outputs/demo_hgt_focused_candidates.csv
#
# Outputs:
#   figures/demo_hgt_rectangular_tree_annotation_bars.pdf
#   figures/demo_hgt_rectangular_tree_annotation_bars.png
#   outputs/demo_hgt_rectangular_tree_plot_metadata_public_safe.csv
#   outputs/demo_hgt_rectangular_tree_public_safe_explanation.txt

suppressPackageStartupMessages({
  library(ape)
})

# -----------------------------
# Paths
# -----------------------------

output_dir <- "outputs"
figure_dir <- "figures"

dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(figure_dir, recursive = TRUE, showWarnings = FALSE)

tree_file <- file.path(output_dir, "demo_hgt_tree.nwk")
metadata_file <- file.path(output_dir, "demo_hgt_tree_metadata.csv")
focus_file <- file.path(output_dir, "demo_hgt_focused_candidates.csv")

if (!file.exists(tree_file)) stop("Missing input file: ", tree_file)
if (!file.exists(metadata_file)) stop("Missing input file: ", metadata_file)
if (!file.exists(focus_file)) stop("Missing input file: ", focus_file)

# -----------------------------
# Helpers
# -----------------------------

clean <- function(x, fallback = "Unknown") {
  x <- as.character(x)
  ifelse(is.na(x) | x == "" | x == "NA", fallback, x)
}

yes_no <- function(x) {
  x <- tolower(clean(x, "no"))
  ifelse(x %in% c("yes", "true", "1", "y", "t"), "yes", "no")
}

shorten <- function(x, n = 20) {
  x <- clean(x, "Unknown")
  ifelse(nchar(x) > n, paste0(substr(x, 1, n - 1), "."), x)
}

palette_value <- function(x, palette, fallback = "#eeeeee") {
  out <- palette[clean(x, "Unknown")]
  out[is.na(out)] <- fallback
  unname(out)
}

open_device <- function(file, width, height, device = c("pdf", "png")) {
  device <- match.arg(device)

  if (device == "pdf") {
    pdf(file, width = width, height = height, useDingbats = FALSE)
  } else if (requireNamespace("ragg", quietly = TRUE)) {
    ragg::agg_png(file, width = width, height = height, units = "in", res = 360)
  } else {
    png(file, width = width, height = height, units = "in", res = 320, bg = "white")
  }
}

# -----------------------------
# Read data
# -----------------------------

tree <- ape::read.tree(tree_file)
metadata <- read.csv(metadata_file, check.names = FALSE)
focus <- read.csv(focus_file, check.names = FALSE)

required_metadata_cols <- c(
  "demo_tip_id",
  "demo_gene_id",
  "demo_mag_id",
  "source_type",
  "confidence_level",
  "demo_taxon_label",
  "lineage_group",
  "functional_group",
  "demo_dominant_group",
  "high_group_flag",
  "mobile_context",
  "support_level",
  "focused_rank",
  "is_focused"
)

missing_metadata_cols <- setdiff(required_metadata_cols, names(metadata))

if (length(missing_metadata_cols) > 0) {
  stop("Missing metadata columns: ", paste(missing_metadata_cols, collapse = ", "))
}

metadata <- metadata[match(tree$tip.label, metadata$demo_tip_id), , drop = FALSE]

if (any(is.na(metadata$demo_tip_id))) {
  stop("Metadata is missing one or more tree tips.")
}

metadata$source_type <- clean(metadata$source_type, "demo_candidate")
metadata$confidence_level <- clean(metadata$confidence_level, "Unknown")
metadata$demo_taxon_label <- clean(metadata$demo_taxon_label, "Toy taxon unknown")
metadata$lineage_group <- clean(metadata$lineage_group, "Lineage group unknown")
metadata$functional_group <- clean(metadata$functional_group, "Functional group unknown")
metadata$demo_dominant_group <- clean(metadata$demo_dominant_group, "Sample group unknown")
metadata$high_group_flag <- yes_no(metadata$high_group_flag)
metadata$mobile_context <- yes_no(metadata$mobile_context)
metadata$support_level <- clean(metadata$support_level, "background")
metadata$is_focused <- tolower(clean(metadata$is_focused, "false")) %in% c("true", "t", "1", "yes", "y")

metadata$is_reference <- metadata$source_type == "reference"

metadata$support_display <- ifelse(
  metadata$is_reference,
  "reference",
  metadata$support_level
)

metadata$confidence_display <- ifelse(
  metadata$is_reference,
  "reference",
  metadata$confidence_level
)

metadata$label_text <- ifelse(
  metadata$is_reference,
  metadata$demo_tip_id,
  paste0(metadata$demo_mag_id, " | ", shorten(metadata$demo_taxon_label, 18))
)

metadata$label_keep <- metadata$is_reference |
  metadata$support_level %in% c("strong_candidate", "moderate")

# -----------------------------
# Palettes
# -----------------------------

confidence_cols <- c(
  "High" = "#1b9e77",
  "Medium" = "#d95f02",
  "Low_or_context" = "#bdbdbd",
  "Unknown" = "#eeeeee",
  "reference" = "#4d4d4d"
)

dominant_cols <- c(
  "Sample group A" = "#4C78A8",
  "Sample group B" = "#F58518",
  "Sample group C" = "#E45756",
  "Sample group D" = "#72B7B2",
  "Sample group E" = "#8A7A3D",
  "Sample group unknown" = "#eeeeee"
)

high_group_cols <- c(
  "yes" = "#B00020",
  "no" = "#eeeeee"
)

mobile_cols <- c(
  "yes" = "#7B3294",
  "no" = "#eeeeee"
)

functional_cols <- c(
  "Functional group A" = "#8c6d91",
  "Functional group B" = "#5aae61",
  "Functional group C" = "#4393c3",
  "Functional group D" = "#c9c9c9",
  "Functional group E" = "#9c755f",
  "Functional group F" = "#bab0ab",
  "Functional group unknown" = "#eeeeee"
)

support_cols <- c(
  "strong_candidate" = "#b00020",
  "moderate" = "#f58518",
  "weak_contextual" = "#8f8f8f",
  "background" = "#cfcfcf",
  "reference" = "#111111"
)

tip_shape <- function(i) {
  if (metadata$is_reference[i]) {
    return(17)
  }

  if (metadata$confidence_level[i] == "Medium") {
    return(24)
  }

  21
}

# -----------------------------
# Plot function
# -----------------------------

plot_rectangular_tree <- function(file, device = c("pdf", "png")) {
  device <- match.arg(device)

  open_device(file, width = 13.5, height = 14.8, device = device)
  on.exit(dev.off(), add = TRUE)

  n_tip <- length(tree$tip.label)

  depth <- max(node.depth.edgelength(tree), na.rm = TRUE)

  if (!is.finite(depth) || depth <= 0) {
    depth <- max(node.depth(tree), na.rm = TRUE)
  }

  label_x <- depth * 1.04
  bar_start <- depth * 1.45
  bar_w <- depth * 0.032
  bar_gap <- depth * 0.012
  x_limit <- depth * 1.95

  par(
    mar = c(4.2, 0.7, 4.2, 7.0),
    xpd = NA,
    family = "Helvetica"
  )

  plot(
    tree,
    show.tip.label = FALSE,
    edge.color = "#202020",
    edge.width = 0.52,
    x.lim = c(0, x_limit),
    cex = 0.2
  )

  last_plot <- get("last_plot.phylo", envir = .PlotPhyloEnv)

  tip_x <- last_plot$xx[seq_len(n_tip)]
  tip_y <- last_plot$yy[seq_len(n_tip)]

  background_tips <- !metadata$is_reference & !metadata$is_focused
  highlighted_tips <- metadata$is_reference | metadata$is_focused

  points(
    tip_x[background_tips],
    tip_y[background_tips],
    pch = 16,
    col = "#bdbdbd",
    cex = 0.34
  )

  points(
    tip_x[highlighted_tips],
    tip_y[highlighted_tips],
    pch = vapply(which(highlighted_tips), tip_shape, numeric(1)),
    bg = palette_value(metadata$support_display[highlighted_tips], support_cols),
    col = "#111111",
    cex = ifelse(metadata$is_reference[highlighted_tips], 0.92, 0.86),
    lwd = 0.45
  )

  label_idx <- which(metadata$label_keep)

  text(
    label_x,
    tip_y[label_idx],
    labels = metadata$label_text[label_idx],
    adj = 0,
    cex = 0.40,
    col = "#111111"
  )

  bars <- data.frame(
    Confidence = metadata$confidence_display,
    Dominant = metadata$demo_dominant_group,
    High_group = metadata$high_group_flag,
    Mobile = metadata$mobile_context,
    Function = metadata$functional_group,
    Support = metadata$support_display,
    check.names = FALSE
  )

  bar_palettes <- list(
    confidence_cols,
    dominant_cols,
    high_group_cols,
    mobile_cols,
    functional_cols,
    support_cols
  )

  for (i in seq_along(bars)) {
    xleft <- bar_start + (i - 1) * (bar_w + bar_gap)

    rect(
      xleft,
      tip_y - 0.39,
      xleft + bar_w,
      tip_y + 0.39,
      col = palette_value(bars[[i]], bar_palettes[[i]]),
      border = NA
    )

    text(
      xleft + bar_w / 2,
      n_tip + 3.5,
      labels = names(bars)[i],
      srt = 90,
      adj = 0,
      cex = 0.48,
      col = "#222222"
    )
  }

  title(
    main = "Demo phylogenetic distribution with mobility-context annotations",
    sub = "Public-safe rectangular view; full demo tree background with focused candidates and references highlighted",
    cex.main = 1.0,
    cex.sub = 0.62
  )

  axisPhylo(side = 1, cex.axis = 0.55, las = 1)

  legend_x <- x_limit * 1.01

  legend(
    legend_x,
    n_tip * 0.98,
    legend = c("strong candidate", "moderate", "weak/contextual", "reference"),
    pch = c(21, 21, 21, 17),
    pt.bg = c(
      support_cols["strong_candidate"],
      support_cols["moderate"],
      support_cols["weak_contextual"],
      NA
    ),
    col = "#111111",
    pt.cex = 0.9,
    bty = "n",
    cex = 0.62,
    title = "Tip highlight"
  )

  legend(
    legend_x,
    n_tip * 0.78,
    legend = c("High", "Medium", "Low/context", "Reference"),
    fill = c(
      confidence_cols["High"],
      confidence_cols["Medium"],
      confidence_cols["Low_or_context"],
      confidence_cols["reference"]
    ),
    border = NA,
    bty = "n",
    cex = 0.56,
    title = "Confidence"
  )

  legend(
    legend_x,
    n_tip * 0.56,
    legend = c("yes", "no"),
    fill = c(mobile_cols["yes"], mobile_cols["no"]),
    border = NA,
    bty = "n",
    cex = 0.56,
    title = "Mobile context"
  )

  legend(
    legend_x,
    n_tip * 0.42,
    legend = c("yes", "no"),
    fill = c(high_group_cols["yes"], high_group_cols["no"]),
    border = NA,
    bty = "n",
    cex = 0.56,
    title = "High group flag"
  )

  invisible(NULL)
}

# -----------------------------
# Save figures
# -----------------------------

plot_rectangular_tree(
  file.path(figure_dir, "demo_hgt_rectangular_tree_annotation_bars.pdf"),
  device = "pdf"
)

plot_rectangular_tree(
  file.path(figure_dir, "demo_hgt_rectangular_tree_annotation_bars.png"),
  device = "png"
)

# -----------------------------
# Save plot metadata and explanation
# -----------------------------

write.csv(
  metadata,
  file.path(output_dir, "demo_hgt_rectangular_tree_plot_metadata_public_safe.csv"),
  row.names = FALSE,
  fileEncoding = "UTF-8"
)

explanation <- c(
  "public-safe rectangular tree explanation",
  "========================================",
  "",
  "1. Purpose",
  "- This figure demonstrates a rectangular tree view with annotation bars.",
  "- It uses a public-safe demo tree and anonymized metadata.",
  "",
  "2. Visual layers",
  "- Grey small tips show background demo candidates.",
  "- Highlighted tips show focused demo candidates and references.",
  "- Six annotation bars show confidence, dominant group, high-group flag, mobile context, functional group, and support category.",
  "",
  "3. Public-safe boundaries",
  "- Original tip labels, candidate IDs, gene IDs, sample labels, lineage labels, functional labels, and reference accessions are replaced.",
  "- The tree topology is used only as a public-safe visualization scaffold.",
  "",
  "4. Interpretation boundary",
  "- This is a demo visualization of phylogenetic dispersion and mobility-context annotation.",
  "- It does not demonstrate confirmed gene transfer.",
  "- Demo values and labels should not be interpreted as biological or environmental results."
)

writeLines(
  explanation,
  file.path(output_dir, "demo_hgt_rectangular_tree_public_safe_explanation.txt")
)

message("Done.")
message("Generated:")
message("  figures/demo_hgt_rectangular_tree_annotation_bars.pdf")
message("  figures/demo_hgt_rectangular_tree_annotation_bars.png")
