# .resy_aggregate_taxa() sets obs$TaxonConcept for an expert system without a
# backbone: a member species counts for its aggregate, an aggregate for itself,
# and a species the mapping does not mention for no concept (NA). The names as
# recorded stay in TaxonName. Getting this wrong silently mis-counts species per
# group in the solver, so the mapping must be exact and order-preserving.

make_obs <- function(taxa) {
  data.table::data.table(
    PlotObservationID = seq_along(taxa),
    TaxonName         = taxa,
    Cover_Perc        = 10
  )
}
aggregate <- function(obs, aggs) RESY:::.resy_aggregate_taxa(obs, RESY:::.resy_agg_lookup(aggs))

test_that("member species count for their aggregate; names are kept", {
  aggs <- list(`Achillea millefolium agg.` =
                 c("Achillea millefolium", "Achillea pratensis"))
  obs  <- make_obs(c("Achillea millefolium", "Achillea pratensis"))
  out  <- aggregate(obs, aggs)
  expect_equal(out$TaxonConcept,
               c("Achillea millefolium agg.", "Achillea millefolium agg."))
  expect_equal(out$TaxonName, obs$TaxonName)
})

test_that("an aggregate name counts for itself", {
  aggs <- list(`Achillea millefolium agg.` = c("Achillea millefolium"))
  out  <- aggregate(make_obs("Achillea millefolium agg."), aggs)
  expect_equal(out$TaxonConcept, "Achillea millefolium agg.")
})

test_that("species outside the mapping count for no concept", {
  aggs <- list(`Achillea millefolium agg.` = c("Achillea millefolium"))
  out  <- aggregate(make_obs(c("Achillea millefolium", "Fagus sylvatica")), aggs)
  expect_equal(out$TaxonConcept, c("Achillea millefolium agg.", NA))
  # the solver still tells the unmatched record apart by its name
  expect_equal(RESY:::.resy_taxon_key(out), c("Achillea millefolium agg.", "Fagus sylvatica"))
})

test_that("a concept already set (synonym resolution) is looked up first", {
  aggs <- list(`Grp` = c("Sp1", "Sp2"))
  obs  <- make_obs(c("Syn of Sp1", "Sp3"))
  obs$TaxonConcept <- c("Sp1", "Sp3")
  out <- aggregate(obs, aggs)
  expect_equal(out$TaxonConcept, c("Grp", "Sp3"))
})

test_that("a data.frame input is coerced to data.table without losing rows", {
  aggs <- list(`Grp` = c("Sp1", "Sp2"))
  obs  <- data.frame(
    PlotObservationID = 1:3,
    TaxonName         = c("Sp1", "Sp2", "Sp3"),
    Cover_Perc        = 10,
    stringsAsFactors  = FALSE
  )
  out <- aggregate(obs, aggs)
  expect_s3_class(out, "data.table")
  expect_equal(nrow(out), 3L)
  expect_equal(out$TaxonConcept, c("Grp", "Grp", NA))
})

test_that("aggregation is idempotent", {
  aggs <- list(`Achillea millefolium agg.` =
                 c("Achillea millefolium", "Achillea pratensis"))
  once  <- aggregate(make_obs(c("Achillea millefolium", "Achillea pratensis")), aggs)
  twice <- aggregate(once, aggs)
  expect_equal(twice$TaxonConcept, once$TaxonConcept)
})

test_that("an expert without aggregations sets no concepts", {
  out <- aggregate(make_obs(c("Fagus sylvatica", "Abies alba")), list())
  expect_equal(out$TaxonConcept, c(NA_character_, NA_character_))
  expect_equal(out$TaxonName, c("Fagus sylvatica", "Abies alba"))
})

test_that("aggregates without members count for themselves and cause no error", {
  obs <- make_obs(c("Fagus sylvatica", "Abies alba"))
  aggs <- list(`Fagus sylvatica` = character(0), `Abies alba` = character(0))
  expect_equal(aggregate(obs, aggs)$TaxonConcept, c("Fagus sylvatica", "Abies alba"))
})
