# One-time install of the extra packages into the project library rlib/.
# Run from the project folder:  Rscript install_packages.R
# Your global R library is not modified.
lib <- file.path(getwd(), "rlib")
dir.create(lib, showWarnings = FALSE)
.libPaths(unique(c(lib, .libPaths())))
options(repos = c(CRAN = "https://cloud.r-project.org"))

cran <- c("heatmaply", "plotly", "BiocManager", "circlize", "GetoptLong",
          "kableExtra", "svglite", "clisymbols", "fontawesome", "digest")
bioc <- c("ComplexHeatmap", "InteractiveComplexHeatmap")

miss <- cran[!vapply(cran, requireNamespace, logical(1), quietly = TRUE)]
if (length(miss)) install.packages(miss, lib = lib)

miss <- bioc[!vapply(bioc, requireNamespace, logical(1), quietly = TRUE)]
if (length(miss)) BiocManager::install(miss, lib = lib, update = FALSE, ask = FALSE)

ok <- vapply(c(cran, bioc), requireNamespace, logical(1), quietly = TRUE)
print(ok)
if (!all(ok)) stop("Some packages failed to install") else cat("All packages OK\n")
