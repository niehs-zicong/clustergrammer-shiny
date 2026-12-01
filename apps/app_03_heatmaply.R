# Single-library app (development). The main app is ../app.R.
# Run from the project folder:
#   Rscript -e 'shiny::runApp("apps/app_03_heatmaply.R", launch.browser=TRUE, port=8888)'
# All paths below are relative to the project folder.
if (!file.exists("R/setup.R") && file.exists("../R/setup.R")) setwd("..")
# ==============================================================================
# DNT data with heatmaply (plotly)
# Run:  Rscript -e 'shiny::runApp("apps/app_03_heatmaply.R", launch.browser=TRUE, port=8888)'
# ==============================================================================
source("R/load_all.R")
stopifnot(has_heatmaply)

pf_data <- readRDS(if (file.exists("data/pf_data.rds")) "data/pf_data.rds" else "data/pf_data_light.rds")
colors <- dnt_colors(pf_data)
palettes <- dnt_color_palettes(pf_data)   # same structure as DNT-DIVER color_palettes()

ui <- page_sidebar(
  title = "DNT-DIVER x heatmaply (prototype)",
  theme = bs_theme(version = 5, preset = "litera"),
  sidebar = sidebar(width = 320, dntInputsUI("in", pf_data, colors)),
  card(
    full_screen = TRUE,
    card_header(textOutput("summary", inline = TRUE)),
    plotlyOutput("hm", height = "calc(100vh - 190px)")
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

  output$hm <- renderPlotly({
    x <- d()
    validate(need(is.null(x$message), x$message))
    s <- sel()
    withProgress(message = "Building heatmaply", value = 0.5,
      dnt_heatmaply(x, palettes, dist_type = s$dist_type, linkage = s$linkage,
                    impute = s$impute)
    )
  })
}

shinyApp(ui, server)
