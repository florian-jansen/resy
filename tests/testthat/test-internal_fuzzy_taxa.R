# Spelling-tolerant step of resy_resolve_taxa(): spelling forms, the second
# readings of a name, candidate generation and the decision with its
# probability. Misspellings must resolve to the taxon they spell; names close
# to two taxa and names far from every reference name must stay unresolved.

fz_canon <- function() {
  data.frame(esy_canonical = c("Fagus sylvatica", "Festuca rupicola", "Carex flacca",
                               "Festuca rubra subsp. commutata", "Rhododendron x intermedium",
                               "Astragalus microcephalus", "Alnus glutinosa", "Alnus incana",
                               "Carex flava"))
}
fz_syn <- function() {
  data.frame(synonym = "Fagus silvatica", esy_canonical = "Fagus sylvatica", source = "test",
             stringsAsFactors = FALSE)
}
fz_resolve <- function(x, ...) {
  resy_resolve_taxa(data.frame(TaxonName = x, stringsAsFactors = FALSE), "TaxonName",
                    synonyms = fz_syn(), canonical = fz_canon(), ...)
}

test_that("spelling forms unify gender endings, Greek and Latin variants and rank words", {
  f <- RESY:::.resy_fuzzy_forms(c("Fagus sylvaticus", "Fagus silvatica", "Trifolium ochroleucum",
                                  "Trifolium ochroleucon", "Festuca rubra var. commutata",
                                  "Festuca rubra subsp. commutata",
                                  paste0("Rhododendron ", intToUtf8(215L), "intermedium"),
                                  "Rhododendron intermedium", "Veratrum album (subsp. lobelianum)"))
  expect_equal(f$phon[1], f$phon[2])
  expect_equal(f$phon[3], f$phon[4])
  expect_equal(f$shape[5], f$shape[6])
  expect_equal(f$ranks[5:6], c("var.", "subsp."))
  expect_equal(f$hyb[7:8], c(1L, 0L))
  expect_equal(f$phon[7], f$phon[8])
  expect_equal(f$ranks[9], "subsp.")
})

test_that("a capitalised last word and an autonym get a second reading", {
  expect_equal(RESY:::.resy_fuzzy_case_reading(c("Festuva rubra Commutata", "Carex flacca Schreb."),
                                               c("Festuva rubra", "Carex flacca")),
               c("Festuva rubra commutata", NA))
  expect_equal(RESY:::.resy_fuzzy_autonym_reading(c("Astragalus microcephalus subsp. microcephalus",
                                                    "Festuca rubra subsp. commutata")),
               c("Astragalus microcephalus", NA))
})

test_that("swapped neighbouring letters count as one edit", {
  d <- RESY:::.resy_edit_dist(c("rupicola", "rupicloa"), c("rupicola", "rupicoal"))
  expect_equal(d[2, 1], 1L)
  expect_equal(d[1, 1], 0L)
})

test_that("misspellings resolve to the taxon they spell and are flagged fuzzy", {
  res <- fz_resolve(c("Fagus sylvaticus", "Festuca rupicolla",
                      "Astragalus microcephalus subsp. microcephalus",
                      "Festuva rubra Commutata", "Festuca rubra var. commutata"))
  expect_equal(res$canonical, c("Fagus sylvatica", "Festuca rupicola", "Astragalus microcephalus",
                                "Festuca rubra subsp. commutata", "Festuca rubra subsp. commutata"))
  expect_equal(res$taxon_confidence, rep("fuzzy", 5))
  expect_true(all(res$matched))
  expect_true(all(res$fuzzy_p >= 0.9))
  expect_true(all(is.na(res$possible)))
})

test_that("a name lacking only the hybrid sign is reported, not accepted", {
  res <- fz_resolve("Rhododendron intermedium")
  expect_equal(res$taxon_confidence, "unresolved")
  expect_equal(res$possible, "Rhododendron x intermedium")
})

test_that("a name far from every reference name stays unresolved", {
  res <- fz_resolve(c("Planta inventa", "Fagus orientalis"))
  expect_true(all(is.na(res$canonical)))
  expect_equal(res$taxon_confidence, rep("unresolved", 2))
})

test_that("a name between two taxa is not accepted and its closest name is reported", {
  res <- fz_resolve("Carex flaxa")
  expect_true(is.na(res$canonical))
  expect_equal(res$taxon_confidence, "unresolved")
  expect_lt(res$fuzzy_p, 0.9)
  expect_true(res$possible %in% c("Carex flava", "Carex flacca"))
})

test_that("exact, synonym and cleaned matches are not touched by the fuzzy step", {
  res <- fz_resolve(c("Fagus sylvatica", "Fagus silvatica", "Carex flacca Schreb."))
  expect_equal(res$taxon_confidence, c("exact", "synonym", "cleaned_exact"))
  expect_true(all(is.na(res$fuzzy_p)))
})

test_that("fuzzy = FALSE keeps the result of the exact steps and adds no columns", {
  res <- fz_resolve("Fagus sylvaticus", fuzzy = FALSE)
  expect_true(is.na(res$canonical))
  expect_false(any(c("fuzzy_p", "possible") %in% names(res)))
})

test_that("context uses the other records of obs and needs a plot column", {
  expect_error(fz_resolve("Fagus sylvaticus", context = TRUE), "needs a plot column")
  obs <- data.frame(PlotObservationID = c("p1", "p1", "p2", "p2", "p3"),
                    TaxonName = c("Fagus sylvaticus", "Carex flacca", "Fagus sylvatica",
                                  "Carex flacca", "Alnus glutinosa"),
                    stringsAsFactors = FALSE)
  res <- resy_resolve_taxa(obs, "TaxonName", synonyms = fz_syn(), canonical = fz_canon(),
                           context = TRUE)
  expect_equal(res$canonical[1], "Fagus sylvatica")
  expect_equal(res$taxon_confidence[1], "fuzzy")
})

test_that("the shipped expert system resolves a misspelling and leaves a missing taxon alone", {
  res <- resy_resolve_taxa(data.frame(TaxonName = c("Fagus sylvaticus", "Planta inventa")),
                           "TaxonName")
  expect_equal(res$canonical[1], "Fagus sylvatica")
  expect_equal(res$taxon_confidence, c("fuzzy", "unresolved"))
})
