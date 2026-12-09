# Spelling step of the backbone matching: spelling forms, the second readings
# of a name, candidate generation and the decision with its probability.
# Misspellings must resolve to the taxon they spell; names close to two taxa
# and names far from every reference name must stay unmatched.

fz_backbone <- function() {
  acc <- c("Fagus sylvatica", "Festuca rupicola", "Carex flacca",
           "Festuca rubra subsp. commutata", "Rhododendron x intermedium",
           "Astragalus microcephalus", "Alnus glutinosa", "Alnus incana", "Carex flava")
  id <- paste0("t", seq_along(acc))
  data.frame(TaxonUsageID = c(id, "syn"), TaxonName = c(acc, "Fagus silvatica"),
             status = c(rep("Accepted", length(acc)), "Synonym"),
             TaxonConceptID = c(id, "t1"),
             TaxonRank = c(rep("Species", 3L), "Subspecies", rep("Species", 5L), "Species"),
             parentTaxonID = NA_character_, stringsAsFactors = FALSE)
}
fz_match <- function(x) {
  RESY:::.resy_backbone_match(x, RESY:::.resy_backbone_get("fz", fz_backbone()))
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
  m <- fz_match(c("Fagus sylvaticus", "Festuca rupicolla",
                  "Astragalus microcephalus subsp. microcephalus",
                  "Festuva rubra Commutata", "Festuca rubra var. commutata"))
  expect_equal(m$accepted, c("Fagus sylvatica", "Festuca rupicola", "Astragalus microcephalus",
                             "Festuca rubra subsp. commutata", "Festuca rubra subsp. commutata"))
  expect_equal(m$match, rep("fuzzy", 5))
  expect_true(all(m$p >= 0.9))
  expect_true(all(is.na(m$possible)))
})

test_that("a name lacking only the hybrid sign is reported, not accepted", {
  m <- fz_match("Rhododendron intermedium")
  expect_equal(m$issue, "fuzzy_unconfirmed")
  expect_equal(m$possible, "Rhododendron x intermedium")
})

test_that("a name far from every reference name stays unmatched", {
  m <- fz_match(c("Planta inventa", "Fagus orientalis"))
  expect_true(all(is.na(m$concept)))
  expect_equal(m$issue, rep("not_found", 2))
})

test_that("a name between two taxa is not accepted and its closest name is reported", {
  m <- fz_match("Carex flaxa")
  expect_true(is.na(m$concept))
  expect_equal(m$issue, "fuzzy_unconfirmed")
  expect_lt(m$p, 0.9)
  expect_true(m$possible %in% c("Carex flava", "Carex flacca"))
})

test_that("a genus of the backbone is taken as written", {
  bb <- rbind(fz_backbone(), data.frame(
    TaxonUsageID = c("t10", "t11"), TaxonName = c("Malus domestica", "Mazus pumilus"),
    status = "Accepted", TaxonConceptID = c("t10", "t11"), TaxonRank = "Species",
    parentTaxonID = NA_character_))
  bb <- RESY:::.resy_backbone_get("fz2", bb)
  m <- RESY:::.resy_backbone_match(c("Malus pumila", "Mazos pumilus"), bb)
  expect_equal(m$issue[1], "not_found")
  expect_equal(m$accepted[2], "Mazus pumilus")
})

test_that("only synonyms of the backbone count as synonyms in the spelling index", {
  bb <- RESY:::.resy_backbone_get("fz", fz_backbone())
  ix <- RESY:::.resy_backbone_fuzzy_index(bb)
  expect_equal(ix$forms$synonym, c(rep(FALSE, 9L), TRUE))
})

test_that("exact, synonym and author-free matches are not touched by the spelling step", {
  m <- fz_match(c("Fagus sylvatica", "Fagus silvatica", "Carex flacca Schreb."))
  expect_equal(m$match, rep("exact", 3))
  expect_equal(m$accepted, c("Fagus sylvatica", "Fagus sylvatica", "Carex flacca"))
  expect_true(all(is.na(m$p)))
})

test_that("context uses the other records of the plots", {
  bb <- RESY:::.resy_backbone_get("fz", fz_backbone())
  m <- RESY:::.resy_backbone_match(c("Carex flaxa", "Alnus glutinosa", "Carex flava"), bb)
  records <- data.frame(plot = c("p1", "p1", "p2", "p2", "p3"),
                        name = c("Carex flaxa", "Alnus glutinosa", "Carex flava",
                                 "Alnus glutinosa", "Alnus glutinosa"))
  mc <- RESY:::.resy_backbone_context(m, records, bb)
  expect_equal(mc$match[2:3], m$match[2:3])
  expect_false(identical(mc$p[1], m$p[1]))
})

test_that("the shipped backbone resolves a misspelling and leaves a missing taxon alone", {
  tr <- resy_check_taxonomy(data.frame(TaxonName = c("Fagus sylvaticus", "Planta inventa")),
                            resy_load_expert(scheme = "EUNIS"))
  expect_equal(tr$TaxonName, c("Fagus sylvatica", NA))
})
