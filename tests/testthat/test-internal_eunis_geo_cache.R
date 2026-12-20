# .resy_gis() is the one accessor for the GIS layers in data/. A layer is read
# on first use and kept for the session, so attaching RESY reads no layer and a
# second call does not read the file again. The tests pin that every registered
# layer loads as the plain list stored in its file, that a cached layer is served
# without re-reading, and that an unknown layer name fails.

test_that("every registered GIS layer loads as the object stored in its file", {
  for (ds in names(RESY:::.resy_gis_layers)) {
    env <- new.env()
    utils::data(list = ds, package = "RESY", envir = env)
    obj <- RESY:::.resy_gis(ds)
    expect_type(obj, "list")
    expect_identical(obj$crs, 25832L)
    expect_true(all(vapply(obj$rings, is.matrix, logical(1))))
    expect_identical(obj, get(RESY:::.resy_gis_layers[[ds]], envir = env))
  }
})

test_that("a cached layer is served without reading the file again", {
  cache <- RESY:::.resy_gis_cache
  ds <- "dunes_bohn_500mbuffer_epsg25832"
  RESY:::.resy_gis(ds)
  real <- get(ds, envir = cache)
  withr::defer(assign(ds, real, envir = cache))

  sentinel <- structure(list(), class = "cached_sentinel")
  assign(ds, sentinel, envir = cache)
  expect_identical(RESY:::.resy_gis(ds), sentinel)
})

test_that("the geo helpers read their layers through the cache", {
  skip_if_not_installed("sf")
  pts <- sf::st_as_sf(
    data.frame(PlotObservationID = 1L, x = 701327, y = 5364375),
    coords = c("x", "y"), crs = 25832
  )
  a <- RESY:::.resy_assign_ecoregions(pts)
  b <- RESY:::.resy_assign_ecoregions(pts)
  expect_identical(a, b)
  expect_true(exists("ecoregions2017_epsg25832",
                     envir = RESY:::.resy_gis_cache, inherits = FALSE))
})

test_that("an unknown layer name is an error", {
  expect_error(RESY:::.resy_gis("no_such_layer"), "Unknown GIS layer")
})

# ---- Layers that are not shipped ------------------------------------------------

test_that("a layer that is not shipped is NULL when it cannot be had, and is not cached then", {
  ds <- "europe_resolution_1_epsg25832"
  cache <- RESY:::.resy_gis_cache
  if (exists(ds, envir = cache, inherits = FALSE)) {
    real <- get(ds, envir = cache)
    rm(list = ds, envir = cache)
    withr::defer(assign(ds, real, envir = cache))
  }
  local_mocked_bindings(.resy_gis_remote_path = function(dataset) NULL)
  expect_null(RESY:::.resy_gis(ds))
  expect_false(exists(ds, envir = cache, inherits = FALSE))
})

test_that("a layer that is not shipped is read from the file found for it", {
  ds <- "europe_resolution_1_epsg25832"
  cache <- RESY:::.resy_gis_cache
  if (exists(ds, envir = cache, inherits = FALSE)) {
    real <- get(ds, envir = cache)
    withr::defer(assign(ds, real, envir = cache))
  } else {
    withr::defer(if (exists(ds, envir = cache, inherits = FALSE)) rm(list = ds, envir = cache))
  }
  rm(list = intersect(ds, ls(cache)), envir = cache)
  stand_in <- RESY:::.resy_gis("europe_resolution_60_epsg25832")
  f <- withr::local_tempfile(fileext = ".rds")
  saveRDS(stand_in, f)
  local_mocked_bindings(.resy_gis_remote_path = function(dataset) f)
  expect_identical(RESY:::.resy_gis(ds), stand_in)
})

test_that("countries fall back to the 1:60 million borders with a warning", {
  withr::local_options(resy.country_borders = NULL)
  local_mocked_bindings(.resy_gis = function(dataset)
    if (dataset == "europe_resolution_1_epsg25832") NULL else list(layer = dataset))
  expect_warning(layer <- RESY:::.resy_country_layer(), "1:60 million")
  expect_identical(layer$layer, "europe_resolution_60_epsg25832")

  withr::local_options(resy.country_borders = "60M")
  expect_no_warning(layer <- RESY:::.resy_country_layer())
  expect_identical(layer$layer, "europe_resolution_60_epsg25832")
})

test_that("countries come from the 1:1 million borders when they can be had", {
  skip_without_country_borders_1m()
  withr::local_options(resy.country_borders = NULL)
  expect_no_warning(layer <- RESY:::.resy_country_layer())
  expect_identical(layer, RESY:::.resy_gis("europe_resolution_1_epsg25832"))
})
