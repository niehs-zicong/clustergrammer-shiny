# ==============================================================================
# dnt_heatmap_functions.R
#
# VERBATIM COPY of dnt-diver/R/modules/heatmap_functions.R (the static
# ComplexHeatmap used by DNT-DIVER's "Integrative Analysis" tab), so that the
# InteractiveComplexHeatmap demo shows exactly what DNT-DIVER draws today.
# Requires: dplyr, tidyr, stringr, ComplexHeatmap, circlize, grid
# Do not edit here - edit in dnt-diver.
# One LOCAL CHANGE (issue #5): processHeatmapData() also returns the ordered
# compound_info / endpoint_info (end of the function). Nothing else differs.
# ==============================================================================
suppressPackageStartupMessages({
  library(dplyr); library(tidyr); library(stringr); library(grid)
})

getHeatmap <- function(
    pf_data,
    compound, endpoint, batch, model, metric,
    # compound_group_colors, compound_tag_colors,
    # endpoint_colors, key_process_colors = NULL,
    # heatmap_colors,
    endpoint_grouping,
    color_palettes,
    legend_title = NULL, top_ha_title = NULL,
    compound_split = TRUE,
    compound_cluster = FALSE,
    endpoint_split = FALSE,
    endpoint_cluster = FALSE,
    endpoint_shorten = TRUE,
    endpoint_prefix = FALSE,
    not_tested_value = -999
) {

  df <- getHeatmapData(pf_data,
                       compound, endpoint, batch, model, metric,
                       not_tested_value)

  if (is.null(legend_title)) {
    legend_title <- paste0(
      ifelse(model == "hill", "Hill", "CurveP"),
      "\n",
      ifelse(metric == "bmd", "Log10(BMC)", "Log10(Selectivity Ratio)")
    )
  }

  if (is.null(top_ha_title)) {
    if (endpoint_grouping == "dataset") {
      top_ha_title <- "Endpoint Group"
    } else {
      top_ha_title <- paste0("Endpoint Associated Key\n",
                             "Neurodevelopmental Process (e-KNDP)")
    }
  }

  processHeatmapData(
    pf_data, df, metric,
    endpoint_grouping,
    color_palettes,
    # compound_group_colors, compound_tag_colors,
    # endpoint_colors, key_process_colors,
    # heatmap_colors,
    legend_title, top_ha_title,
    compound_split, compound_cluster,
    endpoint_split, endpoint_cluster,
    endpoint_shorten, endpoint_prefix,
    not_tested_value
  )
}

getHeatmapData <- function(pf_data,
                           compound, endpoint, batch, model, metric,
                           not_tested_value = -999,
                           min_log10sr = 0) {

  df <- if (model == "hill") pf_data$hill else pf_data$curvep

  df <- df |>
    filter(
      compound %in% .env$compound,
      endpoint %in% .env$endpoint,
      batch %in% .env$batch
    ) |>
    # Keep lowest BMD if there are fits for both up and down
    group_by(compound, endpoint, batch) |>
    arrange(bmd, .by_group = TRUE) |>
    slice(1) |>
    ungroup() |>
    # Rename input metric to "value"
    rename(all_of(c(value = metric))) |>
    select(compound, endpoint, batch, value) |>
    mutate(value = log10(value))

  # Only care about selectivity_ratio > 1 (log10(sr) > 0)
  if (metric == "selectivity_ratio") {
    df <- df |>
      mutate(value = if_else(value > min_log10sr, value, NA_real_))
  }

  # Identify compounds that have any duplicate endpoints
  dup_compounds <- df |>
    filter(n() > 1, .by = c(compound, endpoint)) |>
    distinct(compound) |>
    pull()

  # Non-duplicated compounds
  # Can ignore batch here since only one value per compound + endpoint
  out <- cross_join(
    tibble(compound = setdiff(compound, dup_compounds)),
    tibble(endpoint = endpoint)
  ) |>
    # No batch info, fill in missing data with not_tested_value
    mutate(
      batch = NA_integer_,
      value = not_tested_value
    ) |>
    # Replace existing data. NAs are important here because they indicate
    # non-significant results.
    rows_update(
      df |> filter(!compound %in% dup_compounds) |> select(-batch),
      by = c("compound", "endpoint")
    )

  # Duplicated compounds
  if (length(dup_compounds) > 0) {
    df <- df |> filter(compound %in% dup_compounds)
    out <- out |>
      bind_rows(
        df |>
          # Only keep existing compound + batch combinations
          distinct(compound, batch) |>
          cross_join(tibble(endpoint = endpoint)) |>
          # Fill in missing data with not_tested_value
          mutate(value = not_tested_value) |>
          # Replace existing data. NAs are important here because they indicate
          # non-significant results.
          rows_update(df, by = c("compound", "endpoint", "batch"))
      )
  }

  out |>
    left_join(
      pf_data$batch$df |> select(id, name),
      by = join_by(batch == id)
    ) |>
    rename(tag = name) |>
    select(compound, endpoint, value, tag)
}

processHeatmapData <- function(
    pf_data, df, metric,
    # compound_group_colors, compound_tag_colors,
    # endpoint_colors, key_process_colors = NULL,
    # heatmap_colors,
    endpoint_grouping,
    color_palettes,
    legend_title = "Legend\nTitle", top_ha_title = "Top\nTitle",
    compound_split = TRUE,
    compound_cluster = FALSE,
    endpoint_split = FALSE,
    endpoint_cluster = FALSE,
    endpoint_shorten = TRUE,
    endpoint_prefix = FALSE,
    not_tested_value = -999
) {

  not_tested_color      <- "grey80"
  not_significant_color <- "white"

  # Convert to matrix
  df <- df |>
    pivot_wider(names_from = endpoint, values_from = value)
  mat <- data.matrix(df |> select(-c(compound, tag)))
  rownames(mat) <- df |>
    replace_na(list(tag = "")) |>
    mutate(row = str_c(compound, tag, sep = "@")) |>
    pull(row)

  ########################################
  # Order/Clustering
  ########################################

  # Compound

  compound_info <- df |>
    select(id = compound, batch = tag) |>
    left_join(pf_data$compound$df, by = join_by(id)) |>
    mutate(label = if_else(is.na(batch),
                           name,
                           str_c(name, " (", batch, ")")))

  if (compound_split) {
    compound_info <- compound_info |>
      arrange(match(group, names(color_palettes$compound$colors)),
              tolower(name),
              match(batch,
                    c("Pilot", "Phase 1", "Phase 2", "Phase 3"),
                    nomatch = 0))
  } else {
    compound_info <- compound_info |>
      arrange(tolower(name),
              match(batch,
                    c("Pilot", "Phase 1", "Phase 2", "Phase 3"),
                    nomatch = 0))
  }

  # Endpoint

  endpoint_info <- pf_data$endpoint$df |>
    filter(id %in% colnames(mat))

  if (endpoint_shorten) {
    endpoint_info <- endpoint_info |>
      mutate(label = short_name)
  }

  if (endpoint_prefix) {
    if (endpoint_grouping != "dataset") {
      endpoint_info <- endpoint_info |>
        mutate(label = str_c(KNDP, "-", eKNDP, "-", label))
    } else {
      endpoint_info <- endpoint_info |>
        mutate(label = str_c(provider, "-", dataset, "-", label))
    }
  }

  if (endpoint_grouping != "dataset") {

    endpoint_info <- endpoint_info |>
      arrange(
        match(KNDP, names(color_palettes$KNDP$colors)),
        match(eKNDP, names(color_palettes$eKNDP$colors)),
        # Specify order for selectivity ratio reference endpoints
        match(
          name,
          c(
            "CCTE_Mundy_HCI_hNP1_Pro_ObjectCount(24h)",
            "IUF_NPC1_cytotoxicity_72hr",
            "IUF_NPC1_viability_72hr",
            "CCTE_Mundy_HCI_hNP1_CellTiter(24h)",
            "VIABILITY_UKN2(24 hr)",
            "NCC cell viability", # pilot
            "CNS cell viability", # pilot
            "PNS cell viability", # pilot
            "IUF_NPC2-5_cytotoxicity_72hr",
            "IUF_NPC2-5_cytotoxicity_120hr",
            "IUF_NPC2-5_cell_number_120hr",
            "IUF_NPC2-5_viability_120hr",
            "CCTE_Mundy_HCI_CDI_NOG_NeuronCount(48h)",
            "CCTE_Mundy_HCI_Cortical_NOG_NeuronCount(48h)",
            "Cortical_PDL_24h_20x4_numObj", # ncats
            "Motor_PDL_24h_20x4_numObj", # ncats
            "Cortical_PDL_48h_20x4_numObj", # ncats
            "Motor_PDL_48h_20x4_numObj", # ncats
            "CCTE_Mundy_HCI_Cortical_Synap&Neur_Matur_NeuronCount(120h)",
            "CCTE_Shafer_MEA_dev_AB(DIV12)",
            "CCTE_Shafer_MEA_dev_LDH(DIV12)",
            "percent of affected",
            "cell viability", # pilot
            "percent mortality 1dpf", # pilot
            "percent mortality 2dpf", # pilot
            "percent mortality 3dpf", # pilot
            "percent mortality 4dpf", # pilot
            "percent mortality 5dpf" # pilot
          )
        ),
        # For Zebrafish, sort by time
        ifelse(
          eKNDP == "LDTT Locomotor Activity",#@114hpf",
          match(
            str_sub(name, end = 3),
            c("L1@", "D1@", "L2@", "D2@", "D2-", "LD")
          ),
          1
        ),
        # Lastly, sort alphabetically
        tolower(name)
      )

  } else {

    endpoint_info <- endpoint_info |>
      mutate(color_id = str_c(provider, " ", dataset)) |>
      arrange(match(color_id, names(color_palettes$dataset$colors)),
              tolower(name))
  }

  # Order matrix to match info
  mat <- mat[order(match(str_split_i(rownames(mat), "@", 1),
                         compound_info$id),
                   match(str_split_i(rownames(mat), "@", 2),
                         c("Pilot", "Phase 1", "Phase 2", "Phase 3"),
                         nomatch = 0)),
             order(match(colnames(mat), endpoint_info$id)),
             drop = FALSE]

  # Don't attempt to cluster if all data is NA
  if (isTRUE(!any(is.finite(mat)))) {
    compound_cluster <- FALSE
    endpoint_cluster <- FALSE
  }

  # Create clustering matrix
  if (compound_cluster | endpoint_cluster) {
    mat_cluster <- mat
    # Treat not tested and not significant the same way for clustering
    mat_cluster[mat_cluster == not_tested_value] <- NA
    # Impute missing data for clustering
    idx <- !is.finite(mat_cluster)
    mat_cluster[idx] <- median(mat_cluster, na.rm = TRUE)
  }

  # Substance reorder
  if (compound_split) {
    split <- factor(compound_info$group,
                    levels = names(color_palettes$compound$colors))
    if (compound_cluster && nrow(mat_cluster) > 1) {
      for (group in unique(compound_info$group)) {
        idx <- which(compound_info$group == group)
        if (length(idx) > 1) {
          h <- hclust(dist(mat_cluster[idx, , drop = FALSE]))
          compound_info[idx, ] <- compound_info[idx[h$order], ]
          mat[idx, ] <- mat[idx[h$order], , drop = FALSE]
        }
      }
    }
  } else {
    split <- NULL
    if (compound_cluster && nrow(mat_cluster) > 1) {
      h <- hclust(dist(mat_cluster))
      compound_info <- compound_info[h$order, , drop = FALSE]
      mat <- mat[h$order, , drop = FALSE]
    }
  }

  # Endpoint reorder
  if (endpoint_grouping != "dataset") {
    split_groups <- if_else(endpoint_info$is_ref, "1", "2")
    column_split <- factor(split_groups, levels = c("1", "2"))
  } else if (endpoint_split) {
    column_split <- factor(endpoint_info$color_id,
                           levels = names(color_palettes$dataset$colors))
    if (endpoint_cluster && ncol(mat_cluster) > 1) {
      for (color_id in unique(endpoint_info$color_id)) {
        idx <- which(endpoint_info$color_id == color_id)
        if (length(idx) > 1) {
          h <- hclust(dist(t(mat_cluster[, idx, drop = FALSE])))
          endpoint_info[idx, ] <- endpoint_info[idx[h$order], ]
          mat[, idx] <- mat[, idx[h$order], drop = FALSE]
        }
      }
    }
  } else {
    column_split <- NULL
    if (endpoint_cluster && ncol(mat_cluster) > 1) {
      h <- hclust(dist(t(mat_cluster)))
      endpoint_info <- endpoint_info[h$order, , drop = FALSE]
      mat <- mat[, h$order, drop = FALSE]
    }
  }

  # Assign labels
  rownames(mat) <- compound_info |> pull(label) |> str_trunc(75, "center")
  colnames(mat) <- endpoint_info |> pull(label) |> str_trunc(45, "center")

  # Add no-break space after a delta (Δ)
  # rownames(mat) <- gsub("\u0394", "\u0394\u00a0", rownames(mat))

  ########################################
  # Heatmap colors
  ########################################

  if (metric == "bmd") {
    if (all(is.na(mat[mat > not_tested_value]))) {
      data_range <- c(-1, 1)
    } else {
      data_range <- range(mat[mat > not_tested_value], na.rm = TRUE)
    }
    heatmap_colors <- color_palettes$bmc$colors
  } else {
    if (all(is.na(mat[mat > not_tested_value]))) {
      data_range <- c(0, 1)
    } else {
      data_range <- c(0, max(mat[mat > not_tested_value], na.rm = TRUE))
    }
    heatmap_colors <- color_palettes$sr$colors
  }
  color_fun <- circlize::colorRamp2(
    c(not_tested_value,
      seq(data_range[1], data_range[2], length.out = length(heatmap_colors))),
    c(not_tested_color,
      rev(heatmap_colors))
  )

  ########################################
  # Heatmap annotations
  ########################################

  compound_info <- compound_info |>
    mutate(tag = if_else(is.na(tag), "dummy", tag))

  tag_colors <- c(color_palettes$tag$colors, dummy = "white")

  left_ha <- ComplexHeatmap::rowAnnotation(
    `Compound Group` = compound_info$group,
    `Compound Tag` = compound_info$tag,
    col = list(
      `Compound Group` = color_palettes$compound$colors,
      `Compound Tag` = tag_colors
    ),
    annotation_legend_param = list(
      `Compound Group` = list(
        title = "Compound Group",
        at = intersect(
          names(color_palettes$compound$colors),
          compound_info$group
        )
      ),
      `Compound Tag` = list(
        title = "Compound Tag",
        at = intersect(
          setdiff(names(tag_colors), "dummy"),
          compound_info$tag
        )
      )
    )
  )

  if (endpoint_grouping != "dataset") {

    top_ha <- ComplexHeatmap::HeatmapAnnotation(
      KNDP = endpoint_info$KNDP,
      `e-KNDP` = endpoint_info$eKNDP,
      col = list(
        KNDP = color_palettes$KNDP$colors,
        `e-KNDP` = color_palettes$eKNDP$colors
      ),
      annotation_legend_param = list(
        KNDP = list(
          title = "Key Neurodevelopmental\nProcess (KNDP)",
          at = intersect(
            names(color_palettes$KNDP$colors),
            endpoint_info$KNDP
          )
        ),
        `e-KNDP` = list(
          title = top_ha_title,
          at = intersect(
            names(color_palettes$eKNDP$colors),
            endpoint_info$eKNDP
          )
        )
      )
    )
  } else {
    top_ha <- ComplexHeatmap::HeatmapAnnotation(
      `Endpoint Group` = endpoint_info$color_id,
      col = list(
        `Endpoint Group` = color_palettes$dataset$colors
      ),
      annotation_legend_param = list(
        `Endpoint Group` = list(
          title = top_ha_title,
          at = intersect(
            names(color_palettes$dataset$colors),
            endpoint_info$color_id
          )
        )
      )
    )
  }

  ht <- ComplexHeatmap::Heatmap(
    mat,
    col = color_fun,
    na_col = not_significant_color,

    row_title = "Compound",
    split = split,
    cluster_rows = FALSE,
    left_annotation = left_ha,
    row_names_gp = grid::gpar(fontsize = 8),
    row_names_max_width = grid::unit(10, "cm"),

    column_title = "Endpoint",
    column_split = column_split,
    cluster_columns = FALSE,
    top_annotation = top_ha,
    column_names_gp = grid::gpar(fontsize = 8),
    column_names_max_height = grid::unit(10, "cm"),

    heatmap_legend_param = list(
      title = legend_title,
      at = pretty(c(data_range[1], data_range[2]), n = 3)
    ),

    width = ncol(mat) * unit(5, "mm"),
    height = nrow(mat) * unit(5, "mm")
  )

  # n <- max(nchar(colnames(mat)))
  # if (n < 45) {
  #   paddingBottom <- 10
  # } else if (n < 70) {
  #   paddingBottom <- 10 + (n - 45) * 1.5
  # } else {
  #   paddingBottom <- 10 + 37.5 + (n - 70) * 2
  # }
  #
  # n <- max(nchar(rownames(mat)))
  # if (n < 45) {
  #   paddingRight <- 10
  # } else {
  #   paddingRight <- 20
  # }

  return(list(
    ht = ht,
    # padding = ComplexHeatmap:::GLOBAL_PADDING
    padding = grid::unit(c(10, 8, 8, 8), "mm"),
    # padding = grid::unit(c(paddingBottom, 10, 10, paddingRight), "mm")
    # LOCAL CHANGE (clustergrammer-shiny, issue #5): rows/cols of the final
    # matrix, in heatmap order, so a clicked cell maps to compound/batch and
    # endpoint ids (labels are not unique).
    compound_info = compound_info |> select(id, batch, name, label),
    endpoint_info = endpoint_info |> select(id, name)
  ))

}

calc_ht_size = function(res, unit = "inch") {

  pdf(NULL)
  ht = ComplexHeatmap::draw(res$ht, padding = res$padding)
  w = ComplexHeatmap:::width(ht)
  w = grid::convertX(w, unitTo = unit, valueOnly = TRUE)
  h = ComplexHeatmap:::height(ht)
  h = grid::convertY(h, unitTo = unit, valueOnly = TRUE)
  dev.off()

  c(w, h)
}
