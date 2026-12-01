# ==============================================================================
# cg_network.R
#
# Build the Clustergrammer "visualization JSON" directly in R (no Python).
# Mirrors the logic of clustergrammer-py (calc_clust.py / make_viz.py /
# make_views.py / categories.py) closely enough for Clustergrammer.js v1.19.5.
#
# Dependencies: base R + stats + jsonlite
#
# Main entry points
#   make_cg_network()   numeric matrix + row/col annotations -> network list
#   cg_network_json()   network list -> JSON string for Clustergrammer.js
#   read_cg_tsv()       read a Clustergrammer TSV (e.g. rc_two_cats.txt)
# ==============================================================================

# ------------------------------------------------------------------------------
# Distances
# ------------------------------------------------------------------------------

# Cosine distance between rows of x (like scipy pdist(metric = "cosine")).
# Zero vectors get distance 0 to each other and 1 to anything else, instead of
# NaN, so that hclust never fails.
.cg_cosine_dist <- function(x) {
  norms <- sqrt(rowSums(x^2))
  zero <- norms == 0
  norms[zero] <- 1
  xn <- x / norms
  sim <- tcrossprod(xn)
  d <- 1 - sim
  d[zero, ] <- 1
  d[, zero] <- 1
  d[zero, zero] <- 0
  diag(d) <- 0
  d[d < 0] <- 0
  stats::as.dist(d)
}

.cg_dist <- function(x, dist_type = c("cosine", "euclidean", "correlation",
                                      "manhattan")) {
  dist_type <- match.arg(dist_type)
  switch(
    dist_type,
    cosine      = .cg_cosine_dist(x),
    euclidean   = stats::dist(x, method = "euclidean"),
    manhattan   = stats::dist(x, method = "manhattan"),
    correlation = {
      # 1 - Pearson correlation; constant rows -> treat like cosine of centered
      xc <- x - rowMeans(x)
      .cg_cosine_dist(xc)
    }
  )
}

# ------------------------------------------------------------------------------
# Clustering of one dimension
# ------------------------------------------------------------------------------

# Returns list(clust = 0-based position of each node in the clustered order,
#              group = n x 11 matrix of dendrogram cluster ids at cut heights
#                      0, 0.1, ..., 1 times the max distance)
.cg_cluster_dim <- function(x, dist_type, linkage) {
  n <- nrow(x)
  cutoffs <- seq(0, 1, by = 0.1)

  if (n < 2) {
    return(list(
      clust = 0L,
      group = matrix(1, nrow = 1, ncol = length(cutoffs))
    ))
  }

  d <- .cg_dist(x, dist_type)
  d[!is.finite(d)] <- 0
  h <- stats::hclust(d, method = linkage)

  # clust: position of each node in the leaf order (0-based)
  clust <- integer(n)
  clust[h$order] <- seq_len(n) - 1L

  # groups at fractional cut heights, like scipy fcluster(..., "distance")
  max_d <- max(d)
  group <- vapply(cutoffs, function(cf) {
    if (max_d == 0) return(rep(1, n))
    g <- stats::cutree(h, h = cf * max_d)
    as.numeric(g)
  }, numeric(n))
  if (is.null(dim(group))) group <- matrix(group, nrow = n)

  list(clust = clust, group = group)
}

# rank by sum / variance (0-based, ascending like clustergrammer-py)
.cg_rank <- function(x, type = c("sum", "var")) {
  type <- match.arg(type)
  v <- if (type == "sum") rowSums(x) else {
    if (ncol(x) < 2) rep(0, nrow(x)) else apply(x, 1, stats::var)
  }
  r <- integer(length(v))
  r[order(v)] <- seq_along(v) - 1L
  r
}

# ------------------------------------------------------------------------------
# Categories
# ------------------------------------------------------------------------------

# Normalise a category spec into a named list of character vectors.
#   cats: NULL, a data.frame, or a named list. Names are used as category
#         titles ("Title: value").
.cg_norm_cats <- function(cats, n) {
  if (is.null(cats)) return(list())
  if (is.data.frame(cats)) cats <- as.list(cats)
  stopifnot(is.list(cats), !is.null(names(cats)))
  lapply(cats, function(v) {
    v <- as.character(v)
    v[is.na(v) | v == ""] <- "NA"
    if (length(v) != n) stop("Category length does not match matrix dimension")
    v
  })
}

# Clustergrammer looks for ": " to split title/value. Remove ": " inside values.
.cg_clean_label <- function(x) gsub(": ", " - ", x, fixed = TRUE)

# ------------------------------------------------------------------------------
# Unique node names
# ------------------------------------------------------------------------------

# Clustergrammer identifies tiles by "row_col" (split on "_"), replaces "_"
# with spaces, cuts names at "#" for display and uses ": " as title separator.
# Make names safe and unique.
cg_safe_names <- function(x) {
  x <- as.character(x)
  x <- gsub("_", " ", x, fixed = TRUE)
  x <- gsub("#", "No.", x, fixed = TRUE)
  x <- .cg_clean_label(x)
  make.unique(x, sep = " ~")
}

# ------------------------------------------------------------------------------
# Main builder
# ------------------------------------------------------------------------------

#' Build a Clustergrammer network
#'
#' @param mat numeric matrix used for display (cell colour = sign, opacity =
#'   |value|). Must have rownames and colnames. NA is allowed.
#' @param row_cats,col_cats NULL, data.frame or named list of category vectors
#'   (one per row / column). Names become category titles.
#' @param cat_colors optional named list: list(<title> = c(value = "#hex"))
#'   applied to both rows and cols when the title matches.
#' @param mat_cluster optional numeric matrix (same dim) used for clustering
#'   instead of `mat` (e.g. different imputation). NA is imputed.
#' @param grey optional logical matrix (same dim). TRUE cells are drawn as
#'   light grey tiles (e.g. "not tested"), independent of their value. Other
#'   NA / 0 cells stay blank (white).
#' @param dist_type "cosine" (Clustergrammer default), "euclidean",
#'   "correlation", "manhattan".
#' @param linkage hclust method, default "average" (Clustergrammer default).
#' @param impute value used for NA when clustering: "median", "zero", "mean" or
#'   a number.
#' @param views add filtered views (top N rows by sum / variance) shown as
#'   sliders in the Clustergrammer sidebar.
#' @param row_label,col_label super-labels for the axes.
#' @return list with row_nodes, col_nodes, mat, (views, cat_colors, ...)
make_cg_network <- function(mat,
                            row_cats = NULL,
                            col_cats = NULL,
                            cat_colors = NULL,
                            mat_cluster = NULL,
                            grey = NULL,
                            dist_type = "cosine",
                            linkage = "average",
                            impute = "median",
                            views = TRUE,
                            view_sizes = c(500, 250, 100, 50, 20, 10)) {

  if (!is.matrix(mat)) mat <- as.matrix(mat)
  storage.mode(mat) <- "double"
  if (nrow(mat) == 0 || ncol(mat) == 0) stop("Matrix has zero rows or columns")
  if (is.null(rownames(mat))) rownames(mat) <- paste0("row", seq_len(nrow(mat)))
  if (is.null(colnames(mat))) colnames(mat) <- paste0("col", seq_len(ncol(mat)))

  row_names <- cg_safe_names(rownames(mat))
  col_names <- cg_safe_names(colnames(mat))

  row_cats <- .cg_norm_cats(row_cats, nrow(mat))
  col_cats <- .cg_norm_cats(col_cats, ncol(mat))

  # Clustering matrix
  cm <- if (is.null(mat_cluster)) mat else as.matrix(mat_cluster)
  storage.mode(cm) <- "double"
  stopifnot(identical(dim(cm), dim(mat)))
  cm <- .cg_impute(cm, impute)

  # Display matrix: Clustergrammer cannot draw NA -> 0 (= blank tile)
  disp <- mat
  disp[!is.finite(disp)] <- 0

  row_nodes <- .cg_nodes(cm, row_names, row_cats, dist_type, linkage)
  col_nodes <- .cg_nodes(t(cm), col_names, col_cats, dist_type, linkage)

  net <- list(
    row_nodes = row_nodes,
    col_nodes = col_nodes,
    mat = unname(disp)
  )

  # Grey tiles: Clustergrammer draws value_orig == "NaN" as a faint grey tile.
  # cgshiny's patched clustergrammer.js reads a compact `mat_orig` (null = grey)
  if (!is.null(grey)) {
    grey <- as.matrix(grey)
    stopifnot(identical(dim(grey), dim(mat)))
    mo <- unname(disp)
    mo[grey %in% TRUE] <- NA
    net$mat_orig <- mo
  }

  if (isTRUE(views) && nrow(mat) > 2) {
    net$views <- .cg_views(cm, row_names, col_names, row_cats, col_cats,
                           dist_type, linkage, view_sizes)
  }

  cc <- .cg_cat_colors(row_cats, col_cats, cat_colors)
  if (length(cc) > 0) net$cat_colors <- cc

  net
}

.cg_impute <- function(x, impute) {
  bad <- !is.finite(x)
  if (!any(bad)) return(x)
  fill <- if (is.numeric(impute)) {
    impute
  } else {
    switch(
      impute,
      median = stats::median(x[!bad]),
      mean   = mean(x[!bad]),
      zero   = 0,
      stop("Unknown impute: ", impute)
    )
  }
  if (!is.finite(fill)) fill <- 0
  x[bad] <- fill
  x
}

# Build node list for the rows of x
.cg_nodes <- function(x, names, cats, dist_type, linkage) {
  n <- nrow(x)
  cl <- .cg_cluster_dim(x, dist_type, linkage)
  rank <- .cg_rank(x, "sum")
  rankvar <- .cg_rank(x, "var")
  # ini: reverse original order, like clustergrammer-py (n .. 1)
  ini <- rev(seq_len(n))

  # category order indices: sort nodes by category value (alphabetical)
  cat_index <- lapply(cats, function(v) {
    o <- order(v, seq_along(v))
    idx <- integer(n)
    idx[o] <- seq_len(n) - 1L
    idx
  })

  lapply(seq_len(n), function(i) {
    node <- list(
      name    = names[i],
      ini     = ini[i],
      clust   = cl$clust[i],
      rank    = rank[i],
      rankvar = rankvar[i],
      group   = cl$group[i, ]
    )
    for (k in seq_along(cats)) {
      title <- .cg_clean_label(names(cats)[k])
      node[[paste0("cat-", k - 1)]] <-
        paste0(title, ": ", .cg_clean_label(cats[[k]][i]))
      node[[paste0("cat_", k - 1, "_index")]] <- cat_index[[k]][i]
    }
    node
  })
}

# Top-N row filter views (by |sum| and by variance), like make_views.N_rows
.cg_views <- function(cm, row_names, col_names, row_cats, col_cats,
                      dist_type, linkage, view_sizes) {
  out <- list()
  for (rank_type in c("sum", "var")) {
    score <- if (rank_type == "sum") abs(rowSums(cm)) else {
      if (ncol(cm) < 2) rep(0, nrow(cm)) else apply(cm, 1, stats::var)
    }
    ord <- order(score, decreasing = TRUE)
    keep_sizes <- c("all", view_sizes[view_sizes < nrow(cm)])
    for (k in keep_sizes) {
      keep <- if (k == "all") seq_len(nrow(cm)) else sort(ord[seq_len(as.integer(k))])
      sub <- cm[keep, , drop = FALSE]
      sub_row_cats <- lapply(row_cats, `[`, keep)
      view <- list()
      view[[paste0("N_row_", rank_type)]] <- if (k == "all") "all" else as.integer(k)
      view$dist <- dist_type
      view$nodes <- list(
        row_nodes = .cg_nodes(sub, row_names[keep], sub_row_cats,
                              dist_type, linkage),
        col_nodes = .cg_nodes(t(sub), col_names, col_cats, dist_type, linkage)
      )
      out[[length(out) + 1]] <- view
    }
  }
  out
}

# cat_colors: list(row = list("cat-0" = list("Title: value" = "#hex")), col=...)
# Clustergrammer replaces its own colours for a dimension when cat_colors[rc]
# exists, so every category of that dimension must be filled (default palette
# for those not supplied).
.cg_cat_colors <- function(row_cats, col_cats, cat_colors) {
  if (is.null(cat_colors) || length(cat_colors) == 0) return(list())

  default_pal <- c("#393b79", "#aec7e8", "#ff7f0e", "#ffbb78", "#98df8a",
                   "#bcbd22", "#404040", "#ff9896", "#c5b0d5", "#8c564b",
                   "#1f77b4", "#5254a3", "#FFDB58", "#c49c94", "#e377c2",
                   "#7f7f7f", "#2ca02c", "#9467bd", "#dbdb8d", "#17becf")

  one <- function(cats) {
    res <- list()
    for (k in seq_along(cats)) {
      title <- names(cats)[k]
      vals <- sort(unique(cats[[k]]))
      user <- cat_colors[[title]]
      cols <- default_pal[(seq_along(vals) - 1) %% length(default_pal) + 1]
      names(cols) <- vals
      if (!is.null(user)) {
        hit <- intersect(names(user), vals)
        cols[hit] <- user[hit]
      }
      cols[vals == "NA"] <- "#eeeeee"
      # drop alpha channel (#RRGGBBAA -> #RRGGBB)
      cols <- sub("^(#[0-9A-Fa-f]{6})[0-9A-Fa-f]{2}$", "\\1", cols)
      key <- paste0("cat-", k - 1)
      res[[key]] <- as.list(stats::setNames(
        unname(cols),
        paste0(.cg_clean_label(title), ": ", .cg_clean_label(vals))
      ))
    }
    res
  }

  out <- list()
  if (length(row_cats) > 0) out$row <- one(row_cats)
  if (length(col_cats) > 0) out$col <- one(col_cats)
  out
}

# ------------------------------------------------------------------------------
# JSON
# ------------------------------------------------------------------------------

cg_network_json <- function(net, pretty = FALSE) {
  jsonlite::toJSON(net, auto_unbox = TRUE, digits = NA, null = "null",
                   na = "null", pretty = pretty)
}

# ------------------------------------------------------------------------------
# Clustergrammer TSV reader (matrix with optional category rows/cols)
# ------------------------------------------------------------------------------

#' Read a Clustergrammer TSV (e.g. rc_two_cats.txt)
#' @return list(mat, row_cats, col_cats) ready for make_cg_network()
read_cg_tsv <- function(path) {
  lines <- readLines(path, warn = FALSE)
  lines <- lines[nzchar(lines)]
  cells <- strsplit(lines, "\t", fixed = TRUE)
  first <- cells[[1]]

  # number of leading label columns = 1 + number of leading empty cells
  n_lab_col <- 1L
  for (s in first[-1]) if (s == "") n_lab_col <- n_lab_col + 1L else break
  # number of header rows = 1 + following rows starting with empty cell
  n_head <- 1L
  for (i in seq_along(cells)[-1]) {
    if (cells[[i]][1] == "") n_head <- n_head + 1L else break
  }

  ncol_total <- length(first)
  pad <- function(v) { length(v) <- ncol_total; v[is.na(v)] <- ""; v }
  cells <- lapply(cells, pad)

  hdr <- do.call(rbind, cells[seq_len(n_head)])
  body <- do.call(rbind, cells[-seq_len(n_head)])

  data_cols <- (n_lab_col + 1):ncol_total
  split_title <- function(x) {
    has <- grepl(": ", x, fixed = TRUE)
    list(title = ifelse(has, sub(": .*$", "", x), NA_character_),
         value = ifelse(has, sub("^[^:]*: ", "", x), x))
  }

  col_name <- split_title(hdr[1, data_cols])
  row_name <- split_title(body[, 1])

  col_cats <- list()
  if (n_head > 1) for (r in 2:n_head) {
    s <- split_title(hdr[r, data_cols])
    title <- if (is.na(s$title[1])) paste0("Category ", r - 1) else s$title[1]
    col_cats[[title]] <- s$value
  }
  row_cats <- list()
  if (n_lab_col > 1) for (c in 2:n_lab_col) {
    s <- split_title(body[, c])
    title <- if (is.na(s$title[1])) paste0("Category ", c - 1) else s$title[1]
    row_cats[[title]] <- s$value
  }

  mat <- matrix(suppressWarnings(as.numeric(body[, data_cols])),
                nrow = nrow(body))
  rownames(mat) <- row_name$value
  colnames(mat) <- col_name$value

  list(
    mat = mat,
    row_cats = if (length(row_cats)) row_cats else NULL,
    col_cats = if (length(col_cats)) col_cats else NULL,
    row_label = row_name$title[1],
    col_label = col_name$title[1]
  )
}
