# ==============================================================================
# examples.R - "Example data" heatmaps for the three libraries (used by app.R)
#
#   A. Clustergrammer : Clustergrammer's own example (data/rc_two_cats.txt)
#   B. heatmaply      : built-in mtcars data
#   C. InteractiveComplexHeatmap : random 30 x 20 matrix with 3 groups
# ==============================================================================

# ---- A. Clustergrammer ---------------------------------------------------------
ex_cg_data <- function() read_cg_tsv("data/rc_two_cats.txt")

ex_cg_payload <- function(ex, dist_type = "cosine", linkage = "average",
                          order = "clust") {
  net <- make_cg_network(ex$mat, row_cats = ex$row_cats, col_cats = ex$col_cats,
                         dist_type = dist_type, linkage = linkage)
  clustergrammer(net, row_label = ex$row_label, col_label = ex$col_label,
                 row_order = order, col_order = order)
}

# ---- B. heatmaply -------------------------------------------------------------
ex_heatmaply <- function(k_row = 3, k_col = 2, linkage = "complete") {
  heatmaply::heatmaply(
    scale(mtcars),
    k_row = k_row, k_col = k_col,
    hclust_method = linkage,
    row_side_colors = data.frame(
      cyl = factor(mtcars$cyl),
      am = factor(mtcars$am, labels = c("auto", "manual"))
    ),
    colors = heatmaply::RdBu(256),
    limits = c(-4, 4),
    xlab = "Feature", ylab = "Car", key.title = "z-score",
    plot_method = "plotly"
  )
}

# ---- C. InteractiveComplexHeatmap ---------------------------------------------
ex_ich_heatmap <- function() {
  set.seed(123)
  m <- matrix(stats::rnorm(30 * 20), 30)
  m[1:10, 1:8] <- m[1:10, 1:8] + 2
  rownames(m) <- paste0("compound_", 1:30)
  colnames(m) <- paste0("endpoint_", 1:20)
  group <- rep(c("A", "B", "C"), each = 10)

  ht <- ComplexHeatmap::Heatmap(
    m, name = "value",
    col = circlize::colorRamp2(c(-2, 0, 2), c("#2166AC", "white", "#B2182B")),
    row_split = group,
    left_annotation = ComplexHeatmap::rowAnnotation(
      group = group,
      col = list(group = c(A = "#1B9E77", B = "#D95F02", C = "#7570B3"))
    ),
    row_names_gp = grid::gpar(fontsize = 8),
    column_names_gp = grid::gpar(fontsize = 8)
  )
  grDevices::pdf(NULL)
  ht <- ComplexHeatmap::draw(ht)
  grDevices::dev.off()
  list(ht = ht, mat = m)
}
