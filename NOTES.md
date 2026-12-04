# clustergrammer-shiny – technical notes

See **README.md** for how to install, start and test the app.

Prototypes of three **interactive clustered heatmaps** in R Shiny, tested with
each library's example data and with DNT-DIVER data, all in one app:

```sh
Rscript -e 'shiny::runApp(launch.browser=TRUE, port=8888)'     # app.R
```

`app.R` tabs: **Clustergrammer** (A), **heatmaply** (B), **ComplexHeatmap**
(C, = InteractiveComplexHeatmap) and **About**. Each library tab has *DNT data*
and *Example data* sub-tabs. *DNT data* has its own Light / Full switch
(`input$A_data`, `B_data`, `C_data`; default Light, the app opens on A):

* Light = `pf_light` with all its compounds / endpoints / stage;
  Full = `pf_data` with the sidebar's Stage / Compound groups / Endpoint groups.
* All other sidebar settings (model, metric, grouping, clustering, display)
  apply to both, after **Plot**.
* `d_src$light()` / `d_src$full()` (and the Clustergrammer networks) are cached
  per source, so switching does not recompute; ComplexHeatmap rebuilds only when
  its tab is visible and (source, selection, options) changed.
* Without `data/pf_data.rds` the Full option is disabled.

Light data: `data/pf_data_light.rds`, built by `data-raw/make_light_data.R`
from `data/pf_data.rds`: Pilot batch only, 40 compounds (up to 2 per compound
group, then most active) x 40 endpoints (most active endpoint of each Pilot
dataset, then most active others, plus up to 6 cytotoxicity reference endpoints
so Selectivity Ratio works). Same structure as pf_data, so all code is
unchanged. `data/pf_data.rds` is git-ignored (internal Phase 1/2 data); without
it `app.R`, `apps/*` and the tests fall back to the light data.
Heavy tabs are built only when opened (C) or rendered lazily by Shiny (A, B).

Single-library apps used during development are in `apps/`
(`app_01_example.R`, `app_02_dnt.R`, `app_03_heatmaply.R`, `app_04_ich.R`,
`app_05_compare.R`, `example_heatmaply.R`, `example_ich.R`).

Packages: heatmaply, ComplexHeatmap and InteractiveComplexHeatmap are in the
project library `rlib/` (loaded by `R/setup.R`); the global R library is not
touched. Clustergrammer needs no extra packages.

Tests: `Rscript --vanilla tests/test_cg_network.R` (50 checks).

## Layout

```
app.R                 the app (3 library tabs with Light/Full switch, About)
data-raw/             make_light_data.R -> data/pf_data_light.rds
apps/                 single-library apps (development)
R/setup.R             adds ./rlib to .libPaths()
R/load_all.R          sources everything for the DNT apps
R/dnt_data.R          DNT data: getHeatmapData() copy, dnt_matrix() (shared by all
                      three), DNT colours/palettes, dnt_cg_payload()
R/dnt_inputs.R        shared sidebar module (stage, groups, model, metric, ...)
R/examples.R          example-data heatmaps (rc_two_cats / mtcars / random matrix)
R/cg_network.R        Clustergrammer: matrix -> JSON (generic)
R/cg_widget.R         Clustergrammer: cgOutput()/renderCg()/clustergrammer() (generic)
R/cg_module.R         Clustergrammer: cgHeatmapUI()/cgHeatmapServer() (generic)
R/hm_heatmaply.R      heatmaply: dnt_heatmaply(d, color_palettes)
R/hm_ich.R            InteractiveComplexHeatmap: dnt_ich_heatmap(), click info
R/dnt_curve.R         dose-response curves for the click popover (issue #5)
R/dnt_heatmap_functions.R  verbatim copy of dnt-diver heatmap_functions.R
cgshiny/              Clustergrammer web assets (iframe page + JS)
integration/          dnt-diver patch (Clustergrammer) + clustergrammer.js patch
data/                 rc_two_cats.txt (Clustergrammer example), pf_data.rds (DNT)
ref/                  reference JSON from clustergrammer-py (for tests)
rlib/                 project R library
```

## Notes on InteractiveComplexHeatmap in app.R

* The UI is created after "Plot", so `InteractiveComplexHeatmapWidget()` is
  used (it renders the UI, then wires `makeInteractiveComplexHeatmap()`); each
  re-plot gets a new heatmap id.
* InteractiveComplexHeatmap loads Font Awesome CSS but not its font files;
  `R/load_all.R` serves them at `/webfonts` so toolbar icons show.

### Display options (issue #2)

`show_ich(ht, ..., opts)` in `app.R`; controls from `ich_display_controls()`.

| Option | Values | How |
|---|---|---|
| Show cell info on | click / hover / dblclick | `action =` of the widget. Hover uses jQuery *mousestop*, so it fires when the mouse rests (one server round trip per cell). |
| Cell info as | box / popover | `output_ui_float = TRUE` + own `output_ui = htmlOutput(<id>_dnt_info)`. |
| Sub-heatmap panel | right / below / off | `layout = "1-(2\|3)"` / `"1\|(2-3)"`; off = `response` without `"brush"`, `layout = "1-3"`. |
| Tile size | 3–6 mm | `dnt_ich_heatmap(tile_mm =)` overrides the body width/height after `getHeatmap()` (copied DNT-DIVER code unchanged). |

Gotchas (all handled in `show_ich()`):
* The floating box is moved to `<body>` by the package, outside the part Shiny
  binds -> `js_code` calls `Shiny.bindAll()` on it.
* The empty popover is 0 x 0 px, so Shiny treats it as hidden ->
  `outputOptions(suspendWhenHidden = FALSE)`.
* The package's default info panel errors (`if: missing value`) on NA cells
  (= "not significant"), so a custom `output_ui` is always used.
* Old floating boxes are removed (`removeUI`) when the heatmap is rebuilt.

## Comparison (DNT data, same selection)

| | Clustergrammer | heatmaply | InteractiveComplexHeatmap |
|---|---|---|---|
| Look | D3, animated, sidebar | plotly | identical to current DNT-DIVER heatmap |
| Colour scale | red/blue + opacity only (no RdYlBu) | **DNT RdYlBu / Reds** | **DNT RdYlBu / Reds** |
| Not tested / not significant | grey / white | grey / white | grey / white |
| Category bars | yes (DNT colours) | yes (DNT colours) | yes (DNT colours + legends) |
| Group splits (gaps) | no | no | **yes** |
| Dendrogram | yes, interactive (slider, click cluster) | yes (static, zoomable) | no (DNT-DIVER orders within groups) |
| Reorder in browser | cluster / rank / variance / alpha / category | no | no |
| Zoom | scroll zoom | drag-box zoom, pan | brush -> sub-heatmap + table |
| Search | yes | no | yes |
| Hover tooltip | yes (custom) | yes (custom) | click info (custom) |
| Events to Shiny | tile, dendrogram cluster, crop | plotly events (`event_data`) | `click_action`, `brush_action` |
| Full data 308 x 188 | ~2 s, smooth | ~2 s build; heavy (~30 MB widget) | ~4 s; 3300 x 4500 px PNG |
| Extra deps | vendored JS (old D3 v3, in iframe) | heatmaply (CRAN) | InteractiveComplexHeatmap (Bioc) |
| Maintenance | JS last updated 2023 | active (CRAN 2025) | active (Bioc 3.24) |
| Licence | MIT vs CC BY-NC-SA ambiguity | GPL-2/3 | MIT |
| Integration effort | medium (done, patch tested) | low | lowest (reuses existing heatmap) |

Notes:
* heatmaply: "not significant" is drawn with a value just above the colour
  range (white band at top of colour bar); "not tested" is NA shown on a grey
  panel background.
* InteractiveComplexHeatmap: the heatmap is a fixed-size image; large
  selections need scrolling. Uses `InteractiveComplexHeatmapWidget()` because
  the UI is generated dynamically after "Plot".
* Clustergrammer details below.

## Clustergrammer details

### How it works

```
R matrix ──make_cg_network()──> network list ──clustergrammer()──> JSON payload
   │                                                                  │ renderCg()
   ▼                                                                  ▼
Shiny page (jQuery 3 / BS5) ── postMessage ──> <iframe cg.html> (D3 v3 / jQuery 1.11 / BS3)
   ▲                                                                  │
   └──── input$<id>_tile_click / _dendro_click / _matrix_update ◄─────┘
```

* **iframe isolation**: Clustergrammer needs old D3 v3, jQuery 1.11 and
  Bootstrap 3. The iframe keeps them away from DNT-DIVER (jQuery 3.7,
  Bootstrap 5.3). Tested: no conflicts, works in a hidden `nav_panel` tab.
* **R builds the JSON** and matches clustergrammer-py: the example
  data gives the same cluster order, rank, variance rank and dendrogram groups
  as Clustergrammer's own reference JSON (see tests).
* **Events back to Shiny**: tile click `(row, col, value)`, dendrogram cluster
  click `(inst_rc, names)` and matrix update after crop/filter `(rows, cols)`.
  These could feed other tabs, e.g. send a clicked compound cluster to
  Concentration Response.

### DNT data mapping (`dnt_cg_payload()`)

| DNT-DIVER                      | Clustergrammer                                  |
|--------------------------------|-------------------------------------------------|
| compound x endpoint log10 value | matrix (same `getHeatmapData()` logic)         |
| BMC                            | `log10(upper / BMC)`, upper = next power of 10 above max BMC → **lower BMC (more potent) = darker red** |
| Selectivity Ratio              | `log10(SR)`, SR > 1 only (as DNT-DIVER)         |
| not tested (-999)              | grey tile                                       |
| not significant (NA)           | white (blank) tile                              |
| clustering                     | missing → median (as DNT-DIVER); euclidean / average default; "zero" option |
| Compound Group / Tag           | row categories (DNT palettes)                   |
| Endpoint Group or KNDP / e-KNDP| column categories (DNT palettes)                |
| multi-batch compounds          | one row per batch, "Name (Phase 1)"             |
| tooltip                        | compound, CASRN, DTXSID, group, tag, unit, endpoint, dataset, status, BMC/SR, log10 |

Full data size (all stages, 308 x 188): JSON ~2.4 MB, built in ~2 s in R;
browser renders 58k tiles fine (Clustergrammer downsamples when zoomed out).

### Integration into DNT-DIVER (tested on a copy, both modes work)

1. Copy `R/cg_*.R` and `R/dnt_data.R` → `dnt-diver/R/cg/`, and `cgshiny/` →
   `dnt-diver/cgshiny/`.
2. Apply `integration/dnt-diver-heatmap.patch`:
   * `R/global.R`: `source()` the 4 files + `cg_register("cgshiny")`
   * `R/modules/heatmap.R`: a **"Heatmap type: Static / Interactive"** radio
     under Plot Options; in the `submit_plot` observer, if interactive:
     ```r
     cg <- dnt_cg_payload(pf_data, compound, endpoint, batch, model, metric,
                          endpoint_grouping,
                          colors = dnt_colors(pf_data, from = color_palettes), ...)
     output$cg <- renderCg(if (!is.null(cg$message)) cg$message else cg$payload)
     output$plotUI <- renderUI(cgOutput(NS(id, "cg"), height = "calc(100vh - 120px)"))
     ```
   The static ComplexHeatmap, PDF and CSV downloads are unchanged. Colours
   follow the app's **Color Palettes** tab.
3. For the active golem repo `NIEHS/dntdiver`: same files. Put `cgshiny/` in
   `inst/app/www/` or `inst/cgshiny`, call
   `cg_register(app_sys("cgshiny"))` in `golem_add_external_resources()`, and use
   `heatmap_server.R` `submit_plot` + `heatmap_ui.R` the same way. Use
   `dplyr::`/`.data` style already used there; no new Imports besides
   `jsonlite`/`htmltools`, which are shiny dependencies.

The generic part (`cg_network.R`, `cg_widget.R`, `cg_module.R`, `cgshiny/`)
has no DNT code, so it can be reused for SEAZIT-DIVER. Only a
`seazit_data.R` like `dnt_data.R` would be needed.

### Tile size and animations (issue #1)

`clustergrammer(..., tile_size = NULL, animate = TRUE)`; DNT:
`dnt_cg_payload()$make_payload(tile_size, animate)` re-builds only the JSON, so
changing these does not re-cluster.

* **Tile size.** Clustergrammer always fits the matrix to its container. With
  `tile_size > 0`, `cg.html` renders, reads the margins Clustergrammer computed
  (labels, category bars, dendrogram, sidebar), sets the container to
  `margins + n * tile`, and calls `resize_viz()` (twice: label font size depends
  on tile size). The frame scrolls. Re-applied after crop/filter. Measured:
  14 px -> 13.8 px tiles, 20 px -> 19.7 px.
* **Animations.** `cg.html` wraps D3 v3 `transition.duration()/.delay()` (and
  the default 250 ms) to 0 inside the iframe only. No change to
  `clustergrammer.js`.
* **Timings** (headless Chrome, M-series Mac, CurveP BMC):

  | Selection | Tiles | Render | Reorder rows, anim. ON | anim. OFF |
  |---|---|---|---|---|
  | 3 groups (74 x 179) | 13 246 | ~1.2–1.4 s | **~2.5 s** (sliding) | **~0.05–0.08 s** |
  | all groups (301 x 184) | 26 128 | ~3.1 s | ~0.06–0.26 s | ~0.06–0.26 s |

  Clustergrammer already skips reorder animations above 20 000 tiles
  (`def_large_matrix`), so the switch matters for medium selections; first
  render time is the same. Zoom/pan frame times (median 17 ms, p95 ~35 ms) are
  the same with and without animations and fixed tiles - lag on the full
  data is mostly the 26 000 SVG tiles, not the animations.

### Dose-response popover (issue #5)

Clicking a cell (default: click + popover) shows the cell text and a plot of
the fitted dose-response curves of the cell's endpoint and of **all** its
cytotoxicity reference endpoints (`pf_data$endpoint$ref_map`, the Selectivity
Ratio map; 150 endpoints in the full data have a reference, 60 have more than one).

* `R/dnt_curve.R`: `dnt_curve_data()` (lowest-BMC fit per compound/endpoint/stage
  as DNT-DIVER), `dnt_curve_plot()` (ggplot2: CurveP solid + points, Hill
  dashed `vmax / (1 + (k/x)^n)`, BMR dotted, BMC tick; sidebar model thicker),
  `dnt_curve_img()` (inline 2x PNG via ragg, ~0.2 s).
* **Fitted curves only** - raw measured points are in the DNT-DIVER SQLite
  database (`response` table), not in `pf_data`, and are not shown.
* Cell -> ids: labels are not unique, so the copied `processHeatmapData()`
  returns the ordered `compound_info` / `endpoint_info` (one local change,
  marked in the file header). The stage comes from the row ("(Phase 1)") or,
  for single-stage compounds, from the selected stages.
* Light data: `make_light_data.R` also keeps the fits of the reference
  endpoints of the 40 light endpoints (`endpoint$ref_df`, 20 extra endpoints);
  they are not heatmap columns (153 KB).
* Popover: close button (×), shifted left/up to stay in the window, hidden
  when the click is outside the heatmap body; `width3 = 500`. The *Dose-response
  curve* checkbox is read at click time (no heatmap rebuild).

### Stale timers

Clustergrammer schedules delayed work (`setTimeout(fn, ms, cgm)`, e.g. a resize
0.5–2.5 s after render). If the heatmap is replaced before that (e.g. quick
Light -> Full switch), the old root is gone and the callback throws
`Cannot read properties of null (reading 'getComputedStyle')`. `cg.html`
wraps `setTimeout` inside the iframe and skips callbacks whose `cgm`/`params`
root no longer exists.

### Clustergrammer limitations

1. **Colour model**: Clustergrammer colours by sign (red/blue) and opacity
   = |value|. It **cannot use a sequential/diverging palette** like the current
   RdYlBu BMC scale. To show "potency" we map BMC to a positive intensity
   (darker red = lower BMC). Colours are set with `tile_colors`.
2. **No split gaps**: DNT-DIVER splits rows by compound group and columns by
   assay. Clustergrammer has no gaps; the closest options are category colour
   bars plus the built-in "reorder by category" (click a category bar title).
   Clustering is global, not within groups.
3. **Grey vs white**: not-tested = grey tile (Clustergrammer's "NaN" style).
   Not-significant = blank.
4. **Old, unmaintained JS**: Clustergrammer.js was last updated Jan 2023 and
   uses D3 v3 and jQuery 1.11 (only inside the iframe). Two small local patches
   (`integration/clustergrammer-js.patch`) add a custom tooltip and a compact
   grey-tile matrix.
5. **Licence**: the repo has `LICENSE` = MIT (2020) at root, but
   `LICENSES/LICENSE` = CC BY-NC-SA 4.0. Both are kept in
   `cgshiny/clustergrammer/`. Check this before public deployment.
6. Clustergrammer's sidebar "Search" and "Crop" work. The Enrichr / gene
   features don't apply and are not loaded.
7. Built-in Clustergrammer download is SVG / PNG / matrix TSV. The existing PDF
   download stays on the static heatmap.
