# Tests for internal parallel computing utilities
# These functions provide cross-platform wrappers around parallel::mclapply() and
# parallel::mcmapply() with graceful fallback to sequential operations on Windows
# or when single core is requested.

test_that("%||% operator returns left value when not NULL", {
  result <- 5 %||% 10
  expect_equal(result, 5)
})

test_that("%||% operator returns right value when left is NULL", {
  result <- NULL %||% 10
  expect_equal(result, 10)
})

test_that("%||% operator handles empty list as non-NULL", {
  result <- list() %||% "default"
  expect_equal(result, list())
})

test_that("%||% operator handles FALSE as non-NULL", {
  result <- FALSE %||% TRUE
  expect_false(result)
})

test_that(".resy_mclapply with single core uses lapply", {
  X <- c(1, 2, 3)
  FUN <- function(x) x * 2
  result <- .resy_mclapply(X, FUN, mc = 1L)
  expect_equal(result, list(2, 4, 6))
})

test_that(".resy_mclapply with default mc=1 uses lapply", {
  X <- c(1, 2, 3)
  FUN <- function(x) x * 2
  result <- .resy_mclapply(X, FUN)
  expect_equal(result, list(2, 4, 6))
})

test_that(".resy_mclapply with NULL mc defaults to 1 and uses lapply", {
  X <- c(1, 2, 3)
  FUN <- function(x) x * 2
  result <- .resy_mclapply(X, FUN, mc = NULL)
  expect_equal(result, list(2, 4, 6))
})

test_that(".resy_mclapply prioritizes mc.cores over mc parameter", {
  X <- c(1, 2, 3)
  FUN <- function(x) x * 2
  # With both mc and mc.cores specified, mc.cores should be used
  result <- .resy_mclapply(X, FUN, mc = 1L, mc.cores = 1L)
  expect_equal(result, list(2, 4, 6))
})

test_that(".resy_mclapply converts mc to integer", {
  X <- c(1, 2, 3)
  FUN <- function(x) x * 2
  # Pass numeric instead of integer
  result <- .resy_mclapply(X, FUN, mc = 1.9)
  expect_equal(result, list(2, 4, 6))
})

test_that(".resy_mclapply uses lapply on Windows", {
  skip_if_not(.Platform$OS.type == "windows",
              "This test is only relevant on Windows")
  X <- c(1, 2, 3)
  FUN <- function(x) x * 2
  # Even with mc > 1, should fall back to lapply on Windows
  result <- .resy_mclapply(X, FUN, mc = 2L)
  expect_equal(result, list(2, 4, 6))
})

test_that(".resy_mclapply with mc > 1 on Unix-like uses parallel", {
  skip_if(.Platform$OS.type == "windows",
          "This test requires fork-based parallelization")
  skip_if_not_installed("parallel")
  
  X <- c(1, 2, 3)
  FUN <- function(x) x * 2
  result <- .resy_mclapply(X, FUN, mc = 2L)
  expect_equal(result, list(2, 4, 6))
})

test_that(".resy_mclapply passes additional arguments to FUN", {
  X <- c(1, 2, 3)
  FUN <- function(x, mult) x * mult
  result <- .resy_mclapply(X, FUN, mc = 1L, mult = 3)
  expect_equal(result, list(3, 6, 9))
})

test_that(".resy_mclapply handles empty input", {
  result <- .resy_mclapply(c(), identity, mc = 1L)
  expect_equal(result, list())
})

test_that(".resy_mclapply handles single element", {
  result <- .resy_mclapply(5, function(x) x + 1, mc = 1L)
  expect_equal(result, list(6))
})

test_that(".resy_mclapply handles complex FUN", {
  X <- list(a = 1, b = 2, c = 3)
  FUN <- function(x) x^2
  result <- .resy_mclapply(X, FUN, mc = 1L)
  expect_equal(result, list(a = 1, b = 4, c = 9))
})


test_that(".resy_default_cores follows the option mc.cores", {
  withr::local_envvar(`_R_CHECK_LIMIT_CORES_` = "")
  withr::local_options(mc.cores = 3L)
  expect_identical(.resy_default_cores(), 3L)
  withr::local_options(mc.cores = 0L)
  expect_identical(.resy_default_cores(), 1L)
})

test_that(".resy_default_cores uses three quarters of the cores without the option", {
  withr::local_envvar(`_R_CHECK_LIMIT_CORES_` = "")
  withr::local_options(mc.cores = NULL)
  n <- parallel::detectCores()
  expected <- if (is.na(n)) 1L else max(1L, as.integer(floor(n * 0.75)))
  expect_identical(.resy_default_cores(), expected)
})

test_that(".resy_default_cores uses at most 2 cores while R CMD check limits them", {
  withr::local_options(mc.cores = 8L)
  withr::local_envvar(`_R_CHECK_LIMIT_CORES_` = "TRUE")
  expect_identical(.resy_default_cores(), 2L)
  withr::local_envvar(`_R_CHECK_LIMIT_CORES_` = "warn")
  expect_identical(.resy_default_cores(), 2L)
  withr::local_envvar(`_R_CHECK_LIMIT_CORES_` = "false")
  expect_identical(.resy_default_cores(), 8L)
})
