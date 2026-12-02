# ==============================================================================
# dnt_data.R
#
# DNT-DIVER specific glue: pf_data -> Clustergrammer payload.
#
# - dnt_heatmap_long()  verbatim copy of getHeatmapData() from
#                       dnt-diver/R/modules/heatmap_functions.R
# - dnt_colors()        default DNT-DIVER category palettes (get_color_init.R)
#                       or colours taken from the app's color_palettes()
# - dnt_cg_payload()    everything needed by renderCg()
#
# Dependencies: dplyr, tidyr, stringr, scales (all already used by DNT-DIVER)
# ==============================================================================

# ------------------------------------------------------------------------------
# Copy of getHeatmapData() (dnt-diver/R/modules/heatmap_functions.R:55)
# Value = log10(metric); NA = tested, not significant; -999 = not tested
# ------------------------------------------------------------------------------
dnt_heatmap_long <- function(pf_data,
                             compound, endpoint, batch, model, metric,
                             not_tested_value = -999,
                             min_log10sr = 0) {

  df <- if (model == "hill") pf_data$hill else pf_data$curvep

  df <- df |>
    dplyr::filter(
      compound %in% .env$compound,
      endpoint %in% .env$endpoint,
      batch %in% .env$batch
    ) |>
    # Keep lowest BMD if there are fits for both up and down
    dplyr::group_by(compound, endpoint, batch) |>
    dplyr::arrange(bmd, .by_group = TRUE) |>
    dplyr::slice(1) |>
    dplyr::ungroup() |>
    dplyr::rename(dplyr::all_of(c(value = metric))) |>
    dplyr::select(compound, endpoint, batch, value) |>
    dplyr::mutate(value = log10(value))

  if (metric == "selectivity_ratio") {
    df <- df |>
      dplyr::mutate(value = dplyr::if_else(value > min_log10sr, value, NA_real_))
  }

  dup_compounds <- df |>
    dplyr::filter(dplyr::n() > 1, .by = c(compound, endpoint)) |>
    dplyr::distinct(compound) |>
    dplyr::pull()

  out <- dplyr::cross_join(
    tibble::tibble(compound = setdiff(compound, dup_compounds)),
    tibble::tibble(endpoint = endpoint)
  ) |>
    dplyr::mutate(batch = NA_integer_, value = not_tested_value) |>
    dplyr::rows_update(
      df |> dplyr::filter(!compound %in% dup_compounds) |> dplyr::select(-batch),
      by = c("compound", "endpoint")
    )

  if (length(dup_compounds) > 0) {
    df <- df |> dplyr::filter(compound %in% dup_compounds)
    out <- out |>
      dplyr::bind_rows(
        df |>
          dplyr::distinct(compound, batch) |>
          dplyr::cross_join(tibble::tibble(endpoint = endpoint)) |>
          dplyr::mutate(value = not_tested_value) |>
          dplyr::rows_update(df, by = c("compound", "endpoint", "batch"))
      )
  }

  out |>
    dplyr::left_join(
      pf_data$batch$df |> dplyr::select(id, name),
      by = dplyr::join_by(batch == id)
    ) |>
    dplyr::rename(tag = name) |>
    dplyr::select(compound, endpoint, value, tag)
}

# ------------------------------------------------------------------------------
# Default DNT-DIVER colours (reproduces get_color_init.R + palette.R defaults)
# Returns list(compound, tag, dataset, KNDP, eKNDP) of named colour vectors.
# In DNT-DIVER pass color_palettes() instead: dnt_colors(from = color_palettes())
# ------------------------------------------------------------------------------
dnt_colors <- function(pf_data, from = NULL) {
  if (!is.null(from)) {
    pick <- function(x) x$colors
    return(list(
      compound = pick(from$compound), tag = pick(from$tag),
      dataset = pick(from$dataset), KNDP = pick(from$KNDP),
      eKNDP = pick(from$eKNDP)
    ))
  }

  grad <- function(cols, n) scales::pal_gradient_n(cols)(seq(0, 1, length.out = n))
  trim1 <- function(cols) cols[2:(length(cols) - 1)]

  # dichromat::colorschemes (hard-coded to avoid the dependency)
  BrowntoBlue.12 <- c("#331A00", "#663000", "#996136", "#CC9B7A", "#D9AF98",
                      "#F2DACE", "#CCFDFF", "#99F8FF", "#66F0FF", "#33E4FF",
                      "#00AACC", "#007A99")
  BluetoOrange.12 <- c("#002BFF", "#1A66FF", "#3399FF", "#66CCFF", "#99EEFF",
                       "#CCFFFF", "#FFFFCC", "#FFEE99", "#FFCC66", "#FF9933",
                       "#FF661A", "#FF2B00")

  cdf <- pf_data$compound$df
  edf <- pf_data$endpoint$df

  # compound group: Viridis option H, begin 0.1, end 0.9
  g <- sort(unique(stats::na.omit(cdf$group)))
  compound <- stats::setNames(
    scales::pal_viridis(option = "H", begin = 0.1, end = 0.9)(length(g)), g)

  # tags
  t <- sort(unique(stats::na.omit(cdf$tag)))
  tag_map <- c("Assay Control" = "#ffe7ba", "Positive Control" = "#EE7621",
               "Prior NT/DNT evidence" = "#EE7621", "Negative Control" = "#636363",
               "No prior NT/DNT evidence" = "#636363", "Schedule 1" = "#228b22")
  tag <- stats::setNames(ifelse(t %in% names(tag_map), tag_map[t], "#DDDDDD"), t)

  # dataset: Brewer div Spectral, direction -1, trim 1
  ds <- unique(paste(edf$provider, edf$dataset))
  ds <- ds[order(tolower(ds))]
  dataset <- stats::setNames(
    grad(trim1(scales::pal_brewer("div", "Spectral", direction = -1)(11)),
         length(ds)), ds)

  kndp_order <- c("Proliferation", "Apoptosis", "Migration", "Differentiation",
                  "Neurite Outgrowth", "Neurite Maturation", "Synaptogenesis",
                  "Network Formation", "Neurobehavior", "Neurodegeneration",
                  "Multiple", "Malformation", "Regeneration", "Mortality")
  k <- unique(stats::na.omit(edf$KNDP))
  k <- k[order(match(k, kndp_order))]
  KNDP <- stats::setNames(grad(trim1(BrowntoBlue.12), length(k)), k)

  ekndp_order <- c(
    "Cytotoxicity", "Viability", "HCI hNP1 Proliferation", "NPC1 Proliferation",
    "HCI hNP1 Apoptosis", "UKN2 NCC Migration", "NPC2a Radial Glia Migration",
    "NPC2b Neuron Migration", "NPC2c Oligo Migration",
    "NPC3 Neuron Differentiation", "NPC5 Oligo Differentiation",
    "HCI iCellGluta Initiation", "HCI Cortical Initiation",
    "NCATS Cortical Initiation", "NCATS Motor Initiation", "UKN4 CNS Initiation",
    "UKN5 PNS Initiation", "CDI GABA&Gluta Initiation", "NPC4 Neurite Outgrowth",
    "HCI Cortical Maturation", "HCI Cortical Synapses",
    "MEA Dev Network Formation", "TDP-43 Protein Accumulation",
    "LDTT Locomotor Activity", "Zebrafish Embryonic Development",
    "Planaria Regeneration", "Planaria Behavior")
  e <- unique(stats::na.omit(edf$eKNDP))
  e <- e[order(match(e, ekndp_order))]
  eKNDP <- stats::setNames(grad(rev(trim1(BluetoOrange.12)), length(e)), e)

  list(compound = compound, tag = tag, dataset = dataset,
       KNDP = KNDP, eKNDP = eKNDP)
}

#' DNT palettes in the structure DNT-DIVER's color_palettes() returns
#' (list(<name> = list(colors = named vector))). In DNT-DIVER itself just pass
#' color_palettes() instead.
dnt_color_palettes <- function(pf_data) {
  cols <- dnt_colors(pf_data)
  # bmc: Brewer div RdYlBu, direction -1, trim 1 (11 colours -> 9)
  bmc <- scales::pal_brewer("div", "RdYlBu", direction = -1)(11)
  bmc <- bmc[2:10]
  # sr: Brewer seq Reds, direction -1, trim 1 (9 colours -> 7)
  sr <- scales::pal_brewer("seq", "Reds", direction = -1)(9)
  sr <- sr[2:8]
  list(
    compound = list(colors = cols$compound),
    tag      = list(colors = cols$tag),
    dataset  = list(colors = cols$dataset),
    KNDP     = list(colors = cols$KNDP),
    eKNDP    = list(colors = cols$eKNDP),
    bmc      = list(colors = bmc),
    sr       = list(colors = sr)
  )
}

# ------------------------------------------------------------------------------
# Choices helpers (stage filtering, like get_choices() in DNT-DIVER)
# ------------------------------------------------------------------------------
dnt_compounds_in_stage <- function(pf_data, batch) {
  ids <- pf_data$compound$batch_map |>
    dplyr::filter(batch %in% .env$batch) |>
    dplyr::pull(id) |> unique()
  intersect(pf_data$compound$df$id, ids)
}

dnt_endpoints_in_stage <- function(pf_data, batch) {
  ids <- pf_data$endpoint$batch_map |>
    dplyr::filter(batch %in% .env$batch) |>
    dplyr::pull(id) |> unique()
  pf_data$endpoint$df |>
    dplyr::filter(fit, id %in% ids) |>
    dplyr::pull(id)
}

# ------------------------------------------------------------------------------
# Main: DNT selection -> Clustergrammer payload
# ------------------------------------------------------------------------------

#' Shared DNT matrix used by all three heatmap libraries
#'
#' @param compound,endpoint,batch integer ids (as in DNT-DIVER heatmap tab)
#' @param model "curvep" or "hill"
#' @param metric "bmd" or "selectivity_ratio"
#' @param endpoint_grouping "dataset" or "group" (Key Process)
#' @param colors list from dnt_colors() (used for the initial row/col order)
#' @param drop_empty drop compounds/endpoints without any significant value
#' @param endpoint_shorten,endpoint_prefix same meaning as in DNT-DIVER
#' @return list(logv, status, cinfo, einfo, row_labels, col_labels, unit,
#'   hovertext, model, metric, endpoint_grouping) or list(message = "...")
#'   logv   = log10(BMC or SR), NA = not tested OR not significant
#'   status = "active" / "not significant" / "not tested"
dnt_matrix <- function(pf_data, compound, endpoint, batch,
                       model = "curvep", metric = "bmd",
                       endpoint_grouping = "dataset",
                       colors = dnt_colors(pf_data),
                       drop_empty = FALSE,
                       endpoint_shorten = TRUE, endpoint_prefix = FALSE,
                       not_tested_value = -999) {

  if (metric == "selectivity_ratio") {
    endpoint <- setdiff(endpoint,
                        pf_data$endpoint$df$id[pf_data$endpoint$df$is_ref])
  }
  if (length(compound) == 0 || length(endpoint) == 0) {
    return(list(message = "Select at least one compound and endpoint"))
  }

  long <- dnt_heatmap_long(pf_data, compound, endpoint, batch, model, metric,
                           not_tested_value)

  wide <- long |>
    tidyr::pivot_wider(names_from = endpoint, values_from = value)
  logv <- data.matrix(wide |> dplyr::select(-c(compound, tag)))

  # ---- row (compound) info -------------------------------------------------
  cinfo <- wide |>
    dplyr::select(id = compound, batch = tag) |>
    dplyr::left_join(pf_data$compound$df, by = dplyr::join_by(id)) |>
    dplyr::mutate(
      label = dplyr::if_else(is.na(batch), name, stringr::str_c(name, " (", batch, ")")),
      group = dplyr::coalesce(group, "Unknown"),
      tag = dplyr::coalesce(tag, "None")
    )

  # ---- column (endpoint) info ----------------------------------------------
  einfo <- pf_data$endpoint$df[match(as.integer(colnames(logv)),
                                     pf_data$endpoint$df$id), ]
  einfo$label <- if (endpoint_shorten) einfo$short_name else einfo$name
  if (endpoint_prefix) {
    einfo$label <- if (endpoint_grouping == "dataset") {
      stringr::str_c(einfo$provider, "-", einfo$dataset, "-", einfo$label)
    } else {
      stringr::str_c(einfo$KNDP, "-", einfo$eKNDP, "-", einfo$label)
    }
  }
  einfo$dataset_id <- paste(einfo$provider, einfo$dataset)

  # Initial order: compound group then name, like DNT-DIVER split order
  ro <- order(match(cinfo$group, names(colors$compound)), tolower(cinfo$name),
              match(cinfo$batch, c("Pilot", "Phase 1", "Phase 2", "Phase 3"),
                    nomatch = 0))
  co <- if (endpoint_grouping == "dataset") {
    order(match(einfo$dataset_id, names(colors$dataset)), tolower(einfo$name))
  } else {
    order(match(einfo$KNDP, names(colors$KNDP)),
          match(einfo$eKNDP, names(colors$eKNDP)), tolower(einfo$name))
  }
  logv <- logv[ro, co, drop = FALSE]
  cinfo <- cinfo[ro, ]
  einfo <- einfo[co, ]

  # ---- status --------------------------------------------------------------
  not_tested <- !is.na(logv) & logv == not_tested_value
  logv[not_tested] <- NA
  status <- ifelse(not_tested, "not tested",
                   ifelse(is.na(logv), "not significant", "active"))
  dim(status) <- dim(logv)

  if (drop_empty) {
    keep_r <- rowSums(status == "active") > 0
    keep_c <- colSums(status == "active") > 0
    if (!any(keep_r) || !any(keep_c)) {
      return(list(message = "No significant values for this selection"))
    }
    logv <- logv[keep_r, keep_c, drop = FALSE]
    status <- status[keep_r, keep_c, drop = FALSE]
    cinfo <- cinfo[keep_r, ]
    einfo <- einfo[keep_c, ]
  }

  row_labels <- make.unique(stringr::str_trunc(cinfo$label, 75, "center"), sep = " ~")
  col_labels <- make.unique(stringr::str_trunc(einfo$label, 45, "center"), sep = " ~")
  dimnames(logv) <- dimnames(status) <- list(row_labels, col_labels)

  # Botanicals (ug/mL) are dosed by mass, everything else in uM
  unit <- ifelse(grepl("ug/mL", cinfo$group, fixed = TRUE), "ug/mL", "uM")

  # Plain-text hover text (used by heatmaply), same content as Clustergrammer
  metric_label <- if (metric == "bmd") "BMC" else "Selectivity Ratio"
  val <- ifelse(is.na(logv), "NA", signif(10^logv, 4))
  val_txt <- if (metric == "bmd") paste(val, rep(unit, ncol(logv))) else val
  hovertext <- matrix(paste0(
    "Compound: ", rep(cinfo$label, ncol(logv)),
    "<br>CASRN: ", rep(cinfo$casrn, ncol(logv)),
    "<br>Group: ", rep(cinfo$group, ncol(logv)),
    "<br>Endpoint: ", rep(einfo$name, each = nrow(logv)),
    "<br>Dataset: ", rep(einfo$dataset_id, each = nrow(logv)),
    "<br>Status: ", status,
    "<br>", metric_label, ": ", val_txt
  ), nrow = nrow(logv), dimnames = dimnames(logv))

  list(
    logv = logv, status = status, cinfo = cinfo, einfo = einfo,
    row_labels = row_labels, col_labels = col_labels, unit = unit,
    hovertext = hovertext, model = model, metric = metric,
    endpoint_grouping = endpoint_grouping,
    info = list(n_row = nrow(logv), n_col = ncol(logv),
                n_active = sum(status == "active"),
                n_not_tested = sum(status == "not tested"))
  )
}

#' Clustergrammer payload for DNT data
#'
#' @param impute "median" (same as current DNT-DIVER heatmap clustering) or
#'   "zero" (no activity = no potency/selectivity)
#' @return list(payload = cg_payload, net, info, ...) or list(message = "...")
dnt_cg_payload <- function(pf_data, compound, endpoint, batch,
                           model = "curvep", metric = "bmd",
                           endpoint_grouping = "dataset",
                           colors = dnt_colors(pf_data),
                           dist_type = "euclidean", linkage = "average",
                           impute = "median", drop_empty = FALSE,
                           endpoint_shorten = TRUE, endpoint_prefix = FALSE,
                           views = TRUE,
                           not_tested_value = -999,
                           d = NULL,
                           tile_size = NULL, animate = TRUE) {

  if (is.null(d)) {
    d <- dnt_matrix(pf_data, compound, endpoint, batch, model, metric,
                    endpoint_grouping, colors, drop_empty,
                    endpoint_shorten, endpoint_prefix, not_tested_value)
  }
  if (!is.null(d$message)) return(d)

  logv <- d$logv; status <- d$status; cinfo <- d$cinfo; einfo <- d$einfo
  not_tested <- status == "not tested"

  # Display: Clustergrammer opacity = |value|, so we need "bigger = stronger".
  #   BMC : log10(upper / BMC), upper = 10^ceiling(max log10 BMC)
  #         -> lower BMC (more potent) = darker; max BMC still > 0
  #   SR  : log10(SR) (> 0 only, as in DNT-DIVER)
  if (all(is.na(logv))) {
    disp <- logv
    disp[] <- 0
    upper <- NA
  } else if (metric == "bmd") {
    upper <- ceiling(max(logv, na.rm = TRUE))
    if (upper == max(logv, na.rm = TRUE)) upper <- upper + 1
    disp <- upper - logv
  } else {
    upper <- NA
    disp <- logv
  }

  # Clustering matrix (same idea as DNT-DIVER: not tested & not significant
  # treated the same, then imputed)
  clus <- disp
  if (impute == "zero") clus[is.na(clus)] <- 0

  row_cats <- list(`Compound Group` = cinfo$group, `Compound Tag` = cinfo$tag)
  col_cats <- if (endpoint_grouping == "dataset") {
    list(`Endpoint Group` = einfo$dataset_id)
  } else {
    list(KNDP = einfo$KNDP, `e-KNDP` = einfo$eKNDP)
  }

  cat_colors <- list(
    `Compound Group` = colors$compound,
    `Compound Tag`   = c(colors$tag, None = "#FFFFFF"),
    `Endpoint Group` = colors$dataset,
    KNDP             = colors$KNDP,
    `e-KNDP`         = colors$eKNDP
  )

  net <- make_cg_network(
    disp,
    row_cats = row_cats, col_cats = col_cats, cat_colors = cat_colors,
    mat_cluster = clus, impute = if (impute == "zero") 0 else "median",
    grey = not_tested,
    dist_type = dist_type, linkage = linkage, views = views
  )

  # ---- tooltip -------------------------------------------------------------
  metric_label <- if (metric == "bmd") "BMC" else "Selectivity Ratio"
  values <- list()
  values[[metric_label]] <- 10^logv
  values[[paste0("log10 ", metric_label)]] <- logv
  tt <- cg_tooltip(
    net,
    values = values,
    status = status,
    row_info = list(Group = cinfo$group, Tag = cinfo$tag,
                    `BMC unit` = d$unit,
                    CASRN = cinfo$casrn, DTXSID = cinfo$dtxsid_unique),
    col_info = c(
      list(Endpoint = einfo$name, Dataset = einfo$dataset_id),
      if (endpoint_grouping != "dataset") list(KNDP = einfo$KNDP, `e-KNDP` = einfo$eKNDP)
    )
  )

  model_label <- if (model == "hill") "Hill" else "CurveP"
  about <- if (metric == "bmd") {
    sprintf(paste(
      "%s BMC. Colour = log10(%s / BMC): darker red = more potent.",
      "Grey = not tested, white = not significant."), model_label,
      format(10^upper, big.mark = ","))
  } else {
    sprintf(paste(
      "%s Selectivity Ratio. Colour = log10(SR) (> 0 only).",
      "Grey = not tested, white = not significant / SR <= 1."), model_label)
  }

  # Re-build only the JSON (no re-clustering) when display options change
  make_payload <- function(tile_size = NULL, animate = TRUE) {
    clustergrammer(
      net, tooltip = tt,
      row_label = "Compound", col_label = "Endpoint",
      tile_colors = c("#C62828", "#1565C0"),
      about = about,
      tile_size = tile_size, animate = animate
    )
  }

  list(
    payload = make_payload(tile_size, animate),
    make_payload = make_payload,
    net = net,
    compound_info = cinfo,
    endpoint_info = einfo,
    info = c(d$info, list(upper = upper))
  )
}
