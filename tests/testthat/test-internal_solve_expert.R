# The membership solver resolves each condition to the set of taxa it covers.
# These helpers are the resolution primitives:
#   .resy_membership_parts       splits "A|B" combinations and strips a prefix
#   .resy_group_taxa_union       union of members of the referenced groups
#   .resy_group_taxa_or_species  same, but a token that is not a group name is
#                                treated as a single species
# A wrong split or a missed prefix silently changes which species a rule sees,
# so these are pinned directly. A small end-to-end solve guards the assembly.

groups       <- list(`### GrpA` = c("Sp1", "Sp2"), `### GrpB` = c("Sp2", "Sp3"))
groups.names <- substr(names(groups), 5, nchar(names(groups)))

# ---- .resy_membership_parts -------------------------------------------------

test_that(".resy_membership_parts splits on the | combine operator", {
  expect_equal(RESY:::.resy_membership_parts("GrpA|GrpB"), c("GrpA", "GrpB"))
})

test_that(".resy_membership_parts strips a leading condition prefix", {
  expect_equal(RESY:::.resy_membership_parts("#TC GrpA", prefix = "#TC"), "GrpA")
})

test_that(".resy_membership_parts drops empty parts", {
  expect_length(RESY:::.resy_membership_parts(""), 0L)
  expect_equal(RESY:::.resy_membership_parts("GrpA||GrpB"), c("GrpA", "GrpB"))
})

# ---- .resy_group_taxa_union -------------------------------------------------

test_that(".resy_group_taxa_union returns the members of a single group", {
  expect_equal(
    .resy_group_taxa_union("GrpA", groups, groups.names),
    c("Sp1", "Sp2")
  )
})

test_that(".resy_group_taxa_union unions combined groups without duplicates", {
  expect_equal(
    .resy_group_taxa_union("GrpA|GrpB", groups, groups.names),
    c("Sp1", "Sp2", "Sp3")
  )
})

test_that(".resy_group_taxa_union returns empty for an unknown group", {
  expect_length(
    .resy_group_taxa_union("Nope", groups, groups.names), 0L
  )
})

# ---- .resy_group_taxa_or_species --------------------------------------------

test_that(".resy_group_taxa_or_species keeps a non-group token as a species", {
  expect_equal(
    RESY:::.resy_group_taxa_or_species("GrpA|Sp9", groups, groups.names),
    c("Sp1", "Sp2", "Sp9")
  )
})

# ---- end-to-end: the solver assembles a classification ----------------------

test_that(".resy_solve_membership classifies a plot from a parsed expert", {
  expert <- c(
    "SECTION 1: Species aggregation",
    "Achillea millefolium agg.",
    "     Achillea millefolium",
    "     Achillea pratensis",
    "SECTION 1: End",
    "SECTION 2: Species groups",
    "### Grassland-herbs",
    "     Nardus stricta",
    "     Achillea millefolium agg.",
    "### Forest-trees",
    "     Fagus sylvatica",
    "     Abies alba",
    "",
    "SECTION 2: End",
    "SECTION 3: Group definitions",
    "5          GR Grassland",
    "<### Grassland-herbs GR 0>",
    "2          FO Forest",
    "<### Forest-trees GR 0>",
    "SECTION 3: End"
  )
  parsed <- RESY:::.resy_build_parsed(
    RESY:::.resy_parse_expert_lines(expert)
  )

  obs <- data.table::data.table(
    PlotObservationID = c("p1", "p1", "p2"),
    TaxonName         = c("Nardus stricta", "Nardus stricta", "Fagus sylvatica"),
    Cover_Perc        = c(20, 20, 40)
  )
  header    <- data.frame(PlotObservationID = c("p1", "p2"))
  plot.cond <- RESY:::.resy_init_plot_conditions(obs, parsed$conditions)

  res <- suppressMessages(
    RESY:::.resy_solve_membership(obs, header, parsed, plot.cond, mc = 1L)
  )

  expect_type(res$result.classification, "character")
  expect_equal(res$result.classification[["p1"]], "GR")
  expect_equal(res$result.classification[["p2"]], "FO")
})

test_that("header conditions use each plot's own header row, whatever the row order", {
  obs <- data.frame(
    PlotObservationID = c("p1", "p2", "p3", "p4"),
    TaxonName = "Fagus sylvatica",
    Cover_Perc = 50
  )
  header <- data.frame(
    PlotObservationID = c("p4", "p3", "p2", "p1"),
    Country = c("Italy", "Ireland", "Italy", "Ireland"),
    Ecoreg = c(9, 1, 7, 2)
  )
  res <- suppressMessages(resy_classify(
    obs, header, expertfile = test_path("fixtures", "header-conditions.json"), mc = 1L
  ))

  expect_equal(res$logi2$IE[match(c("p1", "p2", "p3", "p4"), names(res$types))],
               c(TRUE, FALSE, TRUE, FALSE))
  expect_equal(res$logi2$EC[match(c("p1", "p2", "p3", "p4"), names(res$types))],
               c(FALSE, TRUE, FALSE, TRUE))
})

test_that("a value compared with two site columns is read against each column", {
  obs <- data.frame(PlotObservationID = c("p1", "p2", "p3"),
                    TaxonName = "Fagus sylvatica", Cover_Perc = 50)
  header <- data.frame(PlotObservationID = c("p1", "p2", "p3"),
                       Region = c("A", "Wet", "Wet"),
                       Zone = c("Wet", "Wet", "Z"))
  res <- suppressMessages(resy_classify(
    obs, header, expertfile = test_path("fixtures", "shared-category-value.json"), mc = 1L
  ))
  i <- match(c("p1", "p2", "p3"), names(res$types))
  expect_equal(res$logi2$REG[i], c(FALSE, TRUE, TRUE))
  expect_equal(res$logi2$ZON[i], c(TRUE, TRUE, FALSE))
  expect_equal(unname(res$result.classification[c("p1", "p3")]), c("ZON", "REG"))
})

test_that("a categorical condition on a column the header lacks holds for no plot", {
  obs <- data.frame(PlotObservationID = c("p1", "p2"),
                    TaxonName = "Fagus sylvatica", Cover_Perc = 50)
  expert <- test_path("fixtures", "shared-category-value.json")
  # No categorical column at all: neither the column nor the value has a code.
  res <- suppressWarnings(suppressMessages(resy_classify(
    obs, data.frame(PlotObservationID = c("p1", "p2")), expertfile = expert, mc = 1L)))
  expect_false(any(res$logi2$REG))
  expect_false(any(res$logi2$ZON))
  # Only Zone present: Region EQ Wet must not hold because Region is missing.
  res <- suppressWarnings(suppressMessages(resy_classify(
    obs, data.frame(PlotObservationID = c("p1", "p2"), Zone = c("Wet", "Z")),
    expertfile = expert, mc = 1L)))
  i <- match(c("p1", "p2"), names(res$types))
  expect_equal(res$logi2$REG[i], c(FALSE, FALSE))
  expect_equal(res$logi2$ZON[i], c(TRUE, FALSE))
})

test_that(".resy_membership_parts removes the repeated condition code from every part", {
  expect_equal(.resy_membership_parts("Trees|### Shrubs"), c("Trees", "Shrubs"))
  expect_equal(.resy_membership_parts("#TC Trees|#TC Shrubs", prefix = "#TC"),
               c("Trees", "Shrubs"))
  expect_equal(.resy_membership_parts("A|#02 +04 B"), c("A", "+04 B"))
})

test_that("groups combined with | are one condition on the union of the groups", {
  parsed <- resy_load_expert(expertfile = test_path("fixtures", "group-union.json"))
  expect_true("#TC Trees|#TC Shrubs" %in% parsed$conditions)
  expect_false(any(parsed$conditions %in% c("TC Shrubs", "#TC Trees", "#TC Shrubs")))

  obs <- data.frame(
    PlotObservationID = c("both", "both", "trees"),
    TaxonName = c("Fagus sylvatica", "Corylus avellana", "Fagus sylvatica"),
    Cover_Perc = c(10, 10, 10)
  )
  header <- data.frame(PlotObservationID = c("both", "trees"))
  res <- suppressMessages(resy_classify(
    obs, header, expertfile = test_path("fixtures", "group-union.json"), mc = 1L
  ))
  i <- match(c("both", "trees"), names(res$types))
  expect_equal(res$logi2$W[i], c(TRUE, FALSE))
  expect_equal(res$logi2$N2[i], c(TRUE, FALSE))
})

test_that("resy_classify warns about header columns the expert system uses but header lacks", {
  obs <- data.frame(PlotObservationID = "p1", TaxonName = "Fagus sylvatica", Cover_Perc = 50)
  header <- data.frame(PlotObservationID = "p1", Country = "Ireland")
  expect_warning(
    suppressMessages(resy_classify(
      obs, header, expertfile = test_path("fixtures", "header-conditions.json"), mc = 1L
    )),
    "used by the expert system: Ecoreg"
  )
})

test_that("resy_classify warns about missing values in numeric header columns", {
  obs <- data.frame(PlotObservationID = c("p1", "p2"),
                    TaxonName = "Fagus sylvatica", Cover_Perc = 50)
  header <- data.frame(PlotObservationID = c("p1", "p2", "p3"),
                       Country = "Ireland", Ecoreg = c(7, NA, NA))
  expect_warning(
    suppressMessages(resy_classify(
      obs, header, expertfile = test_path("fixtures", "header-conditions.json"), mc = 1L
    )),
    "missing values: Ecoreg \\(1 plot\\)"
  )
})

test_that("whole-plot cover conditions do not depend on the row order of obs", {
  expert <- test_path("fixtures", "whole-plot-cover.json")
  parsed <- resy_load_expert(expertfile = expert)
  expect_true(all(c("#T$", "#$$") %in% parsed$conditions))

  # Plot ids out of sorted order: "z" (dense) comes before "a" (sparse).
  obs <- data.frame(
    PlotObservationID = c("z", "z", "a", "a"),
    TaxonName = c("Fagus sylvatica", "Corylus avellana", "Fagus sylvatica", "Corylus avellana"),
    Cover_Perc = c(60, 30, 5, 5)
  )
  header <- data.frame(PlotObservationID = c("z", "a"))
  classify <- function(o) suppressMessages(resy_classify(o, header, expertfile = expert, mc = 1L))

  res <- classify(obs)
  i <- match(c("z", "a"), names(res$types))
  expect_equal(res$logi2$T[i], c(TRUE, FALSE))
  expect_equal(res$logi2$M[i], c(TRUE, FALSE))

  rev_res <- classify(obs[nrow(obs):1, ])
  expect_equal(rev_res$result.classification[c("z", "a")],
               res$result.classification[c("z", "a")])
})

test_that("a numeric header condition leaves the other conditions of a single plot untouched", {
  tmp <- tempfile(fileext = ".json")
  on.exit(unlink(tmp))
  jsonlite::write_json(list(
    metadata = list(scheme = "t", version = "0"),
    synonyms = list(Sp1 = list(), Sp2 = list()),
    groups   = list(`### GrpA` = list("Sp1", "Sp2")),
    rules    = list(
      list(priority = "2", code = "A", description = "Group cover",
           expression = "<#TC GrpA GR 50>"),
      list(priority = "5", code = "B", description = "Group cover, above 1000 m",
           expression = "<#TC GrpA GR 50> AND <$$N Altitude (m) GR 1000>")
    )
  ), tmp, auto_unbox = TRUE)
  obs <- data.frame(PlotObservationID = c("p1", "p1", "p2"),
                    TaxonName = c("Sp1", "Sp2", "Sp1"),
                    Cover_Perc = c(80, 10, 5))
  header <- data.frame(PlotObservationID = c("p1", "p2"),
                       `Altitude (m)` = c(12, 2000), check.names = FALSE)
  classify <- function(plots) {
    suppressMessages(resy_classify(
      obs = obs[obs$PlotObservationID %in% plots, ],
      header = header[header$PlotObservationID %in% plots, ],
      expertfile = tmp, mc = 1L
    ))
  }
  both <- classify(c("p1", "p2"))
  alone <- classify("p1")
  expect_equal(unname(unlist(alone$plot.cond["p1", ])),
               unname(unlist(both$plot.cond["p1", ])))
  expect_equal(unname(alone$result.classification), "A")
})
