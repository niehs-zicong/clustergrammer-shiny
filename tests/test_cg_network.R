# ==============================================================================
# Plain-R tests (no testthat needed). Run from project root:
#   Rscript --vanilla tests/test_cg_network.R
# ==============================================================================
source("R/setup.R")
suppressMessages(library(dplyr))
source("R/cg_network.R")
source("R/cg_widget.R")
source("R/dnt_data.R")

n_fail <- 0
check <- function(desc, ok) {
  if (isTRUE(ok)) cat("ok   ", desc, "\n") else {
    cat("FAIL ", desc, "\n"); n_fail <<- n_fail + 1
  }
}
is_perm0 <- function(x, n) identical(sort(as.integer(x)), 0:(n - 1))
nodes_ok <- function(nodes, n) {
  is_perm0(sapply(nodes, `[[`, "clust"), n) &&
    is_perm0(sapply(nodes, `[[`, "rank"), n) &&
    is_perm0(sapply(nodes, `[[`, "rankvar"), n) &&
    all(sapply(nodes, function(z) length(z$group) == 11))
}

# ---- 1. reproduce clustergrammer-py output for rc_two_cats ------------------
ex <- read_cg_tsv("data/rc_two_cats.txt")
net <- make_cg_network(ex$mat, ex$row_cats, ex$col_cats)
ref <- jsonlite::fromJSON("ref/mult_view.json", simplifyVector = FALSE)
rn <- sub("^[^:]*: ", "", sapply(ref$row_nodes, `[[`, "name"))
cn <- sub("^[^:]*: ", "", sapply(ref$col_nodes, `[[`, "name"))
names_r <- sapply(net$row_nodes, `[[`, "name")
names_c <- sapply(net$col_nodes, `[[`, "name")
get <- function(nodes, k, nm) setNames(sapply(nodes, `[[`, k), nm)

check("example: dims 38 x 29", length(net$row_nodes) == 38 && length(net$col_nodes) == 29)
for (k in c("clust", "rank", "rankvar")) {
  check(paste("example: row", k, "== clustergrammer-py"),
        identical(as.integer(get(net$row_nodes, k, names_r)[rn]),
                  as.integer(get(ref$row_nodes, k, rn))))
  check(paste("example: col", k, "== clustergrammer-py"),
        identical(as.integer(get(net$col_nodes, k, names_c)[cn]),
                  as.integer(get(ref$col_nodes, k, cn))))
}
same_partition <- function(a, b) nrow(unique(cbind(a, b))) == length(unique(a)) &&
  length(unique(a)) == length(unique(b))
og <- t(sapply(net$row_nodes, function(z) unlist(z$group))); rownames(og) <- names_r
rg <- t(sapply(ref$row_nodes, function(z) unlist(z$group))); rownames(rg) <- rn
check("example: row dendrogram groups == clustergrammer-py (11 cuts)",
      all(sapply(1:11, function(k) same_partition(og[rn, k], rg[, k]))))
check("example: categories present", !is.null(net$row_nodes[[1]][["cat-0"]]) &&
        !is.null(net$col_nodes[[1]][["cat-1"]]))
check("example: views N_row_sum + N_row_var", length(net$views) == 6)

# ---- 2. edge cases ----------------------------------------------------------
m1 <- matrix(1.5, 1, 1, dimnames = list("a", "b"))
n1 <- make_cg_network(m1)
check("1x1 works", nodes_ok(n1$row_nodes, 1) && nodes_ok(n1$col_nodes, 1))

m2 <- matrix(c(1, NA, 3), 1, 3, dimnames = list("a", c("x", "y", "z")))
n2 <- make_cg_network(m2)
check("1xN works", nodes_ok(n2$row_nodes, 1) && nodes_ok(n2$col_nodes, 3))
check("NA displayed as 0", n2$mat[1, 2] == 0)

m3 <- matrix(NA_real_, 4, 3, dimnames = list(letters[1:4], LETTERS[1:3]))
n3 <- make_cg_network(m3)
check("all-NA works", nodes_ok(n3$row_nodes, 4) && all(n3$mat == 0))

m4 <- matrix(0, 5, 4, dimnames = list(letters[1:5], LETTERS[1:4]))
n4 <- make_cg_network(m4, dist_type = "cosine")
check("all-zero (cosine) works", nodes_ok(n4$row_nodes, 5))

set.seed(1)
m5 <- matrix(rnorm(60), 12, 5,
             dimnames = list(c("a_b", "a_b", "x: y", "c#1", letters[1:8]), LETTERS[1:5]))
n5 <- make_cg_network(m5, dist_type = "euclidean", linkage = "ward.D2")
nm5 <- sapply(n5$row_nodes, `[[`, "name")
check("duplicate / unsafe names made unique & safe",
      !anyDuplicated(nm5) && !any(grepl("_|: |#", nm5)))

g <- matrix(FALSE, 12, 5); g[1, 1] <- TRUE
n6 <- make_cg_network(m5, grey = g)
check("grey -> mat_orig with NA", is.na(n6$mat_orig[1, 1]) && !is.na(n6$mat_orig[2, 2]))
js <- cg_network_json(n6)
check("mat_orig NA serialised as null", grepl('"mat_orig":[[null', js, fixed = TRUE))

n7 <- make_cg_network(m5, row_cats = list(G = rep(c("p", "q", NA), 4)),
                      cat_colors = list(G = c(p = "#112233FF")))
cc <- n7$cat_colors$row$`cat-0`
check("cat_colors: user colour, alpha stripped, NA grey",
      cc[["G: p"]] == "#112233" && cc[["G: NA"]] == "#eeeeee" && !is.null(cc[["G: q"]]))

# ---- 3. DNT data ------------------------------------------------------------
# Full data is not in git; if it is missing, sections 3-6 run on the light data
has_full <- file.exists("data/pf_data.rds")
pf <- readRDS(if (has_full) "data/pf_data.rds" else "data/pf_data_light.rds")
if (!has_full) cat("note data/pf_data.rds missing - using light data\n")
b <- pf$batch$df$id
cmp <- dnt_compounds_in_stage(pf, b)
ep <- dnt_endpoints_in_stage(pf, b)

r <- dnt_cg_payload(pf, cmp, ep, b)
check("DNT CurveP BMC builds (all data)", inherits(r$payload, "cg_payload") &&
        (!has_full || (r$info$n_row > 250 && r$info$n_col > 150)))
check("DNT payload is valid JSON", jsonlite::validate(unclass(r$payload)))

r <- dnt_cg_payload(pf, cmp, ep, b, model = "hill", metric = "selectivity_ratio",
                    endpoint_grouping = "group", drop_empty = TRUE)
check("DNT Hill SR Key-Process builds",
      inherits(r$payload, "cg_payload") &&
        !is.null(r$net$col_nodes[[1]][["cat-1"]]))  # KNDP + e-KNDP

r <- dnt_cg_payload(pf, cmp[1], ep[1], b)
check("DNT 1 compound x 1 endpoint", inherits(r$payload, "cg_payload"))

r <- dnt_cg_payload(pf, integer(0), ep, b)
check("DNT empty selection -> message", !is.null(r$message))

ref_ep <- pf$endpoint$df$id[pf$endpoint$df$is_ref]
r <- dnt_cg_payload(pf, cmp, ref_ep[1], b, metric = "selectivity_ratio")
check("DNT SR with only reference endpoints -> message", !is.null(r$message))

# Compound tested in several batches gets one row per batch (full data only)
if (has_full) {
  dup <- pf$curvep |> distinct(compound, batch) |> count(compound) |>
    filter(n > 1) |> pull(compound)
  r <- dnt_cg_payload(pf, dup[1:3], ep, b)
  check("DNT multi-batch compounds -> one row per batch",
        r$info$n_row > 3 &&
          any(grepl("\\((Pilot|Phase \\d)\\)$", sapply(r$net$row_nodes, `[[`, "name"))))
}

# ---- 4. shared matrix --------------------------------------------------------
d <- dnt_matrix(pf, cmp, ep, b)
check("dnt_matrix: status levels",
      setequal(unique(as.vector(d$status)), c("active", "not significant", "not tested")))
check("dnt_matrix: NA exactly where not active",
      identical(is.na(d$logv), d$status != "active"))
check("dnt_matrix: hovertext same dim", identical(dim(d$hovertext), dim(d$logv)))
check("dnt_matrix: unique labels", !anyDuplicated(rownames(d$logv)) &&
        !anyDuplicated(colnames(d$logv)))

# ---- 5. heatmaply -----------------------------------------------------------
if (requireNamespace("heatmaply", quietly = TRUE)) {
  suppressPackageStartupMessages(library(plotly))
  source("R/hm_heatmaply.R")
  pal <- dnt_color_palettes(pf)
  p <- suppressWarnings(dnt_heatmaply(d, pal))
  main <- Filter(function(t) identical(t$type, "heatmap") &&
                   identical(dim(t$z), dim(d$logv)), p$x$data)
  check("heatmaply: plotly object with main heatmap (same dims)",
        inherits(p, "plotly") && length(main) == 1)
  cs <- main[[1]]$colorscale        # data.frame(position, colour)
  cs <- as.matrix(cs); first <- tolower(cs[1, 2]); last <- tolower(cs[nrow(cs), 2])
  check("heatmaply: DNT colour scale (red low, white top)",
        first %in% c("#d73027", "rgba(215,48,39,1)") && last %in% c("#ffffff", "rgba(255,255,255,1)"))
  check("heatmaply: grey background for not tested",
        any(vapply(p$x$layout$shapes, function(s) identical(s$fillcolor, "#CCCCCC"), logical(1))))
  d2 <- dnt_matrix(pf, cmp[1:40], ep, b, "hill", "selectivity_ratio", "group",
                   drop_empty = TRUE)
  check("heatmaply: Hill SR Key Process",
        inherits(suppressWarnings(dnt_heatmaply(d2, pal)), "plotly"))
  check("heatmaply: single compound",
        inherits(suppressWarnings(dnt_heatmaply(dnt_matrix(pf, cmp[1], ep, b), pal)), "plotly"))
} else cat("skip  heatmaply not installed\n")

# ---- 6. InteractiveComplexHeatmap ----------------------------------------------
if (requireNamespace("InteractiveComplexHeatmap", quietly = TRUE)) {
  suppressPackageStartupMessages(library(ComplexHeatmap))
  source("R/dnt_heatmap_functions.R"); source("R/hm_ich.R"); source("R/dnt_curve.R")
  r <- dnt_ich_heatmap(pf, cmp[1:50], ep, b)
  check("ICH: drawn HeatmapList + size", inherits(r$ht, "HeatmapList") &&
          length(r$size) == 2 && all(r$size > 100))
  r2 <- dnt_ich_heatmap(pf, cmp[1:30], ep, b, "hill", "selectivity_ratio", "group")
  check("ICH: Hill SR Key Process", inherits(r2$ht, "HeatmapList"))
  info <- as.character(dnt_ich_cell_info(r$mat, "bmd", 1, 1))
  check("ICH: click info text", grepl("Compound:", info) && grepl("Status:", info))
  check("ICH: empty -> message", !is.null(dnt_ich_heatmap(pf, integer(0), ep, b)$message))
} else cat("skip  InteractiveComplexHeatmap not installed\n")

# ---- 7. example builders used by app.R --------------------------------------
source("R/examples.R")
check("examples: Clustergrammer payload",
      inherits(ex_cg_payload(ex_cg_data()), "cg_payload"))
if (requireNamespace("heatmaply", quietly = TRUE)) {
  check("examples: heatmaply mtcars", inherits(suppressWarnings(ex_heatmaply()), "plotly"))
}
if (requireNamespace("InteractiveComplexHeatmap", quietly = TRUE)) {
  check("examples: ICH random matrix", inherits(ex_ich_heatmap()$ht, "HeatmapList"))
}

# ---- 8. light (Pilot) data ------------------------------------------------------
pl <- readRDS("data/pf_data_light.rds")
check("light: 40 compounds x 40 endpoints",
      nrow(pl$compound$df) == 40 && nrow(pl$endpoint$df) == 40)
check("light: Pilot batch only",
      identical(pl$batch$df$name, "Pilot") &&
        all(c(pl$curvep$batch, pl$hill$batch) == pl$batch$df$id))
check("light: has reference endpoints for SR", sum(pl$endpoint$df$is_ref) >= 1)
dl <- dnt_matrix(pl, pl$compound$df$id, pl$endpoint$df$id, pl$batch$df$id,
                 drop_empty = TRUE)
check("light: dnt_matrix builds", is.null(dl$message) && nrow(dl$logv) > 30)
check("light: Clustergrammer payload",
      inherits(dnt_cg_payload(pl, d = dl)$payload, "cg_payload"))
if (requireNamespace("heatmaply", quietly = TRUE)) {
  check("light: heatmaply", inherits(suppressWarnings(
    dnt_heatmaply(dl, dnt_color_palettes(pf))), "plotly"))
}
if (requireNamespace("InteractiveComplexHeatmap", quietly = TRUE)) {
  rl <- dnt_ich_heatmap(pl, unique(dl$cinfo$id), dl$einfo$id, pl$batch$df$id,
                        color_palettes = dnt_color_palettes(pf))
  check("light: ICH", inherits(rl$ht, "HeatmapList"))
}
dsr <- dnt_matrix(pl, pl$compound$df$id, pl$endpoint$df$id, pl$batch$df$id,
                  "hill", "selectivity_ratio", "group", drop_empty = TRUE)
check("light: Hill SR Key Process", is.null(dsr$message))

# ---- 9. display options (issues #1, #2) ----------------------------------------
pr <- dnt_cg_payload(pl, d = dl)
o0 <- jsonlite::fromJSON(pr$payload)$options
check("CG default: fit to window + animations on",
      o0$tile_size == 0 && isTRUE(o0$animate))
o1 <- jsonlite::fromJSON(pr$make_payload(tile_size = 14, animate = FALSE))$options
check("CG make_payload: tile_size 14, animate FALSE",
      o1$tile_size == 14 && identical(o1$animate, FALSE))
check("CG make_payload keeps the network",
      identical(jsonlite::fromJSON(pr$make_payload(10))$network,
                jsonlite::fromJSON(pr$payload)$network))
if (requireNamespace("InteractiveComplexHeatmap", quietly = TRUE)) {
  sz <- lapply(c(3, 5, 6), function(t)
    dnt_ich_heatmap(pl, unique(dl$cinfo$id), dl$einfo$id, pl$batch$df$id,
                    color_palettes = dnt_color_palettes(pf), tile_mm = t)$size)
  check("ICH tile_mm: 3 < 5 < 6 mm gives growing image",
        sz[[1]][1] < sz[[2]][1] && sz[[2]][1] < sz[[3]][1] &&
          sz[[1]][2] < sz[[2]][2] && sz[[2]][2] < sz[[3]][2])
  check("ICH tile_mm 5 = DNT-DIVER default size",
        identical(sz[[2]], rl$size))
}

# ---- 10. dose-response popover (issue #5) ---------------------------------------
if (requireNamespace("InteractiveComplexHeatmap", quietly = TRUE)) {
  m <- rl$ht@ht_list[[1]]@matrix
  check("ICH ids: one compound/endpoint row per heatmap row/col",
        nrow(rl$compound_info) == nrow(m) && nrow(rl$endpoint_info) == ncol(m))
  check("ICH ids: labels match heatmap rows",
        all(stringr::str_trunc(rl$compound_info$label, 75, "center") == rownames(m)))
  check("ICH ids: endpoint ids match heatmap cols",
        all(stringr::str_trunc(pl$endpoint$df$short_name[match(rl$endpoint_info$id,
                                                               pl$endpoint$df$id)],
                               45, "center") == colnames(m)))

  # light data: every endpoint with a reference has the reference fits
  rm <- pl$endpoint$ref_map
  refs <- unique(unlist(rm$cytotox_ctrl))
  check("light: all reference endpoints have fits",
        all(refs %in% c(pl$curvep$endpoint, pl$hill$endpoint)))
  check("light: reference endpoints are not heatmap columns",
        !any(setdiff(refs, pl$endpoint$df$id) %in% pl$endpoint$df$id) &&
          nrow(pl$endpoint$df) == 40)

  # active cell with a reference
  act <- pl$curvep[!is.na(pl$curvep$bmd) & pl$curvep$endpoint %in% rm$endpoint &
                     !pl$curvep$endpoint %in% refs, ][1, ]
  cd <- dnt_curve_data(pl, act$compound, NA, act$endpoint, pl$batch$df$id)
  check("curve: target + reference curves",
        is.null(cd$message) && cd$n_ref >= 1 &&
          length(unique(cd$curves$curve)) == 1 + cd$n_ref)
  check("curve: CurveP and Hill lines", all(c("CurveP", "Hill") %in% cd$curves$model))
  img <- as.character(dnt_curve_html(pl, act$compound, NA, act$endpoint, pl$batch$df$id))
  check("curve: inline PNG", grepl("^<img src=\"data:image/png;base64,", img))

  # not tested cell
  nt <- dnt_curve_data(pl, act$compound, NA, -1L, pl$batch$df$id)
  check("curve: not tested -> message", identical(nt$message, "Not tested - no curve"))

  # full data: an endpoint with several references -> all shown
  frm <- pf$endpoint$ref_map
  if (has_full) {
  multi <- frm$endpoint[lengths(frm$cytotox_ctrl) > 1]
  fx <- pf$curvep[pf$curvep$endpoint %in% multi & !is.na(pf$curvep$bmd), ][1, ]
  fcd <- dnt_curve_data(pf, fx$compound, NA, fx$endpoint, pf$batch$df$id)
  check("curve: all references (multi-reference endpoint)",
        fcd$n_ref == length(frm$cytotox_ctrl[[match(fx$endpoint, frm$endpoint)]]) &&
          fcd$n_ref > 1)
  }
}

cat("\n", if (n_fail == 0) "ALL TESTS PASSED" else paste(n_fail, "FAILED"), "\n")
quit(status = if (n_fail == 0) 0 else 1)
