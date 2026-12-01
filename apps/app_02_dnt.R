# Single-library app (development). The main app is ../app.R.
# Run from the project folder:
#   Rscript -e 'shiny::runApp("apps/app_02_dnt.R", launch.browser=TRUE, port=8888)'
# All paths below are relative to the project folder.
if (!file.exists("R/setup.R") && file.exists("../R/setup.R")) setwd("..")
# ==============================================================================
# Phase 2: DNT-DIVER data in Clustergrammer
#
# Mimics the DNT-DIVER "Integrative Analysis" tab inputs, but renders an
# interactive Clustergrammer heatmap instead of the static ComplexHeatmap.
#
# Run:  shiny::runApp("apps/app_02_dnt.R")   (working dir = this project)
# Data: data/pf_data.rds (copied from dnt-diver/data/pf_data.rds)
# ==============================================================================
library(shiny)
library(bslib)
library(dplyr)

source("R/cg_network.R")
source("R/cg_widget.R")
source("R/cg_module.R")
source("R/dnt_data.R")

cg_register("cgshiny")

pf_data <- readRDS(if (file.exists("data/pf_data.rds")) "data/pf_data.rds" else "data/pf_data_light.rds")
colors <- dnt_colors(pf_data)

compound_groups <- sort(unique(na.omit(pf_data$compound$df$group)))
datasets <- names(colors$dataset)
kndps <- names(colors$KNDP)

ui <- page_sidebar(
  title = "DNT-DIVER x Clustergrammer (prototype)",
  theme = bs_theme(version = 5, preset = "litera"),
  sidebar = sidebar(
    width = 320,
    actionButton("plot", "Plot", icon = icon("image"),
                 class = "btn-outline-primary"),
    checkboxGroupInput("stage", "Stage", choices = pf_data$batch$choices,
                       selected = pf_data$batch$choices, inline = TRUE),
    selectizeInput("cgroup", "Compound groups", compound_groups,
                   selected = compound_groups, multiple = TRUE,
                   options = list(plugins = list("remove_button"))),
    radioButtons("grouping", "Endpoint grouping",
                 c("Dataset" = "dataset", "Key Process" = "group"),
                 inline = TRUE),
    selectizeInput("egroup", "Endpoint groups", datasets, selected = datasets,
                   multiple = TRUE,
                   options = list(plugins = list("remove_button"))),
    radioButtons("model", "Model", c("CurveP" = "curvep", "Hill" = "hill"),
                 inline = TRUE),
    radioButtons("metric", "Metric",
                 c("BMC" = "bmd", "Selectivity Ratio" = "selectivity_ratio"),
                 inline = TRUE),
    accordion(
      open = FALSE,
      accordion_panel(
        "Clustering / display",
        selectInput("dist", "Distance",
                    c("euclidean", "cosine", "correlation")),
        selectInput("linkage", "Linkage",
                    c("average", "complete", "ward.D2", "single")),
        radioButtons("impute", "Missing values for clustering",
                     c("Median (as DNT-DIVER)" = "median",
                       "Zero (= inactive)" = "zero")),
        checkboxInput("drop_empty", "Drop rows/cols without any activity", TRUE),
        checkboxInput("shorten", "Abbreviate endpoints", TRUE),
        checkboxInput("prefix", "Include assay prefix", FALSE)
      )
    ),
    hr(),
    h6("Selection from heatmap"),
    helpText("Click a dendrogram cluster or a tile."),
    verbatimTextOutput("selection", placeholder = TRUE)
  ),
  card(
    full_screen = TRUE,
    card_header(textOutput("summary", inline = TRUE)),
    cgHeatmapUI("hm", height = "calc(100vh - 190px)")
  )
)

server <- function(input, output, session) {

  # Endpoint group choices follow the grouping radio
  observeEvent(input$grouping, {
    ch <- if (input$grouping == "dataset") datasets else kndps
    updateSelectizeInput(session, "egroup", choices = ch, selected = ch)
  })

  res <- eventReactive(input$plot, {
    batch <- as.integer(input$stage)
    cmp <- dnt_compounds_in_stage(pf_data, batch)
    cmp <- pf_data$compound$df |>
      filter(id %in% cmp, group %in% input$cgroup) |>
      pull(id)

    ep <- dnt_endpoints_in_stage(pf_data, batch)
    edf <- pf_data$endpoint$df |> filter(id %in% ep)
    ep <- if (input$grouping == "dataset") {
      edf |> filter(paste(provider, dataset) %in% input$egroup) |> pull(id)
    } else {
      edf |> filter(KNDP %in% input$egroup) |> pull(id)
    }

    withProgress(message = "Building clustergram", value = 0.5, {
      dnt_cg_payload(
        pf_data, cmp, ep, batch,
        model = input$model, metric = input$metric,
        endpoint_grouping = input$grouping, colors = colors,
        dist_type = input$dist, linkage = input$linkage,
        impute = input$impute, drop_empty = input$drop_empty,
        endpoint_shorten = input$shorten, endpoint_prefix = input$prefix
      )
    })
  }, ignoreNULL = FALSE)

  payload <- reactive({
    r <- res()
    if (!is.null(r$message)) r$message else r$payload
  })

  ev <- cgHeatmapServer("hm", payload)

  output$summary <- renderText({
    r <- res()
    if (!is.null(r$message)) return(r$message)
    sprintf("%d compounds x %d endpoints | %d active, %d not tested",
            r$info$n_row, r$info$n_col, r$info$n_active, r$info$n_not_tested)
  })

  # Example of using heatmap events in the app (e.g. could feed the
  # Concentration Response tab in DNT-DIVER)
  output$selection <- renderPrint({
    d <- ev$dendro_click()
    t <- ev$tile_click()
    out <- list()
    if (!is.null(d)) {
      out$cluster <- paste0(d$inst_rc, " cluster (", length(d$names), "): ",
                            paste(head(unlist(d$names), 15), collapse = "; "))
    }
    if (!is.null(t)) out$tile <- paste(t$row, "|", t$col)
    if (length(out) == 0) cat("-") else cat(unlist(out), sep = "\n\n")
  })
}

shinyApp(ui, server)
