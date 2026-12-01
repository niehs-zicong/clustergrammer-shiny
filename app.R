# ==============================================================================
# DNT-DIVER interactive heatmaps - ONE app with all three options
#
#   A. Clustergrammer   B. heatmaply   C. InteractiveComplexHeatmap   About
#   Each option has two sub-tabs: "DNT data" and "Example data".
#   The sidebar applies to all three "DNT data" sub-tabs (same selection).
#
# Run (terminal, in this folder):
#   Rscript -e 'shiny::runApp(launch.browser=TRUE, port=8888)'
# or open app.R in RStudio and click "Run App".
# ==============================================================================
source("R/load_all.R")
source("R/examples.R")

pf_data  <- readRDS("data/pf_data.rds")
colors   <- dnt_colors(pf_data)
palettes <- dnt_color_palettes(pf_data)
cg_ex    <- ex_cg_data()

# Start with a smaller selection so the first render is quick
default_groups <- c("Drug", "PFAS", "Flame Retardant")

missing_pkg <- function(pkg) {
  div(class = "alert alert-warning",
      paste(pkg, "is not installed. Run:  Rscript install_packages.R"))
}

legend_note <- p(class = "small text-muted mb-1",
                 "Grey = not tested, white = tested but not significant.")

# ------------------------------------------------------------------------------
# UI
# ------------------------------------------------------------------------------
tab_A <- nav_panel(
  "A. Clustergrammer", value = "A",
  navset_underline(
    id = "A_sub",
    nav_panel(
      "DNT data", value = "dnt",
      legend_note,
      p(class = "small text-muted mb-1",
        "Darker red = lower BMC (more potent). Scroll to zoom, double-click to",
        "reset. Clustergrammer sidebar: reorder, dendrogram slider, search, crop."),
      cgHeatmapUI("A_dnt", height = "calc(100vh - 260px)"),
      verbatimTextOutput("A_dnt_sel", placeholder = TRUE)
    ),
    nav_panel(
      "Example data", value = "ex",
      layout_columns(
        col_widths = c(3, 9),
        div(
          p(class = "small text-muted",
            "Clustergrammer's own example (rc_two_cats.txt): 38 genes x 29 cell lines."),
          selectInput("A_ex_dist", "Distance", c("cosine", "euclidean", "correlation")),
          selectInput("A_ex_link", "Linkage", c("average", "complete", "single", "ward.D2")),
          selectInput("A_ex_order", "Initial order",
                      c("Cluster" = "clust", "Rank (sum)" = "rank",
                        "Rank (variance)" = "rankvar", "Alphabetical" = "alpha")),
          h6("Events sent back to Shiny"),
          verbatimTextOutput("A_ex_events", placeholder = TRUE)
        ),
        cgHeatmapUI("A_ex", height = "calc(100vh - 220px)")
      )
    )
  )
)

tab_B <- nav_panel(
  "B. heatmaply", value = "B",
  if (!has_heatmaply) missing_pkg("heatmaply") else navset_underline(
    id = "B_sub",
    nav_panel(
      "DNT data", value = "dnt",
      legend_note,
      p(class = "small text-muted mb-1",
        "Hover for details. Drag a box to zoom, double-click to reset.",
        "Camera icon saves a PNG."),
      plotlyOutput("B_dnt", height = "calc(100vh - 240px)")
    ),
    nav_panel(
      "Example data", value = "ex",
      layout_columns(
        col_widths = c(3, 9),
        div(
          p(class = "small text-muted", "Built-in mtcars data (scaled)."),
          sliderInput("B_ex_krow", "Row clusters (branch colours)", 1, 6, 3),
          sliderInput("B_ex_kcol", "Column clusters", 1, 4, 2),
          selectInput("B_ex_link", "Linkage", c("complete", "average", "ward.D2"))
        ),
        plotlyOutput("B_ex", height = "calc(100vh - 220px)")
      )
    )
  )
)

tab_C <- nav_panel(
  "C. InteractiveComplexHeatmap", value = "C",
  if (!has_ich) missing_pkg("InteractiveComplexHeatmap") else navset_underline(
    id = "C_sub",
    nav_panel(
      "DNT data", value = "dnt",
      legend_note,
      p(class = "small text-muted mb-1",
        "Same heatmap as DNT-DIVER today. Click a cell for details; drag (brush)",
        "an area for a zoomed sub-heatmap + table. Large selections: scroll."),
      htmlOutput("C_dnt_cell"),
      div(style = "overflow: auto;", uiOutput("C_dnt_ui"))
    ),
    nav_panel(
      "Example data", value = "ex",
      p(class = "small text-muted",
        "Random 30 x 20 matrix in 3 groups. Click a cell; drag an area."),
      htmlOutput("C_ex_cell"),
      uiOutput("C_ex_ui")
    )
  )
)

tab_about <- nav_panel(
  "About", value = "about",
  div(
    style = "max-width: 900px; overflow-y: auto;",
    h4("Interactive clustered heatmaps for DNT-DIVER (prototype)"),
    p("Three ways to make the DNT-DIVER Integrative Analysis heatmap interactive.",
      "Each tab has a", tags$b("DNT data"), "sub-tab (uses the sidebar) and an",
      tags$b("Example data"), "sub-tab (the library's own small example)."),
    tags$ol(
      tags$li("Choose Stage, Compound groups, Endpoint grouping, Model, Metric in the sidebar."),
      tags$li("Click ", tags$b("Plot"), ". All three DNT tabs use the same selection."),
      tags$li("Switch tabs to compare. A tab is built the first time you open it.")
    ),
    p("Colours: grey = not tested, white = tested but not significant."),
    tags$table(
      class = "table table-sm table-bordered small",
      tags$thead(tags$tr(tags$th(""), tags$th("A. Clustergrammer"),
                         tags$th("B. heatmaply"), tags$th("C. InteractiveComplexHeatmap"))),
      tags$tbody(
        tags$tr(tags$td("Look"), tags$td("D3, animated, own sidebar"), tags$td("plotly"),
                tags$td("same as current DNT-DIVER")),
        tags$tr(tags$td("Colour scale"), tags$td("red/blue intensity only"),
                tags$td("real DNT scale"), tags$td("real DNT scale")),
        tags$tr(tags$td("Group gaps"), tags$td("no"), tags$td("no"), tags$td("yes")),
        tags$tr(tags$td("Dendrogram"), tags$td("interactive (slider, click cluster)"),
                tags$td("static, zoomable"), tags$td("no")),
        tags$tr(tags$td("Reorder in browser"), tags$td("cluster / rank / variance / alpha"),
                tags$td("no"), tags$td("no")),
        tags$tr(tags$td("Zoom"), tags$td("scroll"), tags$td("drag box"),
                tags$td("brush -> sub-heatmap + table")),
        tags$tr(tags$td("Search"), tags$td("yes"), tags$td("no"), tags$td("yes")),
        tags$tr(tags$td("All data (308 x 188)"), tags$td("fast"),
                tags$td("heavy in browser"), tags$td("very large image"))
      )
    ),
    p(class = "small text-muted",
      "See README.md (how to test) and NOTES.md (technical details).")
  )
)

ui <- page_navbar(
  title = "DNT-DIVER interactive heatmaps",
  id = "main",
  selected = "A",
  theme = bs_theme(version = 5, preset = "litera"),
  sidebar = sidebar(
    width = 320,
    title = "DNT data selection",
    dntInputsUI("in", pf_data, colors, selected_groups = default_groups),
    hr(),
    textOutput("summary")
  ),
  tab_A, tab_B, tab_C, tab_about
)

# ------------------------------------------------------------------------------
# Server
# ------------------------------------------------------------------------------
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

  # Which sub-tab is visible ("A_dnt", "B_ex", ...)
  active <- reactive({
    m <- input$main
    if (is.null(m) || m == "about") return("about")
    paste0(m, "_", input[[paste0(m, "_sub")]] %||% "dnt")
  })

  # ============================ A. Clustergrammer =============================
  A_dnt_payload <- reactive({
    x <- d(); s <- sel()
    if (!is.null(x$message)) return(x$message)
    dnt_cg_payload(pf_data, metric = s$metric, model = s$model,
                   endpoint_grouping = s$endpoint_grouping, colors = colors,
                   dist_type = s$dist_type, linkage = s$linkage,
                   impute = s$impute, d = x)$payload
  })
  A_dnt <- cgHeatmapServer("A_dnt", A_dnt_payload)

  output$A_dnt_sel <- renderPrint({
    dc <- A_dnt$dendro_click(); tc <- A_dnt$tile_click()
    out <- character(0)
    if (!is.null(dc)) out <- c(out, paste0("Clicked ", dc$inst_rc, " cluster (",
      length(dc$names), "): ", paste(head(unlist(dc$names), 15), collapse = "; ")))
    if (!is.null(tc)) out <- c(out, paste("Clicked tile:", tc$row, "|", tc$col))
    if (length(out) == 0) cat("Click a dendrogram cluster or a tile to see it here")
    else cat(out, sep = "\n")
  })

  A_ex <- cgHeatmapServer("A_ex", reactive(
    ex_cg_payload(cg_ex, input$A_ex_dist, input$A_ex_link, input$A_ex_order)
  ))
  output$A_ex_events <- renderPrint({
    str(list(tile_click = A_ex$tile_click(), dendro_click = A_ex$dendro_click()),
        max.level = 2)
  })

  # ============================ B. heatmaply ==================================
  if (has_heatmaply) {
    output$B_dnt <- renderPlotly({
      x <- d(); s <- sel()
      validate(need(is.null(x$message), x$message))
      withProgress(message = "Building heatmaply", value = 0.5,
        dnt_heatmaply(x, palettes, dist_type = s$dist_type,
                      linkage = s$linkage, impute = s$impute))
    })
    output$B_ex <- renderPlotly(
      ex_heatmaply(input$B_ex_krow, input$B_ex_kcol, input$B_ex_link)
    )
  }

  # ============================ C. InteractiveComplexHeatmap ===================
  if (has_ich) {
    ich_n <- 0
    show_ich <- function(ht, output_id, cell_output, cell_fun, size = NULL) {
      ich_n <<- ich_n + 1
      InteractiveComplexHeatmapWidget(
        input, output, session, ht,
        heatmap_id = paste0("ich", ich_n), output_id = output_id,
        width1 = if (is.null(size)) 500 else size[1],
        height1 = if (is.null(size)) 550 else size[2],
        width2 = 500, height2 = 450, layout = "1-(2|3)", close_button = FALSE,
        click_action = function(df, output) {
          output[[cell_output]] <- renderUI({
            if (is.null(df)) return(NULL)
            div(class = "alert alert-secondary py-1 small",
                cell_fun(df$row_index, df$column_index))
          })
        }
      )
    }

    # DNT: build when the sub-tab is visible and the selection changed
    C_built <- reactiveVal(NULL)
    observe({
      req(active() == "C_dnt")
      s <- sel()
      if (identical(C_built(), s)) return()
      C_built(s)
      output$C_dnt_cell <- renderUI(NULL)
      ids <- if (isTRUE(s$drop_empty)) dnt_active_ids(pf_data, s) else s
      r <- withProgress(message = "Building ComplexHeatmap", value = 0.5,
        dnt_ich_heatmap(pf_data, ids$compound, ids$endpoint, s$batch, s$model,
                        s$metric, s$endpoint_grouping, palettes,
                        compound_split = s$compound_split, compound_cluster = TRUE,
                        endpoint_split = s$endpoint_split, endpoint_cluster = TRUE,
                        endpoint_shorten = s$endpoint_shorten,
                        endpoint_prefix = s$endpoint_prefix))
      if (!is.null(r$message)) {
        output$C_dnt_ui <- renderUI(p(r$message))
        return()
      }
      show_ich(r$ht, "C_dnt_ui", "C_dnt_cell",
               function(i, j) dnt_ich_cell_info(r$mat, r$metric, i, j),
               size = r$size)
    })

    # Example: build once, the first time the sub-tab is opened
    C_ex_done <- FALSE
    observe({
      req(active() == "C_ex", !C_ex_done)
      C_ex_done <<- TRUE
      ex <- ex_ich_heatmap()
      show_ich(ex$ht, "C_ex_ui", "C_ex_cell", function(i, j) {
        HTML(sprintf("<b>%s</b> x <b>%s</b> = %.3f", rownames(ex$mat)[i],
                     colnames(ex$mat)[j], ex$mat[i, j]))
      })
    })
  }
}

shinyApp(ui, server)
