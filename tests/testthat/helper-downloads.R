# Data RESY does not ship but downloads with getaca: the published EUNIS-ESy
# releases (from Zenodo) and the country borders at 1:1 million. getaca does
# not download during R CMD check, so the tests that need them run only where
# getaca has them cached already, and are skipped elsewhere (as on CRAN).

# Store the published EUNIS-ESy `versions` in a temporary user store, for the
# rest of the calling test, and return the stored files, named by version.
# Skips when one of them is not cached.
local_eunis_releases <- function(versions, env = parent.frame()) {
  skip_if_not_installed("getaca")
  for (v in versions)
    getaca::getaca_skip_if_unavailable("EUNIS", package = "RESY", version = v)
  withr::local_envvar(R_USER_DATA_DIR = withr::local_tempdir(.local_envir = env),
                      .local_envir = env)
  paths <- vapply(versions, function(v)
    suppressMessages(resy_add_classification(scheme = "EUNIS", version = v))$txt, "")
  invisible(paths)
}

# The file of a published EUNIS-ESy release as getaca cached it. Skips when it
# is not cached.
eunis_release_file <- function(version) {
  skip_if_not_installed("getaca")
  getaca::getaca_skip_if_unavailable("EUNIS", package = "RESY", version = version)
  getaca::getaca("EUNIS", package = "RESY", version = version, quiet = TRUE)
}

# Whether the country borders at 1:1 million can be had.
country_borders_1m <- function() {
  !is.null(RESY:::.resy_gis("europe_resolution_1_epsg25832"))
}

skip_without_country_borders_1m <- function() {
  skip_if_not(country_borders_1m(),
              "the country borders at 1:1 million are not available (getaca downloads them on first use)")
}
