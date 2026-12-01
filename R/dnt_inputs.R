# ==============================================================================
# dnt_inputs.R - shared sidebar for the DNT demo apps (03, 04, 05)
#
#   dntInputsUI(id, pf_data)          sidebar controls
#   sel <- dntInputsServer(id, pf_data)   eventReactive on "Plot" returning
#       list(compound, endpoint, batch, model, metric, endpoint_grouping,
#            dist_type, linkage, impute, drop_empty, endpoint_shorten,
#            endpoint_prefix, compound_split, endpoint_split)
# ==============================================================================

dntInputsUI <- function(id, pf_data, colors = dnt_colors(pf_data),
                        selected_groups = NULL) {
  ns <- shiny::NS(id)
  groups <- sort(unique(stats::na.omit(pf_data$compound$df$group)))
  if (is.null(selected_groups)) selected_groups <- groups
  shiny::tagList(
    shiny::actionButton(ns("plot"), "Plot", icon = shiny::icon("image"),
                        class = "btn-primary"),
    shiny::checkboxGroupInput(ns("stage"), "Stage",
                              choices = pf_data$batch$choices,
                              selected = pf_data$batch$choices, inline = TRUE),
    shiny::selectizeInput(ns("cgroup"), "Compound groups", groups,
                          selected = selected_groups, multiple = TRUE,
                          options = list(plugins = list("remove_button"))),
    shiny::radioButtons(ns("grouping"), "Endpoint grouping",
                        c("Dataset" = "dataset", "Key Process" = "group"),
                        inline = TRUE),
    shiny::selectizeInput(ns("egroup"), "Endpoint groups", names(colors$dataset),
                          selected = names(colors$dataset), multiple = TRUE,
                          options = list(plugins = list("remove_button"))),
    shiny::radioButtons(ns("model"), "Model",
                        c("CurveP" = "curvep", "Hill" = "hill"), inline = TRUE),
    shiny::radioButtons(ns("metric"), "Metric",
                        c("BMC" = "bmd", "Selectivity Ratio" = "selectivity_ratio"),
                        inline = TRUE),
    bslib::accordion(
      open = FALSE,
      bslib::accordion_panel(
        "Clustering / display",
        shiny::selectInput(ns("dist"), "Distance",
                           c("euclidean", "cosine", "correlation")),
        shiny::selectInput(ns("linkage"), "Linkage",
                           c("average", "complete", "ward.D2", "single")),
        shiny::radioButtons(ns("impute"), "Missing values for clustering",
                            c("Median (as DNT-DIVER)" = "median",
                              "Zero (= inactive)" = "zero")),
        shiny::checkboxInput(ns("drop_empty"),
                             "Drop rows/cols without any activity", TRUE),
        shiny::checkboxInput(ns("shorten"), "Abbreviate endpoints", TRUE),
        shiny::checkboxInput(ns("prefix"), "Include assay prefix", FALSE),
        shiny::helpText("InteractiveComplexHeatmap only:"),
        shiny::checkboxInput(ns("csplit"), "Split compounds by group", TRUE),
        shiny::checkboxInput(ns("esplit"), "Split endpoints by assay", TRUE)
      )
    )
  )
}

dntInputsServer <- function(id, pf_data, colors = dnt_colors(pf_data)) {
  shiny::moduleServer(id, function(input, output, session) {

    shiny::observeEvent(input$grouping, {
      ch <- if (input$grouping == "dataset") names(colors$dataset) else names(colors$KNDP)
      shiny::updateSelectizeInput(session, "egroup", choices = ch, selected = ch)
    }, ignoreInit = TRUE)

    shiny::eventReactive(input$plot, {
      batch <- as.integer(input$stage)
      cmp <- dnt_compounds_in_stage(pf_data, batch)
      cmp <- pf_data$compound$df$id[pf_data$compound$df$id %in% cmp &
                                      pf_data$compound$df$group %in% input$cgroup]
      ep <- dnt_endpoints_in_stage(pf_data, batch)
      edf <- pf_data$endpoint$df[pf_data$endpoint$df$id %in% ep, ]
      ep <- if (input$grouping == "dataset") {
        edf$id[paste(edf$provider, edf$dataset) %in% input$egroup]
      } else {
        edf$id[edf$KNDP %in% input$egroup]
      }
      list(
        compound = cmp, endpoint = ep, batch = batch,
        model = input$model, metric = input$metric,
        endpoint_grouping = input$grouping,
        dist_type = input$dist, linkage = input$linkage, impute = input$impute,
        drop_empty = input$drop_empty,
        endpoint_shorten = input$shorten, endpoint_prefix = input$prefix,
        compound_split = input$csplit, endpoint_split = input$esplit
      )
    }, ignoreNULL = FALSE)
  })
}

# Restrict a selection to compounds/endpoints with at least one active value
# (so ICH draws the same rows/cols as the other two when drop_empty = TRUE)
dnt_active_ids <- function(pf_data, s) {
  d <- dnt_matrix(pf_data, s$compound, s$endpoint, s$batch, s$model, s$metric,
                  s$endpoint_grouping, drop_empty = TRUE)
  if (!is.null(d$message)) return(list(compound = integer(0), endpoint = integer(0)))
  list(compound = unique(d$cinfo$id), endpoint = d$einfo$id)
}
