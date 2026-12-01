# Single-library app (development). The main app is ../app.R.
# Run from the project folder:
#   Rscript -e 'shiny::runApp("apps/example_heatmaply.R", launch.browser=TRUE, port=8888)'
# All paths below are relative to the project folder.
if (!file.exists("R/setup.R") && file.exists("../R/setup.R")) setwd("..")
# ==============================================================================
# Basic heatmaply example in Shiny (built-in mtcars data)
# Run from the project folder:
#   Rscript -e 'shiny::runApp("apps/example_heatmaply.R", launch.browser=TRUE, port=8888)'
# ==============================================================================
source("R/setup.R")
library(shiny)
library(heatmaply)   # also loads plotly

ui <- fluidPage(
  titlePanel("heatmaply basic example (mtcars)"),
  sidebarLayout(
    sidebarPanel(
      width = 3,
      sliderInput("k_row", "Row clusters (colour branches)", 1, 6, 3),
      sliderInput("k_col", "Column clusters", 1, 4, 2),
      selectInput("dist", "Distance", c("euclidean", "manhattan", "pearson")),
      selectInput("hclust", "Linkage", c("complete", "average", "ward.D2")),
      helpText("Hover a cell for values. Drag to zoom, double-click to reset.",
               "Camera icon (top right) saves a PNG.")
    ),
    mainPanel(width = 9, plotlyOutput("hm", height = "750px"))
  )
)

server <- function(input, output, session) {
  output$hm <- renderPlotly({
    heatmaply(
      scale(mtcars),                                   # numeric matrix
      k_row = input$k_row, k_col = input$k_col,
      dist_method = if (input$dist == "pearson") NULL else input$dist,
      distfun = if (input$dist == "pearson") "pearson" else stats::dist,
      hclust_method = input$hclust,
      row_side_colors = data.frame(cyl = factor(mtcars$cyl),
                                   am = factor(mtcars$am, labels = c("auto", "manual"))),
      colors = RdBu(256),
      limits = c(-4, 4),
      xlab = "Feature", ylab = "Car", key.title = "z-score",
      plot_method = "plotly"
    )
  })
}

shinyApp(ui, server)
