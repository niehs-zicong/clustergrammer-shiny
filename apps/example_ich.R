# Single-library app (development). The main app is ../app.R.
# Run from the project folder:
#   Rscript -e 'shiny::runApp("apps/example_ich.R", launch.browser=TRUE, port=8888)'
# All paths below are relative to the project folder.
if (!file.exists("R/setup.R") && file.exists("../R/setup.R")) setwd("..")
# ==============================================================================
# Basic InteractiveComplexHeatmap example in Shiny (random matrix)
# Run from the project folder:
#   Rscript -e 'shiny::runApp("apps/example_ich.R", launch.browser=TRUE, port=8888)'
# ==============================================================================
source("R/setup.R")
library(shiny)
suppressPackageStartupMessages({
  library(ComplexHeatmap)
  library(InteractiveComplexHeatmap)
})

set.seed(123)
m <- matrix(rnorm(30 * 20), 30)
m[1:10, 1:8] <- m[1:10, 1:8] + 2
rownames(m) <- paste0("compound_", 1:30)
colnames(m) <- paste0("endpoint_", 1:20)
group <- rep(c("A", "B", "C"), each = 10)

ht <- Heatmap(
  m, name = "value",
  col = circlize::colorRamp2(c(-2, 0, 2), c("#2166AC", "white", "#B2182B")),
  row_split = group,
  left_annotation = rowAnnotation(group = group,
                                  col = list(group = c(A = "#1B9E77", B = "#D95F02", C = "#7570B3"))),
  row_names_gp = grid::gpar(fontsize = 8),
  column_names_gp = grid::gpar(fontsize = 8)
)
ht <- draw(ht)

ui <- fluidPage(
  titlePanel("InteractiveComplexHeatmap basic example"),
  p("Click a cell to see its value. Drag (brush) an area to get a zoomed",
    "sub-heatmap and a table. Use the tools under the heatmaps to search,",
    "resize or export."),
  InteractiveComplexHeatmapOutput("ht", width1 = 500, height1 = 550,
                                  layout = "1-(2|3)"),
  hr(),
  h4("Custom click output (click_action)"),
  htmlOutput("info")
)

server <- function(input, output, session) {
  makeInteractiveComplexHeatmap(
    input, output, session, ht, "ht",
    click_action = function(df, output) {
      output$info <- renderUI({
        if (is.null(df)) return(p("Clicked outside the heatmap"))
        HTML(sprintf("<b>%s</b> x <b>%s</b> = %.3f",
                     rownames(m)[df$row_index], colnames(m)[df$column_index],
                     m[df$row_index, df$column_index]))
      })
    }
  )
}

shinyApp(ui, server)
