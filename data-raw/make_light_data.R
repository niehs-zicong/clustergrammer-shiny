# ==============================================================================
# Build data/pf_data_light.rds - a small, Pilot-only subset of DNT-DIVER data
#
# Run from the project folder:  Rscript data-raw/make_light_data.R
# Needs data/pf_data.rds (copy of dnt-diver/data/pf_data.rds).
#
# Selection (deterministic):
#   * Pilot batch only (the stage that DNT-DIVER's public deployment shows)
#   * 40 endpoints: the most active endpoint of every Pilot dataset, then the
#     most active remaining endpoints
#   * 40 compounds: up to 2 per compound group, then the most active remaining
#   * Activity = CurveP BMC available
# Output has the same structure as pf_data, so all app code works unchanged.
# ==============================================================================
suppressPackageStartupMessages(library(dplyr))

n_compound <- 40
n_endpoint <- 40

x <- readRDS("data/pf_data.rds")
pilot <- x$batch$df$id[x$batch$df$name == "Pilot"]

ep_fit  <- x$endpoint$df$id[x$endpoint$df$fit]
pil_cmp <- unique(x$compound$batch_map$id[x$compound$batch_map$batch == pilot])
pil_ep  <- intersect(unique(x$endpoint$batch_map$id[x$endpoint$batch_map$batch == pilot]),
                     ep_fit)

active <- x$curvep |>
  filter(batch == pilot, compound %in% pil_cmp, endpoint %in% pil_ep, !is.na(bmd))

# ---- endpoints ----------------------------------------------------------------
# Non-reference (neuro/developmental) endpoints, plus at most one cytotoxicity
# reference endpoint per dataset so that the Selectivity Ratio metric works.
ea <- active |>
  count(endpoint, name = "n") |>
  left_join(x$endpoint$df |> select(id, provider, dataset, is_ref),
            by = c(endpoint = "id")) |>
  mutate(ds = paste(provider, dataset)) |>
  arrange(desc(n), endpoint)

non_ref <- ea |> filter(!is_ref)
e_first <- non_ref |> group_by(ds) |> slice(1) |> ungroup() |> pull(endpoint)
refs <- ea |> filter(is_ref) |> group_by(ds) |> slice(1) |> ungroup() |> pull(endpoint)
n_ref <- min(length(refs), 6)
e_sel <- head(c(e_first, setdiff(non_ref$endpoint, e_first)), n_endpoint - n_ref)
e_sel <- c(e_sel, head(refs[ea$ds[match(refs, ea$endpoint)] %in%
                              ea$ds[match(e_sel, ea$endpoint)]], n_ref))

# ---- compounds ----------------------------------------------------------------
ca <- active |>
  filter(endpoint %in% e_sel) |>
  count(compound, name = "n") |>
  left_join(x$compound$df |> select(id, group), by = c(compound = "id")) |>
  arrange(desc(n), compound)
c_first <- ca |> group_by(group) |> slice(1:2) |> ungroup() |> pull(compound)
c_sel <- head(c(c_first, setdiff(ca$compound, c_first)), n_compound)

# ---- assemble a pf_data-shaped list -------------------------------------------
# choices = picker choices for the selected batch, built like DNT-DIVER's
# get_choices(): named list (group) of named lists (label -> id)
make_choices <- function(df, split_by) {
  o <- order(tolower(df$name))
  ch <- stats::setNames(df$id[o], df$label[o])
  lapply(split(ch, split_by[o]), as.list)
}

light <- list()

light$batch <- list(
  df = x$batch$df |> filter(id == pilot),
  choices = x$batch$choices[x$batch$choices == pilot],
  selected = pilot
)

cdf <- x$compound$df |> filter(id %in% c_sel)
light$compound <- list(
  df = cdf,
  batch_map = x$compound$batch_map |> filter(id %in% c_sel, batch == pilot),
  choices = make_choices(cdf, cdf$group),
  pc = intersect(x$compound$pc, c_sel),
  nc = intersect(x$compound$nc, c_sel)
)

edf <- x$endpoint$df |> filter(id %in% e_sel)
light$endpoint <- list(
  df = edf,
  batch_map = x$endpoint$batch_map |> filter(id %in% e_sel, batch == pilot),
  choices = make_choices(edf, paste0(edf$provider, " (pilot) ", edf$dataset)),
  split = x$endpoint$split,
  ref_map = x$endpoint$ref_map |> filter(endpoint %in% e_sel)
)

# Cytotoxicity reference endpoints of the selected endpoints (for the
# dose-response popover, issue #5). Their fits are kept, but they are NOT
# heatmap columns: endpoint$df stays 40 rows, the extra endpoints go to
# endpoint$ref_df.
ref_ids <- setdiff(unique(unlist(light$endpoint$ref_map$cytotox_ctrl)), e_sel)
light$endpoint$ref_df <- x$endpoint$df |> filter(id %in% ref_ids)
e_fit <- c(e_sel, ref_ids)

light$curvep <- x$curvep |> filter(batch == pilot, compound %in% c_sel, endpoint %in% e_fit)
light$hill   <- x$hill   |> filter(batch == pilot, compound %in% c_sel, endpoint %in% e_fit)

saveRDS(light, "data/pf_data_light.rds", compress = "xz")

cat(sprintf(
  "data/pf_data_light.rds: %d compounds (%d groups) x %d endpoints (%d datasets, %d reference), +%d extra reference endpoints for curves, %d CurveP + %d Hill rows, %.0f KB\n",
  nrow(cdf), n_distinct(cdf$group), nrow(edf),
  n_distinct(paste(edf$provider, edf$dataset)), sum(edf$is_ref),
  nrow(light$endpoint$ref_df),
  nrow(light$curvep), nrow(light$hill), file.size("data/pf_data_light.rds") / 1024))
