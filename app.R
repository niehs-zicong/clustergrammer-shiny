# ==============================================================================
# DNT-DIVER interactive heatmaps - ONE app with all three options
#
#   A. Clustergrammer   B. heatmaply   C. InteractiveComplexHeatmap   About
#   Each option has two sub-tabs: "DNT data" and "Example data".
#   "DNT data" has its own Light / Full switch:
#     Light = fixed Pilot subset (40 x 40, data/pf_data_light.rds)
#     Full  = the sidebar selection on data/pf_data.rds
#   The sidebar settings (model, metric, grouping, clustering/display) apply
#   to both; Stage / Compound groups / Endpoint groups only to Full.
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

# Light data uses the same colours as the full data (subset of the same names)
colors   <- dnt_colors(pf_data)
palettes <- dnt_color_palettes(pf_data)
cg_ex    <- ex_cg_data()

# Start with a smaller selection so the first render is quick
default_groups <- if (has_full) c("Drug", "PFAS", "Flame Retardant") else NULL

missing_pkg <- function(pkg) {
  div(class = "alert alert-warning",
      paste(pkg, "is not installed. Run:  Rscript install_packages.R"))
}

n_light <- sprintf("%d x %d", nrow(pf_light$compound$df), nrow(pf_light$endpoint$df))

# Light / Full switch for one "DNT data" sub-tab (each tab has its own)
data_switch <- function(id) {
  tagList(
    radioButtons(
      paste0(id, "_data"), "Data",
      choiceNames = list(
        paste0("Light (Pilot ", n_light, ")"),
        if (has_full) "Full (sidebar selection)"
        else "Full (not available: data/pf_data.rds missing)"
      ),
      choiceValues = list("light", "full"),
      selected = "light", inline = TRUE
    ),
    if (!has_full) tags$script(HTML(sprintf(
      "$(function(){ $('input[name=%s_data][value=full]').prop('disabled', true); });",
      id)))
  )
}

data_note <- p(
  class = "small text-muted mb-1",
  "Light = fixed Pilot subset; Full = Stage / Compound groups / Endpoint groups",
  "from the sidebar. Model, Metric, Grouping and Clustering / display settings",
  "apply to both after", tags$b("Plot"), ". Grey = not tested,",
  "white = tested but not significant."
)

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
                 selected = "float", inline = TRUE),
    checkboxInput(paste0(id, "_curve"),
                  "Dose-response curve (+ cytotoxicity reference) in cell info",
                  TRUE),
    radioButtons(paste0(id, "_layout"), "Sub-heatmap (brush) panel",
                 c("Right" = "right", "Below" = "below", "Off" = "off"),
                 inline = TRUE)
  )
}

# Popover helpers (issue #5): close button + keep the popover inside the window.
# The package moves the popover to <body> and places it at the cursor; after
# its content is rendered, shift it left/up if it would leave the viewport.
ich_popover_js <- tags$script(HTML("
$(document).on('shiny:value', function(e) {
  if (!/_dnt_info$/.test(e.name)) return;
  setTimeout(function() {
    var w = $('#' + e.name).closest('[id$=_output_wrapper]');
    if (!w.length || w.css('position') !== 'absolute') return;
    // click outside the heatmap body -> nothing to show, hide the popover
    if (!$.trim($('#' + e.name).text())) {
      w.css({left: '-10000px', right: 'auto'}); return;
    }
    var left = parseFloat(w.css('left')), top = parseFloat(w.css('top'));
    if (isNaN(left) || isNaN(top)) return;
    var vw = $(window).width(), vh = $(window).height();
    var sx = $(window).scrollLeft(), sy = $(window).scrollTop();
    var ow = w.outerWidth(), oh = w.outerHeight();
    if (left + ow > sx + vw - 8) left = Math.max(sx + 8, left - ow - 16);
    if (top + oh > sy + vh - 8) top = Math.max(sy + 8, sy + vh - oh - 8);
    w.css({left: left + 'px', top: top + 'px', 'z-index': 1080});
  }, 0);
});
$(document).on('click', '.dnt-pop-close', function() {
  $(this).closest('[id$=_output_wrapper]').css({left: '-10000px', right: 'auto'});
});
"))

# ------------------------------------------------------------------------------
# UI
# ------------------------------------------------------------------------------
tab_A <- nav_panel(
  "Clustergrammer", value = "A",
  navset_underline(
    id = "A_sub",
    nav_panel(
      "DNT data", value = "dnt",
      data_switch("A"), data_note,
      p(class = "small text-muted mb-1",
        "Darker red = lower BMC (more potent). Scroll to zoom, double-click to",
        "reset. Clustergrammer sidebar: reorder, dendrogram slider, search, crop.",
        "Fixed tile size: scroll inside the frame for large selections."),
      cg_display_controls("A", tile = "14", animate = TRUE),
      cgHeatmapUI("A_dnt", height = "calc(100vh - 340px)"),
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
  "heatmaply", value = "B",
  if (!has_heatmaply) missing_pkg("heatmaply") else navset_underline(
    id = "B_sub",
    nav_panel(
      "DNT data", value = "dnt",
      data_switch("B"), data_note,
      p(class = "small text-muted mb-1",
        "Hover for details. Drag a box to zoom, double-click to reset.",
        "Camera icon saves a PNG."),
      plotlyOutput("B_dnt", height = "calc(100vh - 280px)")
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
  "ComplexHeatmap", value = "C",
  if (!has_ich) missing_pkg("InteractiveComplexHeatmap") else navset_underline(
    id = "C_sub",
    nav_panel(
      "DNT data", value = "dnt",
      data_switch("C"), data_note,
      p(class = "small text-muted mb-1",
        "Same heatmap as DNT-DIVER today. Click a cell for details and its",
        "dose-response curve with the cytotoxicity reference(s); drag (brush)",
        "an area for a zoomed sub-heatmap + table. Large selections: scroll."),
      ich_display_controls("C"), ich_popover_js,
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
    p("Three libraries to make the DNT-DIVER Integrative Analysis heatmap interactive:",
      tags$b("Clustergrammer"), ",", tags$b("heatmaply"), "and",
      tags$b("InteractiveComplexHeatmap"), "(tabs say \"ComplexHeatmap\")."),
    p("Each library tab has a", tags$b("DNT data"), "sub-tab and an",
      tags$b("Example data"), "sub-tab (the library's own small example)."),
    p("In", tags$b("DNT data"), "each tab has its own", tags$b("Data"), "switch:"),
    tags$ul(
      tags$li(tags$b("Light"), "- a small, fixed Pilot subset (", n_light,
              "compounds x endpoints): instant, easy to read, safe to share."),
      tags$li(tags$b("Full"), "- the full DNT data, selected in the sidebar")
    ),
    tags$ol(
      tags$li("In the sidebar choose Model, Metric, Endpoint grouping and (for",
              "Full) Stage, Compound groups, Endpoint groups."),
      tags$li("Click ", tags$b("Plot"), ". The settings apply to all three tabs,",
              "Light and Full."),
      tags$li("Switch Light / Full in a tab, or switch tabs to compare. Tabs can",
              "show different data (e.g. Light in one, Full in another).")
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
                tags$td("click / hover / double-click; box or popover, with dose-response curve + cytotoxicity reference(s)")),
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
  selected = "A",
  theme = bs_theme(version = 5, preset = "litera"),
  sidebar = sidebar(
    width = 320,
    title = "DNT data selection",
    dntInputsUI("in", pf_data, colors, selected_groups = default_groups),
    hr(),
    p(class = "small text-muted",
      "Light data ignores Stage, Compound groups and Endpoint groups."),
    textOutput("summary")
  ),
  tab_A, tab_B, tab_C, tab_about
)

# ------------------------------------------------------------------------------
# Server
# ------------------------------------------------------------------------------
server <- function(input, output, session) {

  sel <- dntInputsServer("in", pf_data, colors)

  # ---- data sources -----------------------------------------------------------
  # Each "DNT data" sub-tab has its own Light / Full switch (input$<tab>_data).
  # The sidebar settings apply to both; Light keeps its fixed compounds,
  # endpoints and stage.
  pf_of <- function(src) if (identical(src, "full")) pf_data else pf_light
  sel_of <- function(src) {
    s <- sel()
    if (!identical(src, "full")) {
      s$compound <- pf_light$compound$df$id
      s$endpoint <- pf_light$endpoint$df$id
      s$batch    <- pf_light$batch$df$id
    }
    s
  }
  matrix_of <- function(src) {
    s <- sel_of(src)
    dnt_matrix(pf_of(src), s$compound, s$endpoint, s$batch, s$model, s$metric,
               s$endpoint_grouping, colors, s$drop_empty,
               s$endpoint_shorten, s$endpoint_prefix)
  }
  # cached per source: switching Light <-> Full does not recompute
  d_src <- list(light = reactive(matrix_of("light")),
                full  = reactive(matrix_of("full")))
  src <- function(tab) {
    v <- input[[paste0(tab, "_data")]] %||% "light"
    if (!has_full) "light" else v
  }

  output$summary <- renderText({
    x <- d_src$full()
    full <- if (!is.null(x$message)) x$message else
      sprintf("Full: %d compounds x %d endpoints | %d active, %d not tested",
              x$info$n_row, x$info$n_col, x$info$n_active, x$info$n_not_tested)
    if (has_full) full else "Full data not available (light data only)."
  })

  # Which sub-tab is visible ("A_dnt", "B_ex", ...)
  active <- reactive({
    m <- input$main
    if (is.null(m) || m == "about") return("about")
    paste0(m, "_", input[[paste0(m, "_sub")]] %||% "dnt")
  })

  # ============================ A. Clustergrammer =============================
  # clustering (slow, cached per source) and display options (fast) are
  # separate reactives
  cg_net_of <- function(key) reactive({
    x <- d_src[[key]](); s <- sel()
    if (!is.null(x$message)) return(x$message)
    dnt_cg_payload(pf_of(key), metric = s$metric, model = s$model,
                   endpoint_grouping = s$endpoint_grouping, colors = colors,
                   dist_type = s$dist_type, linkage = s$linkage,
                   impute = s$impute, d = x)
  })
  A_net <- list(light = cg_net_of("light"), full = cg_net_of("full"))
  A_dnt_payload <- reactive({
    r <- A_net[[src("A")]]()
    if (is.character(r)) return(r)
    r$make_payload(tile_size = as.numeric(input$A_tile %||% "14"),
                   animate = isTRUE(input$A_animate))
  })
  # animations: on for Light, off for Full (can still be changed by hand)
  observeEvent(input$A_data, {
    updateCheckboxInput(session, "A_animate", value = input$A_data == "light")
  }, ignoreInit = TRUE)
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
      k <- src("B"); x <- d_src[[k]](); s <- sel()
      validate(need(is.null(x$message), x$message))
      withProgress(message = "Building heatmaply", value = 0.5,
        dnt_heatmaply(x, palettes, dist_type = s$dist_type,
                      linkage = s$linkage, impute = s$impute,
                      fontsize = if (k == "light") 9 else 7))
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
        div(class = "small", style = "max-width: 480px;",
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
        width3 = 500,   # info panel / popover: fits the 460 px curve plot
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
            # click outside the heatmap body (labels, annotations, gaps)
            if (is.null(x)) return(if (float) NULL else p(class = "small text-muted",
              paste("No cell selected -", trigger, "a cell of the heatmap body.")))
            if (!float) return(x)
            div(class = "card shadow-sm p-2 bg-white", style = "position: relative;",
                tags$button(type = "button", class = "btn-close dnt-pop-close",
                            `aria-label` = "Close",
                            style = "position: absolute; top: 6px; right: 6px;"),
                x)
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
           float   = input[[paste0(id, "_float")]] %||% "float",
           layout  = input[[paste0(id, "_layout")]] %||% "right",
           tile    = as.numeric(input[[paste0(id, "_tile")]] %||% "5"))
    }

    # DNT: build when the sub-tab is visible and the selection changed
    C_built <- reactiveVal(NULL)
    observe({
      req(active() == "C_dnt")
      k <- src("C"); s <- sel_of(k); o <- ich_opts("C"); pf <- pf_of(k)
      key <- list(k, s, o)
      if (identical(C_built(), key)) return()
      C_built(key)
      output$C_dnt_cell <- renderUI(NULL)
      ids <- if (isTRUE(s$drop_empty)) dnt_active_ids(pf, s) else s
      r <- withProgress(message = "Building ComplexHeatmap", value = 0.5,
        dnt_ich_heatmap(pf, ids$compound, ids$endpoint, s$batch, s$model,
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
      # the curve switch is read when a cell is shown (no heatmap rebuild)
      show_ich(r$ht, "C_dnt_ui", "C_dnt_cell",
               function(i, j) dnt_ich_cell_info(r$mat, r$metric, i, j, r = r,
                                                pf_data = pf,
                                                curve = isTRUE(input$C_curve)),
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
}

shinyApp(ui, server)
