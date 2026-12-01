# ==============================================================================
# hm_heatmaply.R  -  heatmaply (plotly) for DNT data
#
# Input: d = dnt_matrix(...). Uses DNT-DIVER's real colour scales
# (BMC: RdYlBu, low BMC = red; SR: Reds) - grey = not tested,
# white = not significant.
#
# Packages: heatmaply, plotly, ggplot2, scales
# ==============================================================================

dnt_heatmaply <- function(d,
                          color_palettes,
                          dist_type = "euclidean", linkage = "average",
                          impute = "median",
                          cluster_rows = TRUE, cluster_cols = TRUE,
                          fontsize = 7) {

  logv <- d$logv
  status <- d$status
  metric <- d$metric

  # ---- colour scale -------------------------------------------------------
  # Two kinds of missing: "not tested" -> NA (shown grey via the panel
  # background), "not significant" -> sentinel just above the range (white).
  if (all(is.na(logv))) {
    rng <- if (metric == "bmd") c(-1, 1) else c(0, 1)
  } else if (metric == "bmd") {
    rng <- range(logv, na.rm = TRUE)
  } else {
    rng <- c(0, max(logv, na.rm = TRUE))
  }
  if (diff(rng) == 0) rng <- rng + c(-0.5, 0.5)
  gap <- diff(rng) * 0.02
  sentinel <- rng[2] + 2 * gap

  v <- logv
  v[status == "not significant"] <- sentinel
  v[status == "not tested"] <- NA
  if (all(is.na(v))) {
    stop("Nothing to show: all selected compound/endpoint pairs were not tested",
         call. = FALSE)
  }

  # DNT-DIVER uses rev(palette) from low to high value
  pal <- rev(if (metric == "bmd") color_palettes$bmc$colors else color_palettes$sr$colors)
  pal <- sub("^(#[0-9A-Fa-f]{6})[0-9A-Fa-f]{2}$", "\\1", pal)
  # 256-step colour vector over [rng[1], sentinel]: palette for real values,
  # white for the top band (= "not significant"). plotly mode uses `colors`
  # + `limits`; NA ("not tested") is transparent in plotly -> grey background
  # is set on the plot area below.
  n_col <- 256
  pos <- seq(rng[1], sentinel, length.out = n_col)
  ramp <- grDevices::colorRampPalette(pal)
  in_range <- pos <= rng[2] + gap
  colvec <- c(ramp(sum(in_range)), rep("#FFFFFF", sum(!in_range)))

  # ---- clustering (same as DNT-DIVER: missing -> median) -------------------
  cm <- logv
  fillv <- if (impute == "zero") 0 else stats::median(cm, na.rm = TRUE)
  if (!is.finite(fillv)) fillv <- 0
  cm[is.na(cm)] <- fillv
  dfun <- function(x) {
    if (dist_type == "cosine") {
      n <- sqrt(rowSums(x^2)); n[n == 0] <- 1
      stats::as.dist(pmax(0, 1 - tcrossprod(x / n)))
    } else if (dist_type == "correlation") {
      xc <- x - rowMeans(x); n <- sqrt(rowSums(xc^2)); n[n == 0] <- 1
      stats::as.dist(pmax(0, 1 - tcrossprod(xc / n)))
    } else stats::dist(x, method = dist_type)
  }
  rowv <- if (cluster_rows && nrow(cm) > 1)
    stats::as.dendrogram(stats::hclust(dfun(cm), method = linkage)) else FALSE
  colv <- if (cluster_cols && ncol(cm) > 1)
    stats::as.dendrogram(stats::hclust(dfun(t(cm)), method = linkage)) else FALSE

  # ---- side colours --------------------------------------------------------
  strip <- function(x) sub("^(#[0-9A-Fa-f]{6})[0-9A-Fa-f]{2}$", "\\1", x)
  row_side <- data.frame(`Compound Group` = d$cinfo$group,
                         `Compound Tag` = d$cinfo$tag, check.names = FALSE)
  row_pal <- strip(c(color_palettes$compound$colors, color_palettes$tag$colors,
                     None = "#FFFFFF", Unknown = "#EEEEEE"))
  if (d$endpoint_grouping == "dataset") {
    col_side <- data.frame(`Endpoint Group` = d$einfo$dataset_id, check.names = FALSE)
    col_pal <- strip(color_palettes$dataset$colors)
  } else {
    col_side <- data.frame(KNDP = d$einfo$KNDP, `e-KNDP` = d$einfo$eKNDP,
                           check.names = FALSE)
    col_pal <- strip(c(color_palettes$KNDP$colors, color_palettes$eKNDP$colors))
  }
  # heatmaply wants a palette covering every level that appears
  fill_pal <- function(pal, values) {
    miss <- setdiff(unique(values), names(pal))
    c(pal, stats::setNames(rep("#CCCCCC", length(miss)), miss))
  }
  row_pal <- fill_pal(row_pal, unlist(row_side))
  col_pal <- fill_pal(col_pal, unlist(col_side))

  model_label <- if (d$model == "hill") "Hill" else "CurveP"
  title <- paste(model_label, if (metric == "bmd") "BMC" else "Selectivity Ratio",
                 "| grey = not tested, white = not significant")

  heatmaply::heatmaply(
    v,
    Rowv = rowv, Colv = colv,
    dendrogram = c("none", "row", "column", "both")[1 + (!isFALSE(rowv)) + 2 * (!isFALSE(colv))],
    seriate = "none",
    colors = colvec, limits = c(rng[1], sentinel),
    key.title = if (metric == "bmd") "log10 BMC" else "log10 SR",
    row_side_colors = row_side, row_side_palette = row_pal,
    col_side_colors = col_side, col_side_palette = col_pal,
    custom_hovertext = d$hovertext,
    plot_method = "plotly",
    fontsize_row = fontsize, fontsize_col = fontsize,
    main = title,
    xlab = "Endpoint", ylab = "Compound",
    showticklabels = c(ncol(v) <= 250, nrow(v) <= 350)
  ) |>
    .grey_heatmap_background()
}

# Not-tested cells (NA) are transparent in plotly heatmaps: give the main
# heatmap panel a light-grey background so they show as grey, like DNT-DIVER.
.grey_heatmap_background <- function(p) {
  p <- plotly::plotly_build(p)
  # main heatmap = heatmap trace with the most cells (side bars are 1 x n / n x k)
  sizes <- vapply(p$x$data, function(t) if (identical(t$type, "heatmap"))
    length(t$z) else 0, numeric(1))
  hm <- which.max(sizes)
  tr <- p$x$data[[hm[1]]]
  xa <- if (is.null(tr$xaxis)) "x" else tr$xaxis
  ya <- if (is.null(tr$yaxis)) "y" else tr$yaxis
  ax <- function(a) p$x$layout[[sub("^([xy])", "\\1axis", a)]]$domain
  xd <- ax(xa); yd <- ax(ya)
  if (is.null(xd)) xd <- c(0, 1)
  if (is.null(yd)) yd <- c(0, 1)
  p$x$layout$shapes <- c(p$x$layout$shapes, list(list(
    type = "rect", xref = "paper", yref = "paper", layer = "below",
    x0 = xd[1], x1 = xd[2], y0 = yd[1], y1 = yd[2],
    fillcolor = "#CCCCCC", line = list(width = 0))))
  p
}
