# Single-library app (development). The main app is ../app.R.
# Run from the project folder:
#   Rscript -e 'shiny::runApp("apps/app_05_compare.R", launch.browser=TRUE, port=8888)'
# All paths below are relative to the project folder.
if (!file.exists("R/setup.R") && file.exists("../R/setup.R")) setwd("..")
# ==============================================================================
# Compare all three interactive heatmaps on the SAME DNT selection
#   Tab 1: Clustergrammer   Tab 2: heatmaply   Tab 3: InteractiveComplexHeatmap
# Run:  Rscript -e 'shiny::runApp("apps/app_05_compare.R", launch.browser=TRUE, port=8888)'
#
# Pick a selection and click "Plot". Each tab is built the first time you open
# it (so start with a small selection, e.g. one compound group, for speed).
# ==============================================================================
source("R/load_all.R")

pf_data <- readRDS(if (file.exists("data/pf_data.rds")) "data/pf_data.rds" else "data/pf_data_light.rds")
colors <- dnt_colors(pf_data)
palettes <- dnt_color_palettes(pf_data)

# Start with a smaller selection so the first render is quick
default_groups <- c("Drug", "PFAS", "Flame Retardant")

ui <- page_sidebar(
  title = "DNT-DIVER: Clustergrammer vs heatmaply vs InteractiveComplexHeatmap",
  theme = bs_theme(version = 5, preset = "litera"),
  sidebar = sidebar(width = 320, dntInputsUI("in", pf_data, colors,
                                                selected_groups = default_groups)),
  navset_card_tab(
    id = "tabs",
    full_screen = TRUE,
    title = textOutput("summary", inline = TRUE),
    nav_panel(
      "Clustergrammer", value = "cg",
      cgHeatmapUI("cg", height = "calc(100vh - 200px)")
    ),
    nav_panel(
      "heatmaply", value = "hm",
      if (has_heatmaply) plotlyOutput("hm", height = "calc(100vh - 200px)")
      else p("heatmaply not installed - run Rscript install_packages.R")
    ),
    nav_panel(
      "InteractiveComplexHeatmap", value = "ich",
      if (has_ich) tagList(
        htmlOutput("ich_cell"),
        div(style = "overflow: auto;", uiOutput("ich_ui"))
      ) else p("InteractiveComplexHeatmap not installed - run Rscript install_packages.R")
    )
  )
)

server <- function(input, output, session) {

  sel <- dntInputsServer("in", pf_data, colors)

  d <- reactive({
    s <- sel()
    dnt_matrix(pf_data, s$compound, s$endpoint, s$batch, s$model, s$metric,
               s$endpoint_grouping, colors, s$drop_empty,
               s$endpoint_shorten, s$endpoint_prefix)
  })

  output$summary <- renderText({
    x <- d()
    if (!is.null(x$message)) return(x$message)
    sprintf("%d compounds x %d endpoints | %d active, %d not tested",
            x$info$n_row, x$info$n_col, x$info$n_active, x$info$n_not_tested)
  })

  # ---- 1. Clustergrammer ----------------------------------------------------
  cg_payload <- reactive({
    x <- d(); s <- sel()
    if (!is.null(x$message)) return(x$message)
    r <- dnt_cg_payload(pf_data, metric = s$metric, model = s$model,
                        endpoint_grouping = s$endpoint_grouping, colors = colors,
                        dist_type = s$dist_type, linkage = s$linkage,
                        impute = s$impute, d = x)
    r$payload
  })
  cgHeatmapServer("cg", cg_payload)

  # ---- 2. heatmaply ----------------------------------------------------------
  if (has_heatmaply) {
    output$hm <- renderPlotly({
      x <- d(); s <- sel()
      validate(need(is.null(x$message), x$message))
      withProgress(message = "Building heatmaply", value = 0.5,
        dnt_heatmaply(x, palettes, dist_type = s$dist_type,
                      linkage = s$linkage, impute = s$impute))
    })
  }

  # ---- 3. InteractiveComplexHeatmap -----------------------------------------
  if (has_ich) {
    ich_done <- reactiveVal(NULL)
    n_plot <- 0
    observe({
      req(input$tabs == "ich")
      s <- sel()
      if (identical(ich_done(), s)) return()      # already built for this selection
      ich_done(s)
      ids <- if (isTRUE(s$drop_empty)) dnt_active_ids(pf_data, s) else s
      r <- withProgress(message = "Building ComplexHeatmap", value = 0.5,
        dnt_ich_heatmap(pf_data, ids$compound, ids$endpoint, s$batch, s$model,
                        s$metric, s$endpoint_grouping, palettes,
                        compound_split = s$compound_split, compound_cluster = TRUE,
                        endpoint_split = s$endpoint_split, endpoint_cluster = TRUE,
                        endpoint_shorten = s$endpoint_shorten,
                        endpoint_prefix = s$endpoint_prefix))
      if (!is.null(r$message)) {
        output$ich_ui <- renderUI(p(r$message))
        return()
      }
      n_plot <<- n_plot + 1
      InteractiveComplexHeatmapWidget(
        input, output, session, r$ht,
        heatmap_id = paste0("ich", n_plot), output_id = "ich_ui",
        width1 = r$size[1], height1 = r$size[2], width2 = 500, height2 = 450,
        layout = "1-(2|3)", close_button = FALSE,
        click_action = function(df, output) {
          output$ich_cell <- renderUI({
            if (is.null(df)) return(NULL)
            div(class = "alert alert-secondary py-1 small",
                dnt_ich_cell_info(r$mat, r$metric, df$row_index, df$column_index))
          })
        })
    })
  }
}

shinyApp(ui, server)
