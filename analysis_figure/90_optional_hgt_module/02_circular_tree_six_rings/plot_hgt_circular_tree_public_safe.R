#!/usr/bin/env Rscript

# Public-safe circular tree with fixed label radius and six tile rings
#
# This script is a public-safe rewrite of the final six-ring circular tree script.
# It preserves the original layout logic:
# - fixed outer label radius
# - six tile-style annotation rings
# - rotated tip labels
# - short leaders for highlighted/reference tips
# - with-legend and no-legend outputs
#
# Main change:
# - branch-length display uses log1p(branch_length / median_positive_branch_length)
#
# Command-line usage:
#   Rscript plot_hgt_circular_tree_public_safe.R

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
meta_file <- file.path(output_dir, "demo_hgt_tree_metadata.csv")
focus_file <- file.path(output_dir, "demo_hgt_focused_candidates.csv")

if (!file.exists(tree_file)) stop("Missing input file: ", tree_file, call. = FALSE)
if (!file.exists(meta_file)) stop("Missing input file: ", meta_file, call. = FALSE)
if (!file.exists(focus_file)) stop("Missing input file: ", focus_file, call. = FALSE)

# -----------------------------
# Read public-safe demo inputs
# -----------------------------

tree_raw <- ladderize(read.tree(tree_file), right = FALSE)
meta <- read.csv(meta_file, check.names = FALSE)
focus <- read.csv(focus_file, check.names = FALSE)

required_meta_cols <- c(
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

missing_meta_cols <- setdiff(required_meta_cols, names(meta))

if (length(missing_meta_cols) > 0) {
  stop("Missing metadata columns: ", paste(missing_meta_cols, collapse = ", "), call. = FALSE)
}

meta <- meta[match(tree_raw$tip.label, meta$demo_tip_id), , drop = FALSE]

if (any(is.na(meta$demo_tip_id))) {
  stop("Metadata is missing one or more tree tips.", call. = FALSE)
}

# -----------------------------
# Helpers
# -----------------------------

clean <- function(x, fallback = "NA") {
  x <- as.character(x)
  ifelse(is.na(x) | x == "" | x == "NA", fallback, x)
}

yesno <- function(x) {
  ifelse(tolower(clean(x, "no")) %in% c("yes", "true", "1", "y", "t"), "yes", "no")
}

shorten <- function(x, n = 13) {
  x <- clean(x, "NA")
  ifelse(nchar(x) > n, paste0(substr(x, 1, n - 1), "."), x)
}

as_bool <- function(x) {
  if (is.logical(x)) {
    return(replace(x, is.na(x), FALSE))
  }

  tolower(clean(x, "false")) %in% c("true", "t", "1", "yes", "y")
}

pal_value <- function(x, pal, fallback = "#d8d8d8") {
  out <- pal[clean(x, "NA")]
  out[is.na(out)] <- fallback
  unname(out)
}

# -----------------------------
# Public-safe plot metadata
# -----------------------------

plot_meta <- meta

plot_meta$source_type <- clean(plot_meta$source_type, "demo_candidate")
plot_meta$is_reference <- plot_meta$source_type == "reference"
plot_meta$is_focused <- as_bool(plot_meta$is_focused)

plot_meta$confidence_level <- clean(plot_meta$confidence_level, "Unknown")
plot_meta$demo_taxon_label <- clean(plot_meta$demo_taxon_label, "Toy taxon unknown")
plot_meta$functional_group <- clean(plot_meta$functional_group, "Functional group unknown")
plot_meta$demo_dominant_group <- clean(plot_meta$demo_dominant_group, "Sample group unknown")
plot_meta$high_group_flag <- yesno(plot_meta$high_group_flag)
plot_meta$mobile_context <- yesno(plot_meta$mobile_context)
plot_meta$support_level <- clean(plot_meta$support_level, "background")

# Public-safe ring fields.
plot_meta$support_ring <- ifelse(plot_meta$is_reference, "reference", plot_meta$support_level)
plot_meta$confidence_ring <- ifelse(plot_meta$is_reference, "reference", plot_meta$confidence_level)
plot_meta$dominant_ring <- clean(plot_meta$demo_dominant_group, "Sample group unknown")
plot_meta$high_group_ring <- ifelse(plot_meta$is_reference, "NA", plot_meta$high_group_flag)
plot_meta$mobile_ring <- plot_meta$mobile_context
plot_meta$function_ring <- ifelse(plot_meta$is_reference, "reference", clean(plot_meta$functional_group, "Functional group unknown"))

# Reference labels are all public-safe already: REF_001, REF_002, ...
plot_meta$is_key_reference <- plot_meta$is_reference

# -----------------------------
# Palettes
# -----------------------------

confidence_cols <- c(
  "High" = "#1b9e77",
  "Medium" = "#f28e2b",
  "Low_or_context" = "#bdbdbd",
  "Unknown" = "#eeeeee",
  "reference" = "#111111",
  "NA" = "#eeeeee"
)

dominant_cols <- c(
  "Sample group A" = "#4C78A8",
  "Sample group B" = "#F58518",
  "Sample group C" = "#E45756",
  "Sample group D" = "#72B7B2",
  "Sample group E" = "#8A7A3D",
  "Sample group unknown" = "#eeeeee",
  "NA" = "#eeeeee"
)

high_group_cols <- c(
  "yes" = "#C44E52",
  "no" = "#eeeeee",
  "NA" = "#eeeeee"
)

mobile_cols <- c(
  "yes" = "#6A3D9A",
  "no" = "#eeeeee",
  "NA" = "#eeeeee"
)

function_cols <- c(
  "Functional group A" = "#7B61A8",
  "Functional group B" = "#2A9D8F",
  "Functional group C" = "#4C78A8",
  "Functional group D" = "#dcdcdc",
  "Functional group E" = "#9c755f",
  "Functional group F" = "#bab0ab",
  "Functional group unknown" = "#dcdcdc",
  "reference" = "#111111",
  "NA" = "#eeeeee"
)

support_cols <- c(
  "strong_candidate" = "#B00020",
  "moderate" = "#F58518",
  "weak_contextual" = "#8f8f8f",
  "reference" = "#111111",
  "background" = "#eeeeee",
  "NA" = "#eeeeee"
)

# -----------------------------
# Branch-length transform
# -----------------------------

transform_tree <- function(tree) {
  out <- tree

  if (is.null(out$edge.length)) {
    return(out)
  }

  positive <- out$edge.length[out$edge.length > 0 & is.finite(out$edge.length)]
  med <- median(positive, na.rm = TRUE)

  if (!is.finite(med) || med <= 0) {
    stop("No positive branch lengths available for log transform.", call. = FALSE)
  }

  out$edge.length <- log1p(out$edge.length / med)

  out
}

# -----------------------------
# Device and tile helpers
# -----------------------------

open_device <- function(file, legend = TRUE, device = c("pdf", "png")) {
  device <- match.arg(device)

  width <- ifelse(legend, 17.2, 15.8)
  height <- 15.0

  if (device == "pdf") {
    pdf(file, width = width, height = height, useDingbats = FALSE)
  } else if (requireNamespace("ragg", quietly = TRUE)) {
    ragg::agg_png(file, width = width, height = height, units = "in", res = 420)
  } else {
    png(file, width = width, height = height, units = "in", res = 360, bg = "white")
  }
}

ring_tiles <- function(cx, cy, theta, radius, width, colors, border = NA) {
  n <- length(theta)
  delta <- 2 * pi / n * 0.92

  for (i in seq_len(n)) {
    a0 <- theta[i] - delta / 2
    a1 <- theta[i] + delta / 2

    rr0 <- radius - width / 2
    rr1 <- radius + width / 2

    xs <- cx + c(
      cos(a0) * rr0,
      cos(a1) * rr0,
      cos(a1) * rr1,
      cos(a0) * rr1
    )

    ys <- cy + c(
      sin(a0) * rr0,
      sin(a1) * rr0,
      sin(a1) * rr1,
      sin(a0) * rr1
    )

    polygon(xs, ys, col = colors[i], border = border)
  }
}

# -----------------------------
# Legend: preserve original structure, public-safe labels
# -----------------------------

draw_legend <- function(x0, y0, cex = 0.62) {
  usr <- par("usr")
  s <- min(diff(usr[1:2]), diff(usr[3:4])) / 3.15

  o <- function(v) v * s

  key <- function(x, y, col, pch = 15, bg = NULL, size = 0.90) {
    points(
      x,
      y,
      pch = pch,
      col = ifelse(is.null(bg), col, "#111111"),
      bg = bg,
      cex = size,
      lwd = 0.62
    )
  }

  lab <- function(x, y, txt, fs = cex) {
    text(x, y, txt, adj = 0, cex = fs, col = "#222222")
  }

  rect(
    x0 - o(0.04),
    y0 - o(1.02),
    x0 + o(0.98),
    y0 + o(0.08),
    col = adjustcolor("white", alpha.f = 0.94),
    border = NA
  )

  text(x0, y0, "Tip symbols", adj = 0, font = 2, cex = cex * 1.08)

  key(x0 + o(0.025), y0 - o(0.075), "#111111", pch = 21, bg = support_cols["strong_candidate"], size = 1.05)
  lab(x0 + o(0.070), y0 - o(0.075), "strong candidate")

  key(x0 + o(0.405), y0 - o(0.075), "#111111", pch = 21, bg = support_cols["moderate"], size = 1.00)
  lab(x0 + o(0.450), y0 - o(0.075), "moderate candidate")

  key(x0 + o(0.025), y0 - o(0.145), "#111111", pch = 21, bg = support_cols["weak_contextual"], size = 0.86)
  lab(x0 + o(0.070), y0 - o(0.145), "weak/contextual")

  key(x0 + o(0.405), y0 - o(0.145), "#111111", pch = 17, size = 0.92)
  lab(x0 + o(0.450), y0 - o(0.145), "reference")

  text(
    x0,
    y0 - o(0.285),
    "Annotation rings, inside to outside",
    adj = 0,
    font = 2,
    cex = cex * 1.08
  )

  lab(x0, y0 - o(0.360), "1 Confidence")
  key(x0 + o(0.365), y0 - o(0.360), confidence_cols["High"])
  lab(x0 + o(0.410), y0 - o(0.360), "high")
  key(x0 + o(0.560), y0 - o(0.360), confidence_cols["Medium"])
  lab(x0 + o(0.605), y0 - o(0.360), "medium")

  lab(x0, y0 - o(0.430), "2 Dominant group")

  sample_keys <- c("Sample group A", "Sample group B", "Sample group C", "Sample group D")
  sample_labs <- c("A", "B", "C", "D")
  xs <- x0 + o(c(0.365, 0.465, 0.565, 0.665))

  for (j in seq_along(sample_keys)) {
    key(xs[j], y0 - o(0.430), dominant_cols[sample_keys[j]])
    lab(xs[j] + o(0.032), y0 - o(0.430), sample_labs[j], fs = cex * 0.92)
  }

  lab(x0, y0 - o(0.500), "3 High-group flag")
  key(x0 + o(0.365), y0 - o(0.500), high_group_cols["yes"])
  lab(x0 + o(0.410), y0 - o(0.500), "yes")

  lab(x0, y0 - o(0.570), "4 Mobile context")
  key(x0 + o(0.365), y0 - o(0.570), mobile_cols["yes"])
  lab(x0 + o(0.410), y0 - o(0.570), "nearby")

  lab(x0, y0 - o(0.640), "5 Functional group")
  key(x0 + o(0.365), y0 - o(0.640), function_cols["Functional group A"])
  lab(x0 + o(0.410), y0 - o(0.640), "Group A", fs = cex * 0.88)
  key(x0 + o(0.585), y0 - o(0.640), function_cols["Functional group B"])
  lab(x0 + o(0.630), y0 - o(0.640), "Group B", fs = cex * 0.88)

  key(x0 + o(0.365), y0 - o(0.710), function_cols["Functional group C"])
  lab(x0 + o(0.410), y0 - o(0.710), "Group C", fs = cex * 0.88)
  key(x0 + o(0.585), y0 - o(0.710), function_cols["Functional group D"])
  lab(x0 + o(0.630), y0 - o(0.710), "Other", fs = cex * 0.88)

  lab(x0, y0 - o(0.780), "6 Mobility-context support")
  key(x0 + o(0.365), y0 - o(0.780), support_cols["strong_candidate"])
  lab(x0 + o(0.410), y0 - o(0.780), "strong", fs = cex * 0.88)
  key(x0 + o(0.585), y0 - o(0.780), support_cols["moderate"])
  lab(x0 + o(0.630), y0 - o(0.780), "moderate", fs = cex * 0.88)

  key(x0 + o(0.365), y0 - o(0.850), support_cols["weak_contextual"])
  lab(x0 + o(0.410), y0 - o(0.850), "weak/contextual", fs = cex * 0.88)
}

# -----------------------------
# Label helpers: preserve original layout behavior
# -----------------------------

draw_highlight_leaders <- function(cx, cy, theta, r, radius, ux, uy) {
  is_emph <- plot_meta$is_focused |
    plot_meta$is_key_reference |
    plot_meta$support_level %in% c("strong_candidate", "moderate")

  is_ref <- plot_meta$is_reference
  keep <- which(is_emph | is_ref)

  if (length(keep) == 0) {
    return(invisible(NULL))
  }

  tick0 <- pmax(r[keep] + (radius - r[keep]) * 0.72, radius * 0.955)
  tick1 <- radius * 0.985

  segments(
    cx + ux[keep] * tick0,
    cy + uy[keep] * tick0,
    cx + ux[keep] * tick1,
    cy + uy[keep] * tick1,
    col = "#b8b8b8",
    lwd = 0.42
  )
}

draw_rotated_labels <- function(cx, cy, theta, radius) {
  labels <- ifelse(
    plot_meta$is_reference,
    plot_meta$demo_tip_id,
    paste(
      clean(plot_meta$demo_mag_id, "MAG"),
      shorten(clean(plot_meta$demo_taxon_label, "Toy taxon"), 12),
      sep = "|"
    )
  )

  is_emph <- plot_meta$is_focused |
    plot_meta$is_key_reference |
    plot_meta$support_level %in% c("strong_candidate", "moderate")

  is_ref <- plot_meta$is_reference

  deg <- theta * 180 / pi
  right_side <- cos(theta) >= 0
  srt <- ifelse(right_side, deg, deg + 180)
  adj <- ifelse(right_side, 0, 1)

  for (i in seq_along(labels)) {
    cex_i <- ifelse(is_emph[i], 0.78, ifelse(is_ref[i], 0.66, 0.56))
    col_i <- ifelse(is_emph[i], "#0f0f0f", ifelse(is_ref[i], "#252525", "#454545"))
    font_i <- ifelse(is_emph[i], 2, 1)

    text(
      cx + cos(theta[i]) * radius,
      cy + sin(theta[i]) * radius,
      labels = labels[i],
      srt = srt[i],
      adj = c(adj[i], 0.5),
      cex = cex_i,
      col = col_i,
      font = font_i
    )
  }
}

# -----------------------------
# Final plot function
# -----------------------------

plot_final <- function(file, legend = TRUE, device = c("pdf", "png")) {
  device <- match.arg(device)

  plot_tree <- transform_tree(tree_raw)

  open_device(file, legend = legend, device = device)
  on.exit(dev.off(), add = TRUE)

  par(
    mar = c(0.9, 0.9, 2.5, 0.9),
    xpd = NA,
    family = "Helvetica"
  )

  # Dry run to calculate original layout bounds.
  plot(
    plot_tree,
    type = "fan",
    show.tip.label = FALSE,
    use.edge.length = TRUE,
    plot = FALSE
  )

  dry <- get("last_plot.phylo", envir = .PlotPhyloEnv)

  n_tip <- length(plot_tree$tip.label)

  cx0 <- dry$xx[n_tip + 1]
  cy0 <- dry$yy[n_tip + 1]

  dx0 <- dry$xx[seq_len(n_tip)] - cx0
  dy0 <- dry$yy[seq_len(n_tip)] - cy0

  r0 <- sqrt(dx0^2 + dy0^2)
  theta0 <- atan2(dy0, dx0)

  label_radius0 <- max(r0, na.rm = TRUE) * 1.135
  ring_base0 <- label_radius0 * 1.285
  ring_outer0 <- ring_base0 * 1.090

  all_x <- c(dry$xx, cx0 + cos(theta0) * ring_outer0)
  all_y <- c(dry$yy, cy0 + sin(theta0) * ring_outer0)

  xr <- range(all_x, finite = TRUE)
  yr <- range(all_y, finite = TRUE)

  cxx <- mean(xr)
  cyy <- mean(yr)

  half <- max(diff(xr), diff(yr)) / 2 * 1.075

  xlim <- c(cxx - half, cxx + half) +
    c(-0.05, ifelse(legend, 0.25, 0.07)) * half

  ylim <- c(cyy - half, cyy + half) +
    c(-0.055, 0.055) * half

  # Main tree.
  plot(
    plot_tree,
    type = "fan",
    show.tip.label = FALSE,
    use.edge.length = TRUE,
    edge.color = "#5e5e5e",
    edge.width = 0.82,
    no.margin = FALSE,
    x.lim = xlim,
    y.lim = ylim
  )

  last <- get("last_plot.phylo", envir = .PlotPhyloEnv)

  x <- last$xx[seq_len(n_tip)]
  y <- last$yy[seq_len(n_tip)]

  cx <- last$xx[n_tip + 1]
  cy <- last$yy[n_tip + 1]

  dx <- x - cx
  dy <- y - cy

  r <- sqrt(dx^2 + dy^2)
  theta <- atan2(dy, dx)

  ux <- dx / r
  uy <- dy / r

  label_radius <- max(r, na.rm = TRUE) * 1.135
  ring_base <- label_radius * 1.285

  # Tip points.
  bg <- !plot_meta$is_reference & !plot_meta$is_focused

  points(
    x[bg],
    y[bg],
    pch = 16,
    col = "#b5b5b5",
    cex = 0.22
  )

  hi <- plot_meta$is_reference | plot_meta$is_focused

  weak_hi <- hi &
    !plot_meta$is_reference &
    !(plot_meta$support_level %in% c("strong_candidate", "moderate"))

  points(
    x[weak_hi],
    y[weak_hi],
    pch = 21,
    bg = support_cols["weak_contextual"],
    col = "#3a3a3a",
    cex = 1.00,
    lwd = 0.72
  )

  moderate_hi <- hi & plot_meta$support_level == "moderate"

  points(
    x[moderate_hi],
    y[moderate_hi],
    pch = 21,
    bg = support_cols["moderate"],
    col = "#111111",
    cex = 1.32,
    lwd = 1.05
  )

  strong_hi <- hi & plot_meta$support_level == "strong_candidate"

  points(
    x[strong_hi],
    y[strong_hi],
    pch = 21,
    bg = support_cols["strong_candidate"],
    col = "#111111",
    cex = 1.44,
    lwd = 1.12
  )

  ref_hi <- plot_meta$is_reference

  points(
    x[ref_hi],
    y[ref_hi],
    pch = 17,
    col = "#111111",
    cex = 1.18,
    lwd = 1.00
  )

  # Leaders and labels.
  draw_highlight_leaders(cx, cy, theta, r, label_radius * 0.985, ux, uy)
  draw_rotated_labels(cx, cy, theta, label_radius)

  # Six tile rings.
  ring_values <- list(
    Confidence = plot_meta$confidence_ring,
    Dominant = plot_meta$dominant_ring,
    High_group = plot_meta$high_group_ring,
    Mobile = plot_meta$mobile_ring,
    Function = plot_meta$function_ring,
    Support = plot_meta$support_ring
  )

  ring_pals <- list(
    confidence_cols,
    dominant_cols,
    high_group_cols,
    mobile_cols,
    function_cols,
    support_cols
  )

  ring_r <- ring_base * c(1.000, 1.015, 1.030, 1.045, 1.060, 1.075)
  tile_w <- ring_base * 0.014

  for (i in seq_along(ring_values)) {
    ring_tiles(
      cx,
      cy,
      theta,
      ring_r[i],
      tile_w,
      pal_value(ring_values[[i]], ring_pals[[i]]),
      border = NA
    )
  }

  title(
    "Demo circular tree with mobility-context annotations",
    cex.main = 0.92
  )

  if (legend) {
    draw_legend(
      xlim[2] - 0.220 * diff(xlim),
      ylim[1] + 0.385 * diff(ylim),
      cex = 0.60
    )
  }

  invisible(NULL)
}

# -----------------------------
# Save outputs
# -----------------------------

with_legend_pdf <- file.path(
  figure_dir,
  "demo_hgt_circular_tree_log_scaled_fixed_label_radius_six_ring_with_legend.pdf"
)

with_legend_png <- file.path(
  figure_dir,
  "demo_hgt_circular_tree_log_scaled_fixed_label_radius_six_ring_with_legend.png"
)

no_legend_pdf <- file.path(
  figure_dir,
  "demo_hgt_circular_tree_log_scaled_fixed_label_radius_six_ring_no_legend.pdf"
)

no_legend_png <- file.path(
  figure_dir,
  "demo_hgt_circular_tree_log_scaled_fixed_label_radius_six_ring_no_legend.png"
)

plot_final(with_legend_pdf, legend = TRUE, device = "pdf")
plot_final(with_legend_png, legend = TRUE, device = "png")
plot_final(no_legend_pdf, legend = FALSE, device = "pdf")
plot_final(no_legend_png, legend = FALSE, device = "png")

write.csv(
  plot_meta,
  file.path(output_dir, "demo_hgt_circular_tree_plot_metadata_public_safe.csv"),
  row.names = FALSE,
  fileEncoding = "UTF-8"
)

writeLines(c(
  "public-safe circular tree with fixed label radius and six rings",
  "==============================================================",
  "",
  "This panel preserves the final six-ring circular tree layout while replacing private labels and metadata with public-safe demo labels.",
  "",
  "Branch-length display:",
  "- new_branch_length = log1p(branch_length / median_positive_branch_length)",
  "- The median is calculated from positive branch lengths in the public-safe demo tree.",
  "- The transform is used for visualization/readability only.",
  "",
  "Outputs:",
  "- demo_hgt_circular_tree_log_scaled_fixed_label_radius_six_ring_with_legend.pdf/png",
  "- demo_hgt_circular_tree_log_scaled_fixed_label_radius_six_ring_no_legend.pdf/png",
  "",
  "Design notes:",
  "- Terminal labels are shown for public-safe candidate/reference identity.",
  "- Terminal labels are placed at a fixed outer label radius.",
  "- Labels remain between tree tips and the six tile annotation rings.",
  "- Dense all-tip tick markers are not drawn.",
  "- Focused and reference tips retain short leaders.",
  "- Strong and moderate highlighted terminal tips are drawn as larger colored circles with black outlines.",
  "- References are black triangles.",
  "- Six tile-style annotation rings are shown from inside to outside: confidence, dominant group, high-group flag, mobile context, functional group, and mobility-context support.",
  "",
  "Interpretation boundary:",
  "- This is a demo visualization of phylogenetic dispersion and mobility-context annotation.",
  "- It does not demonstrate confirmed gene transfer.",
  "- Demo labels and values should not be interpreted as biological or environmental results."
), file.path(output_dir, "demo_hgt_circular_tree_public_safe_explanation.txt"))

cat("wrote\t", with_legend_pdf, "\n", sep = "")
cat("wrote\t", with_legend_png, "\n", sep = "")
cat("wrote\t", no_legend_pdf, "\n", sep = "")
cat("wrote\t", no_legend_png, "\n", sep = "")
