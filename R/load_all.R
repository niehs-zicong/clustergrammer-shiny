# Source everything the demo apps need (run from the project folder)
source("R/setup.R")
suppressPackageStartupMessages({
  library(shiny)
  library(bslib)
  library(dplyr)
})
source("R/cg_network.R")
source("R/cg_widget.R")
source("R/cg_module.R")
source("R/dnt_data.R")
source("R/dnt_inputs.R")

# Optional libraries (installed in rlib/ by install_packages.R)
has_heatmaply <- requireNamespace("heatmaply", quietly = TRUE)
has_ich <- requireNamespace("InteractiveComplexHeatmap", quietly = TRUE) &&
  requireNamespace("ComplexHeatmap", quietly = TRUE)

if (has_heatmaply) {
  suppressPackageStartupMessages(library(plotly))
  source("R/hm_heatmaply.R")
}
if (has_ich) {
  suppressPackageStartupMessages({
    library(ComplexHeatmap)
    library(InteractiveComplexHeatmap)
  })
  source("R/dnt_heatmap_functions.R")
  source("R/hm_ich.R")
  source("R/dnt_curve.R")
  # InteractiveComplexHeatmap only serves fontawesome/css; its CSS then asks
  # for /webfonts/* (404 -> missing toolbar icons). Serve the font files.
  fa_fonts <- system.file("fontawesome", "webfonts", package = "fontawesome")
  if (nzchar(fa_fonts)) shiny::addResourcePath("webfonts", fa_fonts)
}
if (!has_heatmaply || !has_ich) {
  message("Some packages are missing - run:  Rscript install_packages.R")
}

cg_register("cgshiny")
