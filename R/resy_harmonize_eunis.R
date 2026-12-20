#' Harmonize plot data for EUNIS classification
#'
#' @description
#' `r lifecycle::badge("experimental")`
#' Prepares vegetation plot header data for EUNIS habitat classification.
#' Converts coordinates to EPSG:25832 (ETRS89 / UTM zone 32N), assigns WWF
#' ecoregions and country identifiers, and optionally computes coast/dune
#' flags.
#'
#' Use [resy_check_eunis()] first to verify that the input data meets all
#' requirements before running this function.
#'
#' `Country` is set from the Eurostat GISCO country boundaries at 1:1 million.
#' They are not shipped with RESY: on first use they are downloaded (3 MB)
#' with the getaca package, which checks and caches the file. Without getaca
#' or an internet connection the boundaries at 1:60 million
#' ([europe_resolution_60_epsg25832]) are used with a warning; near a border
#' or the coast they can give the wrong country or none.
#' `options(resy.country_borders = "60M")` uses them without the warning.
#'
#' @param data A data frame or `sf` object containing plot data. If not an
#'   `sf` object, columns `Longitude` and `Latitude` must be present. Darwin
#'   Core names are accepted: `eventID`, `decimalLongitude`, `decimalLatitude`,
#'   `country`, and `minimumElevationInMeters`/`maximumElevationInMeters` for
#'   `Altitude (m)`, which can also be given as `Altitude`.
#' @param source_crs Integer EPSG code of the coordinates in a plain data
#'   frame, in any coordinate reference system; they are converted as needed.
#'   When `NULL` (default), coordinates that are all valid longitudes and
#'   latitudes are read as degrees (EPSG:4326); other coordinates need the code.
#'   Ignored when `data` is an `sf` object, which carries its own CRS.
#'   The optional package `sf` is required for `sf` input and CRS codes other
#'   than 4326, 4258 and 25832.
#' @param run_coast_dunes Logical; if `TRUE`, assigns `Coast_EEA` and
#'   `Dunes_Bohn` flags via spatial intersection.
#' @param coast_buffer Numeric buffer in metres for coastline proximity
#'   (default 5000).
#' @param verbose Logical; if `TRUE`, informational messages about coordinate
#'   interpretation and transformation are shown. Defaults to [interactive()].
#' @return A named list:
#'   \describe{
#'     \item{`sites`}{Tibble of harmonised plot data, geometry dropped,
#'       WGS84 `Longitude` and `Latitude` added, and the same values as
#'       `DEG_LON` and `DEG_LAT`, the header fields EUNIS-ESy reads.}
#'   }
#'   Species names are checked with [resy_check_taxonomy()].
#' @seealso [resy_check_eunis()], [resy_check_taxonomy()], [resy_classify()]
#' @examples
#' plots <- data.frame(
#'   PlotObservationID = c("site_1", "site_2"),
#'   Longitude = c(8.15, 8.35),
#'   Latitude = c(53.55, 53.65)
#' )
#'
#' harmonized <- resy_harmonize_eunis(
#'   data = plots,
#'   source_crs = 4326,
#'   verbose = FALSE
#' )
#'
#' harmonized$sites
#' @export
resy_harmonize_eunis <- function(
    data,
    source_crs      = NULL,
    run_coast_dunes = FALSE,
    coast_buffer    = 5000,
    verbose = interactive()
    ) {

  # ---- 1. Sites in the CRS of the base maps ----

  data_sf <- .resy_check_coordinates(
    data, source_crs = source_crs, verbose = verbose
    )

  if (anyNA(data_sf$geometry))
    warning("Some sites have missing coordinates.")

  # ---- 2. PlotObservationID ----

  if (!rlang::has_name(data_sf, "PlotObservationID"))
    stop('Column "PlotObservationID" is missing.')

  # ---- 3. Ecoregions and countries, and what is missing ----

  sites <- .resy_assign_sites(data_sf)
  data_sf <- sites$data
  for (msg in .resy_site_warnings(data_sf, sites$assigned, coast_dunes = FALSE))
    warning(msg, call. = FALSE)

  # ---- 4. Coast and dunes ----
  
  if (run_coast_dunes) {
    
    flags <- .resy_assign_coast_dunes(data_sf, buffer_dist = coast_buffer)
    data_sf$Coast_EEA  <- flags$Coast_EEA
    data_sf$Dunes_Bohn <- flags$Dunes_Bohn
    
  }

  # ---- 5. Column order ----
  
  data_sf <- .resy_order_eunis_cols(data_sf)

  # ---- 6. Re-export WGS84 coordinates, drop geometry ----
  
  coords_mat         <- .resy_project(.resy_coordinates(data_sf), inverse = TRUE)
  data_sf$Longitude  <- coords_mat[, 1]
  data_sf$Latitude   <- coords_mat[, 2]
  # EUNIS-ESy reads the plot position from the header fields DEG_LON and DEG_LAT.
  data_sf$DEG_LON    <- coords_mat[, 1]
  data_sf$DEG_LAT    <- coords_mat[, 2]

  if (inherits(data_sf, "sf")) {
    .resy_require_sf()
    data_sf <- sf::st_drop_geometry(data_sf)
  }
  data_sf$geometry <- NULL
  attr(data_sf, "resy_crs") <- NULL
  sites_output <- tibble::as_tibble(data_sf[, setdiff(names(data_sf), "...1"), drop = FALSE])
  
  list(sites = sites_output)
  
}
