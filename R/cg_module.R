# ==============================================================================
# cg_module.R
#
# Generic Shiny module wrapping the Clustergrammer output.
# Not DNT specific: give it a reactive returning a cg_payload (from
# clustergrammer()), a network list, a character message, or NULL.
#
#   UI:     cgHeatmapUI("hm", height = "800px")
#   Server: ev <- cgHeatmapServer("hm", payload = reactive(...))
#           ev$tile_click(), ev$dendro_click(), ev$matrix_update()
# ==============================================================================

cgHeatmapUI <- function(id, height = "800px", width = "100%") {
  ns <- shiny::NS(id)
  cgOutput(ns("cg"), width = width, height = height)
}

cgHeatmapServer <- function(id, payload) {
  stopifnot(shiny::is.reactive(payload))
  shiny::moduleServer(id, function(input, output, session) {
    output$cg <- renderCg(payload())
    list(
      tile_click    = shiny::reactive(input$cg_tile_click),
      dendro_click  = shiny::reactive(input$cg_dendro_click),
      matrix_update = shiny::reactive(input$cg_matrix_update),
      rendered      = shiny::reactive(input$cg_rendered),
      error         = shiny::reactive(input$cg_error)
    )
  })
}
