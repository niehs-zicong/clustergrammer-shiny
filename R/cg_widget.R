# ==============================================================================
# cg_widget.R
#
# Shiny output for Clustergrammer.
#
#   cg_register(path)       register the static assets (call once, optional)
#   cgOutput(id, height)    UI: iframe hosting Clustergrammer
#   renderCg(expr)          server: expr returns clustergrammer() payload,
#                           a network list, or a character message
#   clustergrammer(net, ...) build the payload (network + JS options + tooltip)
#
# Events from the heatmap are available as Shiny inputs:
#   input$<id>_tile_click     list(row, col, value)
#   input$<id>_dendro_click   list(inst_rc, names)
#   input$<id>_matrix_update  list(rows, cols)  (after crop/filter/reorder)
#   input$<id>_rendered       list(n_row, n_col)
#   input$<id>_error          list(message)
#
# Dependencies: shiny, htmltools, jsonlite
# ==============================================================================

.cg_env <- new.env(parent = emptyenv())
.cg_env$prefix <- "cgshiny"
.cg_env$path <- NULL

#' Register the cgshiny static assets with Shiny.
#' @param path folder containing cg.html, cgshiny-binding.js, clustergrammer/
#' @param prefix URL prefix used by Shiny's addResourcePath()
cg_register <- function(path = NULL, prefix = "cgshiny") {
  if (is.null(path)) {
    path <- .cg_env$path %||% .cg_find_assets()
  }
  path <- normalizePath(path, mustWork = TRUE)
  if (!file.exists(file.path(path, "cg.html"))) {
    stop("cg.html not found in ", path)
  }
  shiny::addResourcePath(prefix, path)
  .cg_env$path <- path
  .cg_env$prefix <- prefix
  invisible(path)
}

.cg_find_assets <- function() {
  candidates <- c("cgshiny", file.path("..", "cgshiny"),
                  file.path("inst", "cgshiny"))
  hit <- candidates[file.exists(file.path(candidates, "cg.html"))]
  if (length(hit) == 0) {
    stop("Cannot find cgshiny assets; call cg_register('<path>/cgshiny')")
  }
  hit[1]
}

`%||%` <- function(a, b) if (is.null(a)) b else a

#' UI output
#' @param height CSS height of the iframe (e.g. "800px", "calc(100vh - 150px)")
cgOutput <- function(outputId, width = "100%", height = "800px") {
  if (is.null(.cg_env$path)) cg_register()
  prefix <- .cg_env$prefix
  htmltools::tagList(
    htmltools::singleton(htmltools::tags$head(
      htmltools::tags$script(src = paste0(prefix, "/cgshiny-binding.js"))
    )),
    htmltools::tags$div(
      id = outputId,
      class = "cgshiny-output",
      style = htmltools::css(width = width, height = height),
      htmltools::tags$iframe(
        src = paste0(prefix, "/cg.html"),
        style = "width:100%;height:100%;border:0;display:block;",
        title = "Clustergrammer heatmap"
      )
    )
  )
}

#' Server render function
renderCg <- function(expr, env = parent.frame(), quoted = FALSE) {
  shiny::installExprFunction(expr, "func", env, quoted)
  shiny::createRenderFunction(
    func,
    transform = function(value, session, name, ...) {
      if (is.null(value)) return(NULL)
      if (inherits(value, "cg_payload")) return(list(payload = unclass(value)))
      if (is.character(value)) return(list(message = paste(value, collapse = " ")))
      value <- clustergrammer(value)
      list(payload = unclass(value))
    },
    outputFunc = cgOutput
  )
}

#' Build the payload sent to Clustergrammer.js
#'
#' @param net network from make_cg_network()
#' @param tooltip optional tooltip spec from cg_tooltip()
#' @param row_label,col_label axis super labels
#' @param tile_colors c(positive, negative) colours
#' @param row_order,col_order initial order: "clust", "rank" (sum),
#'   "rankvar" (variance) or "alpha".
#' @param ini_view e.g. list(N_row_sum = 20)
#' @param opacity_scale "linear" or "log"
#' @param input_domain max |value| mapped to full opacity (0 = auto)
#' @param tile_size fixed tile size in px (NULL/0 = fit the matrix to the
#'   frame, Clustergrammer's default). Large matrices then scroll.
#' @param animate FALSE = no D3 transitions (faster on large matrices)
#' @param ... further Clustergrammer.js arguments (see docs)
clustergrammer <- function(net,
                           tooltip = NULL,
                           row_label = NULL,
                           col_label = NULL,
                           tile_colors = c("#FF0000", "#1C86EE"),
                           row_order = "clust",
                           col_order = "clust",
                           ini_view = NULL,
                           opacity_scale = "linear",
                           input_domain = 0,
                           about = NULL,
                           sidebar_width = 160,
                           ini_expand = FALSE,
                           tile_size = NULL,
                           animate = TRUE,
                           ...) {
  ok <- c("clust", "rank", "rankvar", "alpha")
  row_order <- match.arg(row_order, ok)
  col_order <- match.arg(col_order, ok)
  opts <- list(
    tile_colors   = I(tile_colors),
    row_order     = row_order,
    col_order     = col_order,
    opacity_scale = opacity_scale,
    input_domain  = input_domain,
    sidebar_width = sidebar_width,
    ini_expand    = ini_expand,
    make_modals   = TRUE,
    tile_size     = if (is.null(tile_size)) 0 else as.numeric(tile_size),
    animate       = isTRUE(animate),
    ...
  )
  # Clustergrammer only shows super labels when both are given
  if (!is.null(row_label) && !is.null(col_label)) {
    opts$row_label <- row_label
    opts$col_label <- col_label
  }
  if (!is.null(ini_view)) opts$ini_view <- ini_view
  if (!is.null(about)) opts$about <- about

  payload <- list(network = net, options = opts)
  if (!is.null(tooltip)) payload$tooltip <- tooltip

  json <- jsonlite::toJSON(payload, auto_unbox = TRUE, digits = NA,
                           na = "null", null = "null")
  structure(as.character(json), class = "cg_payload")
}

#' Tooltip spec (rendered by cg.html)
#'
#' @param net network (used for the row/col display names)
#' @param values named list of numeric matrices (same dim as input matrix)
#' @param status optional factor/character matrix (e.g. "not tested")
#' @param row_info,col_info optional named lists of vectors
cg_tooltip <- function(net, values = list(), status = NULL,
                       row_info = NULL, col_info = NULL) {
  rows <- vapply(net$row_nodes, `[[`, "", "name")
  cols <- vapply(net$col_nodes, `[[`, "", "name")
  tt <- list(rows = I(rows), cols = I(cols))
  if (length(values)) {
    tt$values <- lapply(values, function(m) {
      m <- unname(as.matrix(m)); m[!is.finite(m)] <- NA; m
    })
  }
  if (!is.null(status)) {
    f <- factor(as.vector(status))
    tt$status <- matrix(as.integer(f), nrow = nrow(status))
    tt$status_levels <- I(levels(f))
  }
  if (!is.null(row_info)) tt$row_info <- lapply(row_info, function(v) I(as.character(v)))
  if (!is.null(col_info)) tt$col_info <- lapply(col_info, function(v) I(as.character(v)))
  tt
}
