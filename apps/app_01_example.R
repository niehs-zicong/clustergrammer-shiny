# Single-library app (development). The main app is ../app.R.
# Run from the project folder:
#   Rscript -e 'shiny::runApp("apps/app_01_example.R", launch.browser=TRUE, port=8888)'
# All paths below are relative to the project folder.
if (!file.exists("R/setup.R") && file.exists("../R/setup.R")) setwd("..")
# ==============================================================================
# Phase 1: Clustergrammer example dataset (rc_two_cats.txt) in Shiny
#
# Run:  shiny::runApp("apps/app_01_example.R")   (working dir = this project)
# ==============================================================================
library(shiny)
library(bslib)

source("R/cg_network.R")
source("R/cg_widget.R")
source("R/cg_module.R")

cg_register("cgshiny")

ex <- read_cg_tsv("data/rc_two_cats.txt")

ui <- page_sidebar(
  title = "Clustergrammer in Shiny - example dataset (rc_two_cats)",
  theme = bs_theme(version = 5, preset = "litera"),
  sidebar = sidebar(
    width = 280,
    selectInput("dist", "Distance", c("cosine", "euclidean", "correlation")),
    selectInput("linkage", "Linkage",
                c("average", "complete", "single", "ward.D2")),
    selectInput("order", "Initial order",
                c("Cluster" = "clust", "Rank (sum)" = "rank",
                  "Rank (variance)" = "rankvar", "Alphabetical" = "alpha")),
    checkboxInput("views", "Add Top-N row filter sliders", TRUE),
    hr(),
    h6("Events sent back to Shiny"),
    verbatimTextOutput("events", placeholder = TRUE)
  ),
  card(
    full_screen = TRUE,
    cgHeatmapUI("hm", height = "calc(100vh - 140px)")
  )
)

server <- function(input, output, session) {

  payload <- reactive({
    net <- make_cg_network(
      ex$mat, row_cats = ex$row_cats, col_cats = ex$col_cats,
      dist_type = input$dist, linkage = input$linkage, views = input$views
    )
    clustergrammer(
      net,
      row_label = ex$row_label, col_label = ex$col_label,
      row_order = input$order, col_order = input$order
    )
  })

  ev <- cgHeatmapServer("hm", payload)

  output$events <- renderPrint({
    str(list(
      rendered = ev$rendered(),
      tile_click = ev$tile_click(),
      dendro_click = ev$dendro_click(),
      matrix_update = lengths(ev$matrix_update() %||% list()),
      error = ev$error()
    ), max.level = 2)
  })
}

shinyApp(ui, server)
