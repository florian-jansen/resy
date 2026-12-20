# Expert systems with a taxonomic backbone: Section 1 names the backbone, and
# plot taxa count for an expert taxon if the backbone places them at or below
# it. A small backbone held in memory stands in for EuroSL.

mini_backbone <- function() {
  data.frame(
    TaxonUsageID   = c("g1", "a1", "s1", "s2", "s3", "x1", "g2", "s4", "s5", "s6"),
    TaxonName      = c("Festuca", "Festuca ovina agg.", "Festuca ovina", "Festuca rupicola",
                       "Festuca sulcata", "Festuca ovina subsp. ovina", "Fagus",
                       "Fagus sylvatica", "Fagus orientalis", "Festuca rubra"),
    status         = c("Accepted", "Accepted", "Accepted", "Accepted", "Synonym",
                       "Accepted", "Accepted", "Accepted", "Accepted", "Accepted"),
    TaxonConceptID = c("g1", "a1", "s1", "s2", "s2", "x1", "g2", "s4", "s5", "s6"),
    TaxonRank      = c("Genus", "Aggregate", "Species", "Species", "Species",
                       "Subspecies", "Genus", "Species", "Species", "Species"),
    parentTaxonID  = c(NA, "g1", "a1", "a1", NA, "s1", NA, "g2", "g2", "g1"),
    stringsAsFactors = FALSE
  )
}

backbone_expert_file <- function(groups, rules) {
  rules$description <- rules$code
  path <- tempfile(fileext = ".json")
  jsonlite::write_json(list(
    metadata = list(scheme = "test", version = "1"),
    backbone = list(name = "EuroSL", url = "https://eurosl.infinitenature.org",
                    version = "test"),
    groups = groups, rules = rules), path, auto_unbox = TRUE)
  path
}

test_that("Section 1 can declare a taxonomic backbone (txt and JSON)", {
  expect_equal(RESY:::.resy_parse_backbone(c("", "EuroSL https://eurosl.infinitenature.org 2026-11-24")),
               list(name = "EuroSL", url = "https://eurosl.infinitenature.org",
                    version = "2026-11-24"))
  expect_null(RESY:::.resy_parse_backbone(c("Abies alba   -  0", "     Abies pectinata  0")))

  txt <- tempfile(fileext = ".txt")
  writeLines(c("SECTION 1: Taxonomic backbone",
               "EuroSL https://eurosl.infinitenature.org 2026-11-24",
               "SECTION 1: End",
               "SECTION 2: Species groups",
               "### Grasses", "     Festuca ovina agg.", "",
               "SECTION 2: End",
               "SECTION 3: Group definitions",
               "1          G    Grassland",
               "<#TC Grasses GR 10>",
               "SECTION 3: End"), txt)
  p <- resy_load_expert(expertfile = txt)
  expect_equal(p$backbone$name, "EuroSL")
  expect_length(p$aggs, 0L)

  j <- backbone_expert_file(list(`### Grasses` = list("Festuca ovina agg.")),
                            data.frame(code = "G", priority = "1",
                                       expression = "<#TC Grasses GR 10>"))
  expect_equal(resy_load_expert(expertfile = j)$backbone$version, "test")
  expect_true(resy_validate_esy(j, verbose = FALSE)$ok)
})

test_that("plot taxa count for the expert taxa above them in the backbone", {
  withr::local_options(resy.backbone = mini_backbone())
  path <- backbone_expert_file(
    list(`### Fescues` = list("Festuca ovina agg."), `### Beech` = list("Fagus sylvatica")),
    data.frame(code = c("F", "B", "S"), priority = c("1", "2", "3"),
               expression = c("<#TC Fescues GR 50>", "<#TC Beech GR 50>",
                              "<Festuca ovina agg. GR 50>")))
  obs <- data.frame(
    PlotObservationID = c("p1", "p2", "p3", "p4", "p5", "p6"),
    TaxonName = c("Festuca sulcata",            # synonym of F. rupicola, below the agg.
                  "Festuca ovina subsp. ovina", # two levels below
                  "Fagus sylvatica",
                  "Festuca rubra",              # same genus, not below the agg.
                  "Festuca ovina cf.",          # uncertain: ignored
                  "Fagus orientalis"),          # not used by the expert system
    Cover_Perc = 60)
  header <- data.frame(PlotObservationID = unique(obs$PlotObservationID))
  res <- suppressMessages(resy_classify(obs, header, expertfile = path, mc = 1L))
  cl <- res$result.classification
  expect_equal(unname(cl[c("p1", "p2", "p3")]), c("S", "S", "B"))
  expect_true(all(cl[c("p4", "p5", "p6")] == "?"))

  tr <- res$taxon_resolution
  expect_s3_class(tr, "resy_taxa")
  st <- stats::setNames(tr$status, tr$scientificName)
  expect_equal(unname(st[c("Festuca sulcata", "Festuca rubra", "Festuca ovina cf.",
                           "Fagus orientalis")]),
               c("matched", "not_used", "uncertain_determination", "not_used"))
  expect_equal(tr$TaxonConcept[tr$scientificName == "Festuca ovina subsp. ovina"],
               "Festuca ovina agg.")
  expect_equal(tr$TaxonConceptID[tr$scientificName == "Festuca ovina subsp. ovina"], "a1")

  # obs keeps the names as recorded and adds the concept and its ID
  o <- res$obs[match(obs$TaxonName, res$obs$TaxonName)]
  expect_equal(o$TaxonName, obs$TaxonName)
  expect_equal(o$TaxonConcept,
               c("Festuca ovina agg.", "Festuca ovina agg.", "Fagus sylvatica", NA, NA, NA))
  expect_equal(o$TaxonConceptID, c("a1", "a1", "s4", NA, NA, NA))
})

test_that("an aff. record counts for the taxon above the named one", {
  skip_if_not_installed("vegdata")
  withr::local_options(resy.backbone = mini_backbone())
  path <- backbone_expert_file(
    list(`### Fescues` = list("Festuca ovina agg."), `### Beech` = list("Fagus")),
    data.frame(code = c("F", "B"), priority = c("1", "2"),
               expression = c("<#TC Fescues GR 50>", "<#TC Beech GR 50>")))
  p <- resy_load_expert(expertfile = path)
  chk <- resy_check_taxonomy(data.frame(TaxonName = c(
    "Festuca aff. rupicola",    # species -> its aggregate
    "Fagus aff. sylvatica")), p)  # species -> genus
  expect_equal(chk$backbone_concept, c("Festuca ovina agg.", "Fagus"))
  expect_equal(chk$TaxonConcept, c("Festuca ovina agg.", "Fagus"))
  expect_equal(chk$TaxonConceptID, c("a1", "g2"))
  expect_true(all(chk$match == "aff.: taxon above"))
})

test_that("spelling variants and typos match, names near another one do not", {
  skip_if_not_installed("vegdata", minimum_version = "2.0.0")
  withr::local_options(resy.backbone = mini_backbone(), resy.backbone_match = NULL)
  bb <- RESY:::.resy_backbone_get("EuroSL")
  bb$memo <- new.env()
  m <- RESY:::.resy_backbone_match(c(
    "Festuca rupicolla",     # double letter: simplify
    "Fagus sylvaticus",      # Latin ending: simplify
    "Fagus sylvatia",        # one letter missing: fuzzy
    "Fagus orientalica",     # two letters from F. orientalis: not a typo
    "Fagum"),                # a genus name with another ending: not a variant
    bb)
  expect_equal(m$match, c("simplify", "simplify", "fuzzy", "none", "none"))
  expect_equal(m$accepted, c("Festuca rupicola", "Fagus sylvatica", "Fagus sylvatica", NA, NA))
  expect_equal(m$issue, c(NA, NA, NA, "spelling_unclear", "spelling_unclear"))
  expect_equal(m$near[4:5], c("Fagus orientalis", "Fagus"))

  path <- backbone_expert_file(list(`### Beech` = list("Fagus orientalis")),
                               data.frame(code = "B", priority = "1",
                                          expression = "<#TC Beech GR 50>"))
  chk <- resy_check_taxonomy(data.frame(TaxonName = "Fagus orientalica"),
                             resy_load_expert(expertfile = path))
  expect_equal(chk$status, "spelling_unclear")
  expect_equal(chk$importance, "important")
  expect_match(chk$reason, "close to Fagus orientalis")
})

test_that("names of several taxa count as the lowest taxon containing them", {
  skip_if_not_installed("vegdata", minimum_version = "2.0.0")
  withr::local_options(resy.backbone = mini_backbone(), resy.backbone_match = NULL)
  path <- backbone_expert_file(list(`### Fescues` = list("Festuca ovina agg."),
                                    `### Beech` = list("Fagus sylvatica")),
                               data.frame(code = c("F", "B"), priority = c("1", "2"),
                                          expression = c("<#TC Fescues GR 50>", "<#TC Beech GR 50>")))
  chk <- resy_check_taxonomy(data.frame(TaxonName = c(
    "Festuca ovina/rupicola",        # both in the aggregate
    "Fagus sylvatica + F. orientalis")), resy_load_expert(expertfile = path))
  expect_equal(chk$match, c("combination", "combination"))
  expect_equal(chk$backbone_concept, c("Festuca ovina agg.", "Fagus"))
  expect_equal(chk$TaxonConcept, c("Festuca ovina agg.", NA))
  expect_equal(chk$status[2], "coarse_rank")
})

test_that("names that cannot be used are split by importance", {
  withr::local_options(resy.backbone = mini_backbone())
  path <- backbone_expert_file(
    list(`### Grasses` = list("Festuca ovina", "Festuca valesiaca aggr.")),
    data.frame(code = "G", priority = "1", expression = "<#TC Grasses GR 10>"))
  p <- resy_load_expert(expertfile = path)
  obs <- data.frame(TaxonName = c(
    "Festuca ovina agg.",     # broader than the expert's F. ovina
    "Festuca inventa",        # unknown, genus used by the expert system
    "Planta inventa",         # unknown, genus not used
    "Festuca valesiaca",      # the expert's agg. has no backbone concept
    "Festuca sp.",            # genus only
    "Fagus sylvatica cf."))   # uncertain
  tr <- resy_check_taxonomy(obs, p)
  imp <- stats::setNames(tr$importance, tr$scientificName)
  expect_equal(unname(imp[c("Festuca ovina agg.", "Festuca inventa", "Festuca valesiaca")]),
               rep("important", 3L))
  expect_equal(unname(imp[c("Planta inventa", "Festuca sp.", "Fagus sylvatica cf.")]),
               rep("unimportant", 3L))
  s <- summary(tr)
  expect_setequal(names(s$by_importance), c("important", "unimportant"))
  expect_output(print(s), "Potentially important \\(3\\)")
})

test_that("spelling variants and typos match, other names near a backbone name do not", {
  skip_if_not_installed("vegdata", minimum_version = "2.0.0")
  extras <- data.frame(
    TaxonUsageID = c("c", "j", "a", "k", "ks", "r", "rs"),
    TaxonName = c("Cistus ladanifer", "Juncus gerardi", "Atropa belladonna",
                  "Knautia purpurea", "Knautia ceretana", "Rosa sherardii", "Rosa umbelliflora"),
    status = c(rep("Accepted", 4L), "Synonym", "Accepted", "Synonym"),
    TaxonConceptID = c("c", "j", "a", "k", "k", "r", "r"),
    TaxonRank = "Species", parentTaxonID = NA_character_)
  withr::local_options(resy.backbone = rbind(mini_backbone(), extras), resy.backbone_match = NULL)
  bb <- RESY:::.resy_backbone_get("EuroSL")
  m <- RESY:::.resy_backbone_match(
    c("Festuca rupicolla", "Cistus ladanifera L.", "Juncus gerardii", "Atropa bella-donna",
      "Fagus sylvaticus", "Festuca sulcatta", "Festuca rupicoal", "Festuca rupicla",
      "Knautia ceretanica", "Rosa umbellifera"), bb)
  expect_equal(m$match, c(rep("simplify", 6L), "fuzzy", "fuzzy", "none", "none"))
  expect_equal(m$accepted, c("Festuca rupicola", "Cistus ladanifer", "Juncus gerardi",
                             "Atropa belladonna", "Fagus sylvatica", rep("Festuca rupicola", 3L),
                             NA, NA))
  expect_equal(m$near, c(rep(NA_character_, 8L), "Knautia ceretana", "Rosa umbelliflora"))
  expect_equal(m$issue, c(rep(NA_character_, 8L), rep("spelling_unclear", 2L)))

  path <- backbone_expert_file(
    list(`### Herbs` = list("Knautia purpurea")),
    data.frame(code = "G", priority = "1", expression = "<#TC Herbs GR 10>"))
  tr <- resy_check_taxonomy(data.frame(TaxonName = "Knautia ceretanica"),
                            resy_load_expert(expertfile = path))
  expect_equal(tr$status, "spelling_unclear")
  expect_true(is.na(tr$TaxonConcept))
  expect_equal(tr$importance, "important")
  expect_match(tr$reason, "close to Knautia ceretana")
})

test_that("a diff reports the backbone replacing Section 1", {
  path <- backbone_expert_file(list(`### G` = list("Fagus sylvatica")),
                               data.frame(code = "G", priority = "1",
                                          expression = "<#TC G GR 10>"))
  d <- resy_diff_expert(resy_load_expert(scheme = "Apennine-test", version = "2026-06-27"),
                        resy_load_expert(expertfile = path))
  expect_equal(d$change[d$section == "backbone"], "added")
  expect_false(any(d$section == "aggregate" & d$change != "removed"))
})

test_that("names are matched as written, without authors and as aggregates", {
  withr::local_options(resy.backbone = mini_backbone(), resy.backbone_match = "light")
  bb <- RESY:::.resy_backbone_get("EuroSL")
  m <- RESY:::.resy_backbone_match(c(
    "Festuca ovina L.",                 # author citation
    "Festuca ovina aggr.",              # aggregate
    "Poa annua sens.lat.",              # broad name, unknown species
    "Festuca rubra agg.",               # no aggregate in the backbone
    "Festuca sulcata (Hack.) Nyman",    # synonym with author
    "Fagus sp.",                        # genus
    "Fagus sylvatica auct.",            # misapplied name
    "Fagus sylvatica (cult.)",          # planted: counts only as written
    "Fagus sylvatca"), bb)              # no spelling correction without vegdata
  expect_equal(m$accepted, c("Festuca ovina", "Festuca ovina agg.", NA, NA, "Festuca rupicola",
                             "Fagus", NA, NA, NA))
  expect_equal(m$issue, c(NA, NA, "not_found", "concept_unclear", NA, NA, "misapplied_name",
                          "not_found", "not_found"))
})

test_that("without vegdata, a record of several species stands for their lowest common taxon", {
  withr::local_options(resy.backbone = mini_backbone(), resy.backbone_match = "light")
  bb <- RESY:::.resy_backbone_get("EuroSL")
  bb$memo <- new.env()
  m <- RESY:::.resy_backbone_match(c(
    "Festuca ovina/rupicola",           # both in Festuca ovina agg.
    "Festuca ovina/F. rubra",           # only the genus in common
    "Fagus sylvatica/orientalis",       # only the genus in common
    "Festuca ovina/inventa"), bb)       # one alternative unknown
  expect_equal(m$accepted, c("Festuca ovina agg.", "Festuca", "Fagus", NA))
  expect_equal(m$match, c(rep("alternatives", 3L), "none"))
  expect_equal(RESY:::.resy_slash_alternatives("Rumex crispus / R. obtusifolius"),
               c("Rumex crispus", "Rumex obtusifolius"))

  path <- backbone_expert_file(
    list(`### Fescues` = list("Festuca ovina agg."), `### Genus` = list("Fagus")),
    data.frame(code = c("F", "G"), priority = c("1", "2"),
               expression = c("<#TC Fescues GR 50>", "<#TC Genus GR 50>")))
  tr <- resy_check_taxonomy(
    data.frame(TaxonName = c("Festuca ovina/rupicola", "Festuca ovina/F. rubra",
                             "Fagus sylvatica/orientalis")),
    resy_load_expert(expertfile = path))
  expect_equal(tr$TaxonConcept, c("Festuca ovina agg.", NA, "Fagus"))
  expect_equal(tr$status, c("matched", "coarse_rank", "matched"))
})

test_that("an expert autonym the backbone lacks counts as written", {
  extras <- data.frame(TaxonUsageID = "pm", TaxonName = "Pinus mugo", status = "Accepted",
                       TaxonConceptID = "pm", TaxonRank = "Species", parentTaxonID = NA_character_)
  withr::local_options(resy.backbone = rbind(mini_backbone(), extras))
  bb <- RESY:::.resy_backbone_get("EuroSL")
  ex <- RESY:::.resy_backbone_expert_resolve(c("Pinus mugo subsp. mugo", "Fagus sylvatica"), bb)
  expect_true(is.na(ex$concept[1]))
  expect_equal(ex$concept[2], "s4")
})

test_that("backbones in the EuroSL layout and standardised by vegdata read alike", {
  eurosl <- RESY:::.resy_backbone_standardise(mini_backbone())
  vegdata <- data.frame(
    TaxonUsageID = eurosl$TaxonUsageID, TaxonName = eurosl$TaxonName,
    TaxonConceptID = eurosl$TaxonConceptID, SYNONYM = eurosl$SYNONYM,
    taxonRank = eurosl$TaxonRank, parentTaxonConceptID = eurosl$parentTaxonConceptID)
  a <- RESY:::.resy_backbone_from(eurosl)
  b <- RESY:::.resy_backbone_from(RESY:::.resy_backbone_standardise(vegdata))
  expect_identical(a$parent, b$parent)
  expect_identical(a$concept_of, b$concept_of)
  expect_equal(a$parent[["s2"]], "a1")
  expect_true(is.na(eurosl$parentTaxonConceptID[eurosl$TaxonUsageID == "s3"]))
})

test_that("the EuroSL release the expert systems declare ships with RESY", {
  withr::local_options(resy.backbone = NULL)
  withr::local_envvar(R_USER_DATA_DIR = withr::local_tempdir())
  p <- resy_load_expert(scheme = "EUNIS")
  expect_equal(p$backbone$name, "EuroSL")
  f <- RESY:::.resy_backbone_locate("EuroSL", p$backbone$version)
  expect_match(basename(f), paste0("^EuroSL_", p$backbone$version, "\\.csv\\.xz$"))
  expect_message(RESY:::.resy_backbone_locate("EuroSL", "1999-01-01"), "declares EuroSL 1999-01-01")
  expect_error(RESY:::.resy_backbone_locate("NoSuchList"), "resy_download_backbone")
})

test_that("a prepared backbone classifies and reports names as the plain one", {
  withr::local_options(resy.backbone = mini_backbone())
  path <- backbone_expert_file(
    list(`### Fescues` = list("Festuca ovina agg.")),
    data.frame(code = "F", priority = "1", expression = "<#TC Fescues GR 50>"))
  p <- resy_load_expert(expertfile = path)
  obs <- data.frame(PlotObservationID = c("p1", "p2", "p3", "p4"),
                    TaxonName = c("Festuca sulcata", "Fagus sylvatica", "Festuca rubra",
                                  "Fagus sylvaticus"),
                    Cover_Perc = 60)
  header <- data.frame(PlotObservationID = obs$PlotObservationID)
  full <- suppressMessages(resy_classify(obs, header, expert = p, mc = 1L))

  prepared <- RESY:::.resy_backbone_prepare(RESY:::.resy_backbone_get("EuroSL"), list(p))
  expect_true("Fagus sylvatica" %in% prepared$list$TaxonName)
  expect_false(is.null(prepared$expert))
  rds <- withr::local_tempfile(fileext = ".rds")
  saveRDS(prepared, rds)
  withr::local_options(resy.backbone = rds)
  pre <- suppressMessages(resy_classify(obs, header, expert = p, mc = 1L))
  expect_identical(pre$result.classification, full$result.classification)
  cols <- c("scientificName", "TaxonName", "status")
  for (col in cols)
    expect_identical(as.vector(pre$taxon_resolution[[col]]),
                     as.vector(full$taxon_resolution[[col]]))
})

test_that("an expert aggregate the backbone lacks is anchored at its species", {
  skip_if_not_installed("vegdata")
  withr::local_options(resy.backbone = mini_backbone())
  # the backbone has Fagus sylvatica, but no Fagus sylvatica agg.
  path <- backbone_expert_file(
    list(`### Beech` = list("Fagus sylvatica agg.")),
    data.frame(code = "B", priority = "1", expression = "<#TC Beech GR 50>"))
  p <- resy_load_expert(expertfile = path)
  chk <- resy_check_taxonomy(data.frame(TaxonName = c("Fagus sylvatica", "Fagus orientalis")), p)
  expect_equal(chk$TaxonConcept, c("Fagus sylvatica agg.", NA))
  expect_equal(chk$TaxonConceptID, c(NA_character_, NA_character_))
  expect_equal(chk$status, c("matched", "not_used"))

  # with the species named as well, a record counts for the species, and a
  # group holding the aggregate counts it too
  path2 <- backbone_expert_file(
    list(`### Beech` = list("Fagus sylvatica agg."), `### Fagus` = list("Fagus sylvatica")),
    data.frame(code = c("B", "S"), priority = c("2", "1"),
               expression = c("<#TC Beech GR 50>", "<#TC Fagus GR 99>")))
  p2 <- resy_load_expert(expertfile = path2)
  chk2 <- resy_check_taxonomy(data.frame(TaxonName = "Fagus sylvatica"), p2)
  expect_equal(chk2$TaxonConcept, "Fagus sylvatica")
  expect_equal(chk2$TaxonConceptID, "s4")
  obs <- data.frame(PlotObservationID = "p", TaxonName = "Fagus sylvatica", Cover_Perc = 60)
  res <- suppressMessages(resy_classify(obs, obs["PlotObservationID"], expertfile = path2, mc = 1L))
  expect_equal(unname(res$result.classification[["p"]]), "B")
})
