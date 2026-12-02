# ==============================================================================
# hm_ich.R  -  InteractiveComplexHeatmap for DNT data
#
# Uses DNT-DIVER's own getHeatmap() (R/dnt_heatmap_functions.R), so the
# heatmap is identical to the current static one (splits, gaps, palettes,
# legends, grey = not tested, white = not significant). InteractiveComplexHeatmap
# then adds click / brush / search / sub-heatmap.
#
# Packages: ComplexHeatmap, InteractiveComplexHeatmap, circlize
# ==============================================================================

#' Build the (drawn) ComplexHeatmap for DNT data, ready for
#' makeInteractiveComplexHeatmap()
#'
#' @return list(ht = drawn HeatmapList, size = c(width_px, height_px),
#'   mat = matrix with row/col labels) or list(message = ...)
dnt_ich_heatmap <- function(pf_data, compound, endpoint, batch,
                            model = "curvep", metric = "bmd",
                            endpoint_grouping = "dataset",
                            color_palettes = dnt_color_palettes(pf_data),
                            compound_split = TRUE, compound_cluster = TRUE,
                            endpoint_split = TRUE, endpoint_cluster = TRUE,
                            endpoint_shorten = TRUE, endpoint_prefix = FALSE,
                            tile_mm = 5) {

  if (metric == "selectivity_ratio") {
    endpoint <- setdiff(endpoint,
                        pf_data$endpoint$df$id[pf_data$endpoint$df$is_ref])
  }
  if (length(compound) == 0 || length(endpoint) == 0) {
    return(list(message = "Select at least one compound and endpoint"))
  }

  res <- getHeatmap(
    pf_data, compound, endpoint, batch, model, metric, endpoint_grouping,
    color_palettes,
    compound_split = compound_split, compound_cluster = compound_cluster,
    endpoint_split = endpoint_split, endpoint_cluster = endpoint_cluster,
    endpoint_shorten = endpoint_shorten, endpoint_prefix = endpoint_prefix
  )

  # Tile size (issue #1). DNT-DIVER's getHeatmap() hard-codes 5 mm per tile;
  # override the body size here so the copied function stays unchanged.
  if (!is.null(tile_mm) && tile_mm != 5) {
    m <- res$ht@matrix
    res$ht@matrix_param$width  <- ncol(m) * grid::unit(tile_mm, "mm")
    res$ht@matrix_param$height <- nrow(m) * grid::unit(tile_mm, "mm")
  }

  size <- round(calc_ht_size(res) * 72)   # inches -> px at 72 dpi (as DNT-DIVER)

  grDevices::pdf(NULL)
  ht <- ComplexHeatmap::draw(res$ht, padding = res$padding)
  grDevices::dev.off()

  list(ht = ht, size = size, mat = res$ht@matrix, metric = metric)
}

#' Text shown when a cell is clicked (used as click_action)
dnt_ich_cell_info <- function(mat, metric, row_index, column_index,
                              not_tested_value = -999) {
  v <- mat[row_index, column_index]
  status <- if (is.na(v)) "not significant" else if (v == not_tested_value)
    "not tested" else "active"
  lab <- if (metric == "bmd") "BMC" else "Selectivity Ratio"
  val <- if (status == "active") signif(10^v, 4) else "NA"
  htmltools::HTML(sprintf(
    "<b>Compound:</b> %s<br><b>Endpoint:</b> %s<br><b>Status:</b> %s<br><b>%s:</b> %s",
    htmltools::htmlEscape(rownames(mat)[row_index]),
    htmltools::htmlEscape(colnames(mat)[column_index]),
    status, lab, val))
}
