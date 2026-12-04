# ==============================================================================
# dnt_curve.R  -  dose-response curves for the ComplexHeatmap popover (issue #5)
#
# For one heatmap cell (compound + stage + endpoint) draw the fitted curves of
# the endpoint and of ALL its cytotoxicity reference endpoints
# (pf_data$endpoint$ref_map, as used for the Selectivity Ratio).
#
# Fitted curves only (pf_data, no database):
#   CurveP : processed curve  (doses / responses)      solid line + points
#   Hill   : vmax / (1 + (k / x)^n), 100 points         dashed line
#   BMR    : dotted horizontal line, BMC: vertical tick (per curve)
# The model chosen in the sidebar is drawn thicker. Raw measured points are
# in the DNT-DIVER database only and are not shown.
#
#   cd  <- dnt_curve_data(pf_data, compound, batch, endpoint)
#   p   <- dnt_curve_plot(cd, model = "curvep")
#   tag <- dnt_curve_img(p)            # <img src="data:image/png;base64,...">
#
# Packages: dplyr, ggplot2, base64enc (ragg optional)
# ==============================================================================

.parse_pg_array <- function(s) {
  if (is.null(s) || length(s) == 0 || is.na(s)) return(numeric(0))
  v <- strsplit(gsub("[{}]", "", s), ",", fixed = TRUE)[[1]]
  suppressWarnings(as.numeric(v))
}

# lowest BMC first, as DNT-DIVER does when there are up and down fits
.one_fit <- function(df) {
  if (nrow(df) == 0) return(df)
  df[order(is.na(df$bmd), df$bmd), , drop = FALSE][1, , drop = FALSE]
}

#' Reference (cytotoxicity) endpoint ids for an endpoint
dnt_ref_endpoints <- function(pf_data, endpoint) {
  rm <- pf_data$endpoint$ref_map
  if (is.null(rm)) return(integer(0))
  i <- match(endpoint, rm$endpoint)
  if (is.na(i)) integer(0) else setdiff(as.integer(rm$cytotox_ctrl[[i]]), endpoint)
}

# endpoint table incl. reference endpoints that are not heatmap columns
.endpoint_df <- function(pf_data) {
  e <- pf_data$endpoint$df
  if (!is.null(pf_data$endpoint$ref_df)) {
    e <- dplyr::bind_rows(e, pf_data$endpoint$ref_df[!pf_data$endpoint$ref_df$id %in% e$id, ])
  }
  e
}

#' Curve data for one cell
#'
#' @param compound compound id
#' @param batch    batch (stage) NAME of the heatmap row, or NA (compound in
#'                 one stage only) -> use any of `batches`
#' @param endpoint endpoint id of the clicked column
#' @param batches  batch ids selected for the heatmap
#' @return list(curves = data.frame(curve, model, x, y), points (CurveP),
#'   marks = data.frame(curve, model, bmr, bmc), unit, compound, endpoint,
#'   n_ref, message)
dnt_curve_data <- function(pf_data, compound, batch, endpoint,
                           batches = pf_data$batch$df$id) {
  bid <- if (!is.null(batch) && !is.na(batch) && nzchar(batch)) {
    pf_data$batch$df$id[pf_data$batch$df$name == batch]
  } else batches

  edf  <- .endpoint_df(pf_data)
  refs <- dnt_ref_endpoints(pf_data, endpoint)
  eps  <- c(endpoint, refs)
  ename <- function(id) {
    r <- edf[match(id, edf$id), ]
    ifelse(is.na(r$name), paste("endpoint", id), r$name)
  }
  label <- c(ename(endpoint), paste0(ename(refs), " (cytotox ref)"))
  # same name twice (e.g. two "cell viability" refs) -> add provider
  if (anyDuplicated(label)) {
    pr <- edf$provider[match(eps, edf$id)]
    label <- ifelse(duplicated(label) | duplicated(label, fromLast = TRUE),
                    paste0(label, " [", pr, "]"), label)
  }

  pick <- function(tab, ep) {
    tab[tab$compound == compound & tab$endpoint == ep & tab$batch %in% bid, , drop = FALSE]
  }

  curves <- list(); points <- list(); marks <- list(); units <- character(0)
  for (k in seq_along(eps)) {
    ep <- eps[k]; lab <- label[k]

    cp <- .one_fit(pick(pf_data$curvep, ep))
    if (nrow(cp) == 1) {
      x <- .parse_pg_array(cp$doses); y <- .parse_pg_array(cp$responses)
      ok <- is.finite(x) & is.finite(y) & x > 0
      if (any(ok)) {
        points[[length(points) + 1]] <- data.frame(curve = lab, model = "CurveP",
                                                   x = x[ok], y = y[ok])
        curves[[length(curves) + 1]] <- data.frame(curve = lab, model = "CurveP",
                                                   x = x[ok], y = y[ok])
      }
      marks[[length(marks) + 1]] <- data.frame(curve = lab, model = "CurveP",
        bmr = if (cp$direction == 1) abs(cp$bmr) else -abs(cp$bmr), bmc = cp$bmd)
      units <- c(units, cp$unit)
    }

    hl <- .one_fit(pick(pf_data$hill, ep))
    if (nrow(hl) == 1 && all(is.finite(c(hl$par_vmax, hl$par_k, hl$par_n)))) {
      rng <- if (length(points) && any(points[[length(points)]]$curve == lab)) {
        range(points[[length(points)]]$x)
      } else if (is.finite(hl$par_k) && hl$par_k > 0) {
        hl$par_k * c(1e-2, 1e2)
      } else c(1e-3, 1e2)
      xs <- 10^seq(log10(rng[1]), log10(rng[2]), length.out = 100)
      curves[[length(curves) + 1]] <- data.frame(
        curve = lab, model = "Hill", x = xs,
        y = hl$par_vmax / (1 + (hl$par_k / xs)^hl$par_n))
      marks[[length(marks) + 1]] <- data.frame(curve = lab, model = "Hill",
        bmr = if (hl$direction == 1) abs(hl$bmr) else -abs(hl$bmr), bmc = hl$bmd)
      units <- c(units, hl$unit)
    }
  }

  cmp <- pf_data$compound$df[match(compound, pf_data$compound$df$id), ]
  out <- list(
    curves = if (length(curves)) do.call(rbind, curves) else NULL,
    points = if (length(points)) do.call(rbind, points) else NULL,
    marks  = if (length(marks))  do.call(rbind, marks)  else NULL,
    unit   = {
      u <- stats::na.omit(units)
      if (length(u)) u[1] else if (grepl("ug/mL", cmp$group, fixed = TRUE)) "ug/mL" else "uM"
    },
    compound = paste0(cmp$name, if (!is.null(batch) && !is.na(batch) && nzchar(batch))
                                  paste0(" (", batch, ")") else ""),
    endpoint = ename(endpoint),
    curve_levels = label,
    n_ref = length(refs),
    message = NULL
  )
  if (is.null(out$curves)) out$message <- "Not tested - no curve"
  out
}

#' ggplot of the curves
#' @param model "curvep" or "hill": the sidebar model, drawn thicker
dnt_curve_plot <- function(cd, model = "curvep", base_size = 10) {
  if (!is.null(cd$message)) return(NULL)
  cols <- c("#1F3B73", "#E66101", "#D7191C", "#7B3294", "#1A9641", "#A6611A",
            "#0571B0", "#CA0020")
  lv <- cd$curve_levels
  pal <- stats::setNames(rep(cols, length.out = length(lv)), lv)
  sel <- if (identical(model, "hill")) "Hill" else "CurveP"

  cur <- cd$curves
  cur$curve <- factor(cur$curve, lv)
  cur$lw <- ifelse(cur$model == sel, 1.1, 0.5)
  pts <- cd$points
  if (!is.null(pts)) pts$curve <- factor(pts$curve, lv)
  mk <- cd$marks
  if (!is.null(mk)) {
    mk$curve <- factor(mk$curve, lv)
    mk <- mk[mk$model == sel | !any(mk$model == sel), , drop = FALSE]
  }
  bmr <- if (!is.null(mk)) unique(mk[is.finite(mk$bmr), c("curve", "bmr")]) else NULL
  bmc <- if (!is.null(mk)) mk[is.finite(mk$bmc) & mk$bmc > 0, , drop = FALSE] else NULL

  xr <- range(cur$x[cur$x > 0])
  yr <- range(c(cur$y, if (!is.null(bmr)) bmr$bmr), na.rm = TRUE)
  ytick <- yr[1] - 0.04 * diff(yr)

  p <- ggplot2::ggplot(cur, ggplot2::aes(x, y, colour = curve)) +
    ggplot2::geom_line(ggplot2::aes(linetype = model, linewidth = lw)) +
    ggplot2::scale_linewidth_identity() +
    ggplot2::scale_linetype_manual(values = c(CurveP = "solid", Hill = "22"),
                                   name = NULL) +
    ggplot2::scale_colour_manual(values = pal, name = NULL, drop = FALSE)
  if (!is.null(pts)) {
    p <- p + ggplot2::geom_point(data = pts, size = 1.4, show.legend = FALSE)
  }
  if (!is.null(bmr) && nrow(bmr)) {
    p <- p + ggplot2::geom_hline(data = bmr, ggplot2::aes(yintercept = bmr, colour = curve),
                                 linetype = "dotted", linewidth = 0.4, show.legend = FALSE)
  }
  if (!is.null(bmc) && nrow(bmc)) {
    p <- p + ggplot2::geom_segment(
      data = bmc, ggplot2::aes(x = bmc, xend = bmc, y = ytick, yend = ytick + 0.08 * diff(yr),
                               colour = curve),
      linewidth = 1, inherit.aes = FALSE, show.legend = FALSE)
  }

  bmc_txt <- if (!is.null(bmc) && nrow(bmc)) {
    paste0(sel, " BMC: ", paste(sprintf("%s %s", signif(bmc$bmc, 3), cd$unit),
                                collapse = " | "))
  } else paste(sel, "BMC: none (not active)")

  p +
    ggplot2::scale_x_log10(labels = function(v) format(v, drop0trailing = TRUE,
                                                       scientific = FALSE, trim = TRUE)) +
    ggplot2::labs(x = paste0("Concentration (", cd$unit, ")"),
                  y = "Normalized response",
                  title = cd$compound,
                  subtitle = paste0(cd$endpoint,
                                    if (cd$n_ref == 0) "  -  no cytotoxicity reference" else ""),
                  caption = bmc_txt) +
    ggplot2::theme_bw(base_size = base_size) +
    ggplot2::theme(legend.position = "bottom", legend.box = "vertical",
                   legend.margin = ggplot2::margin(0, 0, 0, 0),
                   legend.spacing.y = ggplot2::unit(0, "pt"),
                   legend.key.height = ggplot2::unit(10, "pt"),
                   legend.text = ggplot2::element_text(size = base_size - 1.5),
                   plot.title = ggplot2::element_text(size = base_size + 1, face = "bold"),
                   plot.subtitle = ggplot2::element_text(size = base_size - 0.5),
                   plot.caption = ggplot2::element_text(hjust = 0, size = base_size - 1.5)) +
    ggplot2::guides(colour = ggplot2::guide_legend(ncol = 1, order = 1),
                    linetype = ggplot2::guide_legend(order = 2,
                      override.aes = list(colour = "grey30")))
}

#' Inline PNG <img> of a ggplot (2x resolution for sharp display)
dnt_curve_img <- function(p, width = 460, height = 340, res = 2) {
  f <- tempfile(fileext = ".png")
  on.exit(unlink(f))
  dev <- if (requireNamespace("ragg", quietly = TRUE)) ragg::agg_png else grDevices::png
  dev(f, width = width * res, height = height * res, res = 72 * res)
  print(p)
  grDevices::dev.off()
  htmltools::tags$img(
    src = paste0("data:image/png;base64,", base64enc::base64encode(f)),
    width = width, height = height, style = "display:block; max-width:100%;",
    alt = "dose-response curve")
}

#' HTML block for the popover: plot, or a message
dnt_curve_html <- function(pf_data, compound, batch, endpoint, batches,
                           model = "curvep", width = 460, height = NULL) {
  cd <- dnt_curve_data(pf_data, compound, batch, endpoint, batches)
  if (!is.null(cd$message)) {
    return(htmltools::div(class = "text-muted fst-italic mt-1", cd$message))
  }
  n_leg <- length(unique(cd$curves$curve))
  if (is.null(height)) height <- 260 + 16 * n_leg
  dnt_curve_img(dnt_curve_plot(cd, model), width = width, height = height)
}
