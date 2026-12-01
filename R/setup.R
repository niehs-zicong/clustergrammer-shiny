# Use the project-only package library (rlib/) if it exists.
# Every app sources this first. Packages: see install_packages.R
local({
  here <- if (file.exists("R/setup.R")) "." else ".."
  lib <- normalizePath(file.path(here, "rlib"), mustWork = FALSE)
  if (dir.exists(lib)) .libPaths(unique(c(lib, .libPaths())))
})
