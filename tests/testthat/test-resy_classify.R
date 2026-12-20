# resy_classify() is the front door: load an expert system, resolve names,
# evaluate the membership formulas, and return one classification per plot.
# These tests run the minimal Apennine-test scheme on the bundled example data
# and pin the result's shape, the value set (defined codes plus the "?" no-match
# marker), the per-plot candidate table, and determinism. They also pin the
# no-silent-substitution floor: an unknown species is classified as unknown,
# never a best guess.

example_obs <- function() {
  sp <- utils::read.csv(
    system.file("extdata", "data_example_species.csv", package = "RESY"),
    stringsAsFactors = FALSE
  )
  names(sp)[names(sp) == "scientificName"] <- "TaxonName"
  sp
}

test_that("resy_classify returns one classification per plot as a resy_result", {
  obs    <- example_obs()
  header <- as.data.frame(unique(obs["PlotObservationID"]))

  res <- suppressMessages(
    resy_classify(obs, header, scheme = "Apennine-test", version = "2026-06-27", mc = 1L)
  )

  expect_s3_class(res, "resy_result")
  cls <- res$result.classification
  expect_type(cls, "character")
  expect_equal(length(cls), nrow(header))
  expect_setequal(names(cls), as.character(header$PlotObservationID))
})

test_that("every classification is a defined code or the no-match marker", {
  obs    <- example_obs()
  header <- as.data.frame(unique(obs["PlotObservationID"]))

  res <- suppressMessages(
    resy_classify(obs, header, scheme = "Apennine-test", version = "2026-06-27", mc = 1L)
  )
  codes <- res$parsed$vegtype.formula.names.short
  expect_true(all(res$result.classification %in% c(codes, "?")))
})

test_that("the candidate table lists priorities per plot", {
  obs    <- example_obs()
  header <- as.data.frame(unique(obs["PlotObservationID"]))

  res <- suppressMessages(
    resy_classify(obs, header, scheme = "Apennine-test", version = "2026-06-27", mc = 1L)
  )
  cand <- res$candidates
  expect_s3_class(cand, "data.table")
  expect_named(cand, c("plot_id", "type", "priority", "priority_rank"),
               ignore.order = TRUE)
  expect_type(cand$priority_rank, "integer")
  expect_true(all(cand$plot_id %in% as.character(header$PlotObservationID)))
})

test_that("classification is deterministic", {
  obs    <- example_obs()
  header <- as.data.frame(unique(obs["PlotObservationID"]))

  r1 <- suppressMessages(resy_classify(obs, header, scheme = "Apennine-test", version = "2026-06-27", mc = 1L))
  r2 <- suppressMessages(resy_classify(obs, header, scheme = "Apennine-test", version = "2026-06-27", mc = 1L))
  expect_identical(r1$result.classification, r2$result.classification)
})

test_that("an expert system read once classifies like the scheme name", {
  obs    <- example_obs()
  header <- as.data.frame(unique(obs["PlotObservationID"]))
  expert <- resy_load_expert(scheme = "Apennine-test", version = "2026-06-27")

  r1 <- suppressMessages(resy_classify(obs, header, scheme = "Apennine-test", version = "2026-06-27", mc = 1L))
  r2 <- suppressMessages(resy_classify(obs, header, expert = expert, mc = 1L))
  expect_identical(r1$result.classification, r2$result.classification)
  expect_identical(r1$candidates, r2$candidates)

  # Two parts classified separately give the classification of the whole.
  ids <- unique(obs$PlotObservationID)
  part <- function(i) {
    o <- obs[obs$PlotObservationID %in% ids[i], ]
    suppressMessages(resy_classify(o, header, expert = expert, mc = 1L))$result.classification
  }
  half <- seq_len(length(ids) %/% 2)
  both <- c(part(half), part(-half))
  expect_identical(both[names(r1$result.classification)], r1$result.classification)
})

test_that("resy_classify is taxonomy-agnostic by default", {
  obs <- data.table::data.table(
    PlotObservationID = c("p1", "p1", "p2"),
    TaxonName         = c("Fagus sylvatica",
                          "Xxx nonexistentus",
                          "Yyy alsoinvented"),
    Cover_Perc        = c(40, 5, 30)
  )
  header <- data.frame(PlotObservationID = c("p1", "p2"))

  res <- suppressMessages(
    resy_classify(obs, header, scheme = "Apennine-test", version = "2026-06-27", mc = 1L)
  )
  # Default does not resolve: no resolution summary, names kept as given.
  expect_null(res$taxon_resolution)
  expect_true(all(c("Xxx nonexistentus", "Yyy alsoinvented") %in%
                    res$obs$TaxonName))
  # Names count for the concept of the same name, unknown names for none.
  expect_equal(res$obs$TaxonConcept[match(obs$TaxonName, res$obs$TaxonName)],
               c("Fagus sylvatica", NA, NA))
  # A plot whose only taxa are unknown to the expert cannot match any type.
  expect_equal(unname(res$result.classification[["p2"]]), "?")
})

test_that("the example data classifies some plots", {
  obs    <- example_obs()
  header <- as.data.frame(unique(obs["PlotObservationID"]))
  res <- suppressMessages(
    resy_classify(obs, header, scheme = "Apennine-test", version = "2026-06-27", mc = 1L)
  )
  expect_true(any(res$result.classification != "?"))
})

test_that("species_col names the species column", {
  obs <- data.table::data.table(
    PlotObservationID = c("p1", "p2"),
    scientificName    = c("Fagus sylvatica", "Yyy alsoinvented"),
    TaxonName         = c("Yyy alsoinvented", "Fagus sylvatica"),
    Cover_Perc        = c(40, 30)
  )
  header <- data.frame(PlotObservationID = c("p1", "p2"))

  res <- suppressMessages(
    resy_classify(obs, header, scheme = "Apennine-test", version = "2026-06-27",
                  species_col = "scientificName", mc = 1L)
  )
  expect_equal(res$obs$TaxonName[res$obs$PlotObservationID == "p1"],
               "Fagus sylvatica")

  expect_error(
    resy_classify(obs, header, scheme = "Apennine-test", version = "2026-06-27",
                  species_col = "species", mc = 1L),
    "`obs` has no column `species`", fixed = TRUE
  )
  expect_error(
    resy_classify(obs[, !c("TaxonName", "scientificName")], header,
                  scheme = "Apennine-test", version = "2026-06-27", mc = 1L),
    "`obs` has no species column", fixed = TRUE
  )
})

test_that("without species_col, TaxonName is used before scientificName", {
  obs <- data.table::data.table(
    PlotObservationID = c("p1", "p2"),
    scientificName    = c("Fagus sylvatica", "Yyy alsoinvented"),
    TaxonName         = c("Yyy alsoinvented", "Fagus sylvatica"),
    Cover_Perc        = c(40, 30)
  )
  header <- data.frame(PlotObservationID = c("p1", "p2"))

  res <- suppressMessages(
    resy_classify(obs, header, scheme = "Apennine-test", version = "2026-06-27", mc = 1L)
  )
  expect_equal(res$obs$TaxonName[res$obs$PlotObservationID == "p2"],
               "Fagus sylvatica")

  res_dwc <- suppressMessages(
    resy_classify(obs[, !"TaxonName"], header, scheme = "Apennine-test", version = "2026-06-27",
                  mc = 1L)
  )
  expect_equal(res_dwc$obs$TaxonName[res_dwc$obs$PlotObservationID == "p1"],
               "Fagus sylvatica")
})

test_that("resolve_taxa = TRUE reports resolution and never guesses unknowns", {
  local_legacy()
  obs <- data.table::data.table(
    PlotObservationID = c("p1", "p1", "p2"),
    TaxonName         = c("Fagus sylvatica",
                          "Xxx nonexistentus",   # not in any backbone
                          "Yyy alsoinvented"),
    Cover_Perc        = c(40, 5, 30)
  )
  header <- data.frame(PlotObservationID = c("p1", "p2"))

  res <- suppressMessages(
    resy_classify(obs, header, scheme = "Apennine-test", version = "2026-06-27",
                  resolve_taxa = TRUE, mc = 1L)
  )
  tr <- res$taxon_resolution
  expect_s3_class(tr, "summary.resy_taxa")
  expect_equal(c(tr$n_records, tr$unmatched), c(3L, 2L))

  # The invented names are not silently remapped: they survive verbatim in the
  # observations passed to the solver.
  expect_true(all(c("Xxx nonexistentus", "Yyy alsoinvented") %in%
                    res$obs$TaxonName))
  # A plot whose only taxa are unknown cannot match any type.
  expect_equal(unname(res$result.classification[["p2"]]), "?")
})
