# Single-library app (development). The main app is ../app.R.
# Run from the project folder:
#   Rscript -e 'shiny::runApp("apps/app_04_ich.R", launch.browser=TRUE, port=8888)'
# All paths below are relative to the project folder.
if (!file.exists("R/setup.R") && file.exists("../R/setup.R")) setwd("..")
# ==============================================================================
# DNT data with InteractiveComplexHeatmap
# (= the current DNT-DIVER static heatmap, made interactive)
# Run:  Rscript -e 'shiny::runApp("apps/app_04_ich.R", launch.browser=TRUE, port=8888)'
# ==============================================================================
source("R/load_all.R")
stopifnot(has_ich)

pf_data <- readRDS(if (file.exists("data/pf_data.rds")) "data/pf_data.rds" else "data/pf_data_light.rds")
colors <- dnt_colors(pf_data)
palettes <- dnt_color_palettes(pf_data)

ui <- page_sidebar(
  title = "DNT-DIVER x InteractiveComplexHeatmap (prototype)",
  theme = bs_theme(version = 5, preset = "litera"),
  sidebar = sidebar(width = 320, dntInputsUI("in", pf_data, colors)),
  card(
    full_screen = TRUE,
    card_header(textOutput("summary", inline = TRUE)),
    p(class = "small text-muted",
      "Click a cell for details. Drag (brush) an area to open a zoomed",
      "sub-heatmap + table. Tools under the heatmap: search, resize, export."),
    htmlOutput("cell_info"),
    div(style = "overflow: auto;", uiOutput("ich_ui"))
  )
)

server <- function(input, output, session) {
  sel <- dntInputsServer("in", pf_data, colors)
  n_plot <- 0

  observeEvent(sel(), {
    s <- sel()
    ids <- if (isTRUE(s$drop_empty)) dnt_active_ids(pf_data, s) else s

    withProgress(message = "Building ComplexHeatmap", value = 0.5, {
      r <- dnt_ich_heatmap(
        pf_data, ids$compound, ids$endpoint, s$batch, s$model, s$metric,
        s$endpoint_grouping, palettes,
        compound_split = s$compound_split, compound_cluster = TRUE,
        endpoint_split = s$endpoint_split, endpoint_cluster = TRUE,
        endpoint_shorten = s$endpoint_shorten, endpoint_prefix = s$endpoint_prefix
      )
    })

    if (!is.null(r$message)) {
      output$summary <- renderText(r$message)
      output$ich_ui <- renderUI(NULL)
      return()
    }

    output$summary <- renderText(sprintf("%d compound rows x %d endpoints",
                                         nrow(r$mat), ncol(r$mat)))
    # Dynamic UI: InteractiveComplexHeatmapWidget() renders the UI and then
    # wires the server side (makeInteractiveComplexHeatmap) once it exists.
    n_plot <<- n_plot + 1
    InteractiveComplexHeatmapWidget(
      input, output, session, r$ht,
      heatmap_id = paste0("ich", n_plot), output_id = "ich_ui",
      width1 = r$size[1], height1 = r$size[2], width2 = 500, height2 = 450,
      layout = "1-(2|3)", close_button = FALSE,
      click_action = function(df, output) {
        output$cell_info <- renderUI({
          if (is.null(df)) return(NULL)
          div(class = "alert alert-secondary py-1 small",
              dnt_ich_cell_info(r$mat, r$metric, df$row_index, df$column_index))
        })
      }
    )
  })
}

shinyApp(ui, server)
