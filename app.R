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

# Full DNT data (not in git). If missing, fall back to the light data.
has_full <- file.exists("data/pf_data.rds")
pf_light <- readRDS("data/pf_data_light.rds")
pf_data  <- if (has_full) readRDS("data/pf_data.rds") else pf_light

colors   <- dnt_colors(pf_data)
palettes <- dnt_color_palettes(pf_data)
# light tabs use the same colours as the full tabs (subset of the same names)
colors_l   <- colors
palettes_l <- palettes
cg_ex    <- ex_cg_data()

# Start with a smaller selection so the first render is quick
default_groups <- if (has_full) c("Drug", "PFAS", "Flame Retardant") else NULL

missing_pkg <- function(pkg) {
  div(class = "alert alert-warning",
      paste(pkg, "is not installed. Run:  Rscript install_packages.R"))
}

legend_note <- p(class = "small text-muted mb-1",
                 "Grey = not tested, white = tested but not significant.")

full_missing_note <- if (!has_full) div(
  class = "alert alert-info py-1 small",
  "data/pf_data.rds not found - the DNT data tabs use the light (Pilot) data.",
  "Copy the full data: cp ../dnt-diver/data/pf_data.rds data/"
)

# Small per-tab controls for the light tabs
light_controls <- function(id) {
  div(
    class = "d-flex flex-wrap gap-4 align-items-end mb-1",
    radioButtons(paste0(id, "_model"), "Model",
                 c("CurveP" = "curvep", "Hill" = "hill"), inline = TRUE),
    radioButtons(paste0(id, "_metric"), "Metric",
                 c("BMC" = "bmd", "Selectivity Ratio" = "selectivity_ratio"),
                 inline = TRUE),
    radioButtons(paste0(id, "_grouping"), "Endpoint grouping",
                 c("Dataset" = "dataset", "Key Process" = "group"), inline = TRUE)
  )
}

# Display options (issue #1): Clustergrammer tile size + animations.
# Changing them only re-draws; it does not re-cluster.
cg_display_controls <- function(id, tile = "14", animate = TRUE) {
  div(
    class = "d-flex flex-wrap gap-4 align-items-end mb-1",
    radioButtons(paste0(id, "_tile"), "Tile size",
                 c("Fit to window" = "0", "10 px" = "10",
                   "14 px (~5 mm, as DNT-DIVER)" = "14", "20 px" = "20"),
                 selected = tile, inline = TRUE),
    checkboxInput(paste0(id, "_animate"), "Animations", animate)
  )
}

# Display options for InteractiveComplexHeatmap (issues #1 and #2)
ich_display_controls <- function(id) {
  div(
    class = "d-flex flex-wrap gap-4 align-items-end mb-1",
    radioButtons(paste0(id, "_tile"), "Tile size",
                 c("3 mm" = "3", "4 mm" = "4", "5 mm (DNT-DIVER)" = "5", "6 mm" = "6"),
                 selected = "5", inline = TRUE),
    radioButtons(paste0(id, "_trigger"), "Show cell info on",
                 c("Click" = "click", "Hover" = "hover", "Double-click" = "dblclick"),
                 inline = TRUE),
    radioButtons(paste0(id, "_float"), "Cell info as",
                 c("Box above heatmap" = "panel", "Popover at cursor" = "float"),
                 inline = TRUE),
    radioButtons(paste0(id, "_layout"), "Sub-heatmap (brush) panel",
                 c("Right" = "right", "Below" = "below", "Off" = "off"),
                 inline = TRUE)
  )
}

light_note <- p(
  class = "small text-muted mb-1",
  sprintf(paste("Light data: Pilot stage, %d compounds x %d endpoints (fixed",
                "subset, data/pf_data_light.rds). The sidebar does not apply here;",
                "use the controls below."),
          nrow(pf_light$compound$df), nrow(pf_light$endpoint$df))
)

# ------------------------------------------------------------------------------
# UI
# ------------------------------------------------------------------------------
tab_A <- nav_panel(
  "Full · Clustergrammer", value = "A",
  navset_underline(
    id = "A_sub",
    nav_panel(
      "DNT data", value = "dnt",
      full_missing_note, legend_note,
      p(class = "small text-muted mb-1",
        "Darker red = lower BMC (more potent). Scroll to zoom, double-click to",
        "reset. Clustergrammer sidebar: reorder, dendrogram slider, search, crop.",
        "Fixed tile size: scroll inside the frame for large selections."),
      cg_display_controls("A", tile = "14", animate = FALSE),
      cgHeatmapUI("A_dnt", height = "calc(100vh - 300px)"),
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
  "Full · heatmaply", value = "B",
  if (!has_heatmaply) missing_pkg("heatmaply") else navset_underline(
    id = "B_sub",
    nav_panel(
      "DNT data", value = "dnt",
      full_missing_note, legend_note,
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
  "Full · ComplexHeatmap", value = "C",
  if (!has_ich) missing_pkg("InteractiveComplexHeatmap") else navset_underline(
    id = "C_sub",
    nav_panel(
      "DNT data", value = "dnt",
      full_missing_note, legend_note,
      p(class = "small text-muted mb-1",
        "Same heatmap as DNT-DIVER today. Click a cell for details; drag (brush)",
        "an area for a zoomed sub-heatmap + table. Large selections: scroll."),
      ich_display_controls("C"),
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

tab_A_light <- nav_panel(
  "Light · Clustergrammer", value = "AL",
  light_note, light_controls("AL"), cg_display_controls("AL"), legend_note,
  cgHeatmapUI("AL_cg", height = "calc(100vh - 340px)"),
  verbatimTextOutput("AL_sel", placeholder = TRUE)
)

tab_B_light <- nav_panel(
  "Light · heatmaply", value = "BL",
  if (!has_heatmaply) missing_pkg("heatmaply") else tagList(
    light_note, light_controls("BL"), legend_note,
    plotlyOutput("BL_hm", height = "calc(100vh - 280px)")
  )
)

tab_C_light <- nav_panel(
  "Light · ComplexHeatmap", value = "CL",
  if (!has_ich) missing_pkg("InteractiveComplexHeatmap") else tagList(
    light_note, light_controls("CL"), ich_display_controls("CL"), legend_note,
    htmlOutput("CL_cell"),
    div(style = "overflow: auto;", uiOutput("CL_ui"))
  )
)

tab_about <- nav_panel(
  "About", value = "about",
  div(
    style = "max-width: 900px; overflow-y: auto;",
    h4("Interactive clustered heatmaps for DNT-DIVER (prototype)"),
    p("Three libraries to make the DNT-DIVER Integrative Analysis heatmap interactive:",
      tags$b("Clustergrammer"), ",", tags$b("heatmaply"), "and",
      tags$b("InteractiveComplexHeatmap"), "(tabs say \"ComplexHeatmap\")."),
    p(tags$b("Light ·"), "tabs (first three): the three libraries on a small, fixed",
      "light dataset (Pilot stage, 40 compounds x 40 endpoints) - instant, easy to",
      "read, safe to share. They ignore the sidebar; use the Model / Metric /",
      "Endpoint grouping buttons at the top of each light tab."),
    p(tags$b("Full ·"), "tabs (next three): the full DNT data chosen in the sidebar.",
      "Each has a", tags$b("DNT data"), "sub-tab and an", tags$b("Example data"),
      "sub-tab (the library's own small example). For the Full tabs:"),
    tags$ol(
      tags$li("Choose Stage, Compound groups, Endpoint grouping, Model, Metric in the sidebar."),
      tags$li("Click ", tags$b("Plot"), ". All three DNT tabs use the same selection."),
      tags$li("Switch tabs to compare. A tab is built the first time you open it.")
    ),
    p("Colours: grey = not tested, white = tested but not significant."),
    tags$table(
      class = "table table-sm table-bordered small",
      tags$thead(tags$tr(tags$th(""), tags$th("Clustergrammer"),
                         tags$th("heatmaply"), tags$th("InteractiveComplexHeatmap"))),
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
        tags$tr(tags$td("Cell info"), tags$td("hover tooltip"), tags$td("hover tooltip"),
                tags$td("click / hover / double-click; box or popover")),
        tags$tr(tags$td("Tile size"), tags$td("fit or fixed px (scroll)"),
                tags$td("fit"), tags$td("fixed mm (scroll)")),
        tags$tr(tags$td("Animations"), tags$td("on / off switch"), tags$td("none"),
                tags$td("none")),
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
  selected = "AL",
  theme = bs_theme(version = 5, preset = "litera"),
  sidebar = sidebar(
    width = 320,
    title = "DNT data selection",
    dntInputsUI("in", pf_data, colors, selected_groups = default_groups),
    hr(),
    textOutput("summary")
  ),
  tab_A_light, tab_B_light, tab_C_light, tab_A, tab_B, tab_C, tab_about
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
    if (m %in% c("AL", "BL", "CL")) return(m)
    paste0(m, "_", input[[paste0(m, "_sub")]] %||% "dnt")
  })

  # ============================ A. Clustergrammer =============================
  # clustering (slow) and display options (fast) are separate reactives
  A_dnt_net <- reactive({
    x <- d(); s <- sel()
    if (!is.null(x$message)) return(x$message)
    dnt_cg_payload(pf_data, metric = s$metric, model = s$model,
                   endpoint_grouping = s$endpoint_grouping, colors = colors,
                   dist_type = s$dist_type, linkage = s$linkage,
                   impute = s$impute, d = x)
  })
  A_dnt_payload <- reactive({
    r <- A_dnt_net()
    if (is.character(r)) return(r)
    r$make_payload(tile_size = as.numeric(input$A_tile %||% "14"),
                   animate = isTRUE(input$A_animate))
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
  show_ich <- NULL
  if (has_ich) {
    ich_n <- 0
    ich_last <- list()   # output_id -> last heatmap_id (to remove old popovers)
    # opts (issue #2):
    #   trigger: "click" / "hover" / "dblclick"  (what shows the cell info)
    #   float:   "panel" = info box above the heatmap
    #            "float" = popover next to the cursor
    #   layout:  "right" / "below" = brush sub-heatmap panel position,
    #            "off" = no brush / sub-heatmap
    show_ich <- function(ht, output_id, cell_output, cell_fun, size = NULL,
                         opts = list()) {
      ich_n <<- ich_n + 1
      hid <- paste0("ich", ich_n)
      trigger <- opts$trigger %||% "click"
      float   <- identical(opts$float, "float")
      layout  <- opts$layout %||% "right"

      # floating outputs are moved to <body>; remove the previous one
      old <- ich_last[[output_id]]
      if (!is.null(old)) {
        removeUI(paste0("#", old, "_output_wrapper"), immediate = TRUE)
      }
      ich_last[[output_id]] <<- hid

      cell_html <- function(df) {
        if (is.null(df)) return(NULL)
        div(class = "small", style = "max-width: 420px;",
            cell_fun(df$row_index, df$column_index))
      }
      pop_id <- paste0(hid, "_dnt_info")
      output[[cell_output]] <- renderUI(NULL)

      InteractiveComplexHeatmapWidget(
        input, output, session, ht,
        heatmap_id = hid, output_id = output_id,
        width1 = if (is.null(size)) 500 else size[1],
        height1 = if (is.null(size)) 550 else size[2],
        width2 = 500, height2 = 450,
        layout = switch(layout, right = "1-(2|3)", below = "1|(2-3)", off = "1-3"),
        action = trigger,
        response = if (layout == "off") trigger else c(trigger, "brush"),
        # own output instead of the package default: the default info panel
        # errors on NA (= not significant) cells
        output_ui = htmlOutput(pop_id),
        output_ui_float = float,
        # The floating box is moved to <body> while the widget is inserted,
        # i.e. outside the part Shiny binds -> bind its output explicitly.
        js_code = if (float) sprintf(
          "setTimeout(function(){ Shiny.bindAll($('#%s_output_wrapper')); }, 0);",
          hid) else "",
        close_button = FALSE,
        click_action = function(df, output) {
          # popover (float) or the side output panel
          output[[pop_id]] <- renderUI({
            x <- cell_html(df)
            if (is.null(x)) return(if (float) NULL else p(class = "small text-muted",
              paste("No cell selected -", trigger, "a cell.")))
            if (float) div(class = "card shadow-sm p-2 bg-white", x) else x
          })
          # the empty popover is 0 x 0 px, so Shiny would treat it as
          # hidden and never render it
          outputOptions(output, pop_id, suspendWhenHidden = FALSE)
          # panel mode: also show it in the box above the heatmap (visible
          # without scrolling on large heatmaps)
          if (!float) {
            output[[cell_output]] <- renderUI({
              x <- cell_html(df)
              if (is.null(x)) return(NULL)
              div(class = "alert alert-secondary py-1 small", x)
            })
          }
        }
      )
    }
    ich_opts <- function(id) {
      list(trigger = input[[paste0(id, "_trigger")]] %||% "click",
           float   = input[[paste0(id, "_float")]] %||% "panel",
           layout  = input[[paste0(id, "_layout")]] %||% "right",
           tile    = as.numeric(input[[paste0(id, "_tile")]] %||% "5"))
    }

    # DNT: build when the sub-tab is visible and the selection changed
    C_built <- reactiveVal(NULL)
    observe({
      req(active() == "C_dnt")
      s <- sel(); o <- ich_opts("C")
      key <- list(s, o)
      if (identical(C_built(), key)) return()
      C_built(key)
      output$C_dnt_cell <- renderUI(NULL)
      ids <- if (isTRUE(s$drop_empty)) dnt_active_ids(pf_data, s) else s
      r <- withProgress(message = "Building ComplexHeatmap", value = 0.5,
        dnt_ich_heatmap(pf_data, ids$compound, ids$endpoint, s$batch, s$model,
                        s$metric, s$endpoint_grouping, palettes,
                        compound_split = s$compound_split, compound_cluster = TRUE,
                        endpoint_split = s$endpoint_split, endpoint_cluster = TRUE,
                        endpoint_shorten = s$endpoint_shorten,
                        endpoint_prefix = s$endpoint_prefix,
                        tile_mm = o$tile))
      if (!is.null(r$message)) {
        output$C_dnt_ui <- renderUI(p(r$message))
        return()
      }
      show_ich(r$ht, "C_dnt_ui", "C_dnt_cell",
               function(i, j) dnt_ich_cell_info(r$mat, r$metric, i, j),
               size = r$size, opts = o)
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

  light_server(input, output, session, show_ich,
               if (has_ich) ich_opts else NULL)
}

# ==============================================================================
# Light tabs (fixed Pilot subset; own controls, sidebar ignored)
# ==============================================================================
light_server <- function(input, output, session, show_ich, ich_opts) {

  light_sel <- function(id) {
    list(model = input[[paste0(id, "_model")]] %||% "curvep",
         metric = input[[paste0(id, "_metric")]] %||% "bmd",
         grouping = input[[paste0(id, "_grouping")]] %||% "dataset")
  }
  light_d <- function(id) {
    s <- light_sel(id)
    dnt_matrix(pf_light, pf_light$compound$df$id, pf_light$endpoint$df$id,
               pf_light$batch$df$id, s$model, s$metric, s$grouping, colors_l,
               drop_empty = TRUE)
  }

  # A. light - Clustergrammer
  AL_net <- reactive({
    s <- light_sel("AL"); x <- light_d("AL")
    if (!is.null(x$message)) return(x$message)
    dnt_cg_payload(pf_light, model = s$model, metric = s$metric,
                   endpoint_grouping = s$grouping, colors = colors_l, d = x)
  })
  AL <- cgHeatmapServer("AL_cg", reactive({
    r <- AL_net()
    if (is.character(r)) return(r)
    r$make_payload(tile_size = as.numeric(input$AL_tile %||% "14"),
                   animate = input$AL_animate %||% TRUE)
  }))
  output$AL_sel <- renderPrint({
    dc <- AL$dendro_click(); tc <- AL$tile_click()
    out <- character(0)
    if (!is.null(dc)) out <- c(out, paste0("Clicked ", dc$inst_rc, " cluster (",
      length(dc$names), "): ", paste(unlist(dc$names), collapse = "; ")))
    if (!is.null(tc)) out <- c(out, paste("Clicked tile:", tc$row, "|", tc$col))
    if (length(out) == 0) cat("Click a dendrogram cluster or a tile to see it here")
    else cat(out, sep = "\n")
  })

  # B. light - heatmaply
  if (has_heatmaply) {
    output$BL_hm <- renderPlotly({
      x <- light_d("BL")
      validate(need(is.null(x$message), x$message))
      dnt_heatmaply(x, palettes_l, fontsize = 9)
    })
  }

  # C. light - InteractiveComplexHeatmap (built when the tab is visible)
  if (has_ich) {
    CL_built <- reactiveVal(NULL)
    observe({
      req(input$main == "CL")
      s <- light_sel("CL"); o <- ich_opts("CL")
      key <- list(s, o)
      if (identical(CL_built(), key)) return()
      CL_built(key)
      output$CL_cell <- renderUI(NULL)
      x <- light_d("CL")
      if (!is.null(x$message)) {
        output$CL_ui <- renderUI(p(x$message))
        return()
      }
      r <- dnt_ich_heatmap(pf_light, unique(x$cinfo$id), x$einfo$id,
                           pf_light$batch$df$id, s$model, s$metric, s$grouping,
                           palettes_l, tile_mm = o$tile)
      if (!is.null(r$message)) {
        output$CL_ui <- renderUI(p(r$message))
        return()
      }
      show_ich(r$ht, "CL_ui", "CL_cell",
               function(i, j) dnt_ich_cell_info(r$mat, r$metric, i, j),
               size = r$size, opts = o)
    })
  }
}

shinyApp(ui, server)
