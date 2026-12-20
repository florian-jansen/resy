# resy_eval_plot() explains the classification of one plot in words. The tests
# check that it reads the plot's own row of the solver results when the header
# is in a different order from the observations, that conditions are stated with
# the plot's value, the required value and the species behind them, that the
# lower levels a plot did not reach are listed, and that rules read with the
# solver's and/or/not structure. The condition helpers are checked on a
# hand-built set of groups so each resolution rule is visible.

eval_plot_text <- function(...) {
  paste(capture.output(resy_eval_plot(...)), collapse = "\n")
}

classified_as <- function(res, p) {
  out <- capture.output(suppressWarnings(resy_eval_plot(res, p, lower = FALSE)))
  if (any(grepl("^No type's rule holds", out))) return("?")
  if (any(grepl("^Not classified: several types", out))) return("+")
  sub("^Classified as (\\S+) .*$", "\\1", grep("^Classified as ", out, value = TRUE))
}

test_that("a header in a different order from obs reports each plot's own types", {
  sp <- eval_plot_data()
  header <- as.data.frame(unique(sp["PlotObservationID"]))
  header <- header[rev(seq_len(nrow(header))), , drop = FALSE]
  res <- suppressMessages(
    resy_classify(sp, header, scheme = "Apennine-test", version = "2026-06-27", mc = 1L)
  )
  expect_false(identical(as.character(res$header$PlotObservationID),
                         names(res$types)))

  plots <- names(res$result.classification)
  got <- vapply(plots, function(p) classified_as(res, p), character(1))
  expect_equal(unname(got), unname(res$result.classification))
})

test_that("the species list shows species and cover only, largest cover first", {
  out <- capture.output(resy_eval_plot(apennine_result(), "AN57", lower = FALSE))
  i <- match("Plot AN57: 10 species", out)
  expect_false(is.na(i))
  expect_match(out[i + 1], "^ species +cover")
  expect_match(out[i + 2], "Fagus sylvatica +62.5")
  expect_false(any(grepl("group_names|PlotObservationID", out)))
})

test_that("the classification is stated in words with the type's name", {
  out <- eval_plot_text(apennine_result(), "AN57", lower = FALSE)
  expect_match(out, "Types whose rule holds: F (priority 2)", fixed = TRUE)
  expect_match(out, "Classified as F (Forest).", fixed = TRUE)
})

test_that("a lower level not reached is explained condition by condition", {
  out <- eval_plot_text(apennine_result(), "AN57")

  expect_match(out, "Why not a lower level of F:", fixed = TRUE)
  expect_match(out, "FB    Beech-fir montane forest: rule not met", fixed = TRUE)
  expect_match(out, "Rule: [1] and [2]", fixed = TRUE)
  expect_match(out, "[1] met      total cover of Beech-forest-trees is 62.7%, needs more than 15%",
               fixed = TRUE)
  expect_match(out, "[2] not met  total cover of Beech-forest-herbs is 0.6%, needs more than 10%",
               fixed = TRUE)
  expect_match(out, "Oxalis acetosella 0.5, Prenanthes purpurea 0.1", fixed = TRUE)
})

test_that("a condition under not that is met is marked as excluding", {
  out <- eval_plot_text(apennine_result(), "AN57", lower = FALSE, type = "N")

  expect_match(out, "Rule: ([1] or [2]) and not [3]", fixed = TRUE)
  expect_match(out, "[3] excludes total cover of Beech-forest-trees", fixed = TRUE)
})

test_that("a plot at a type without lower levels says so", {
  res <- apennine_result()
  p <- names(res$result.classification)[res$result.classification == "FB"][1]
  expect_output(resy_eval_plot(res, p), "FB has no lower levels.", fixed = TRUE)
})

test_that("an unclassified plot is shown against the top-level types", {
  res <- apennine_result()
  p <- names(res$result.classification)[res$result.classification == "?"][1]
  out <- eval_plot_text(res, p)
  expect_match(out, "No type's rule holds, so the plot is not classified.", fixed = TRUE)
  expect_match(out, "Top-level types not reached: 2 types, closest first", fixed = TRUE)
  expect_match(out, "Closest, in full", fixed = TRUE)
})

test_that("a type defined by several rules is listed once, by its closest rule", {
  file <- system.file("extdata", "classifications", "Apennine-test", "2026-06-27",
                      "expert.json", package = "RESY")
  x <- jsonlite::read_json(file)
  i <- which(vapply(x$rules, function(t) identical(t$code, "FB"), logical(1)))
  second <- x$rules[[i]]
  second$description <- "Beech-fir montane forest 2"
  second$expression <- "(<Abies alba GR 50> AND <#TC Beech-forest-herbs GR 10>)"
  x$rules <- append(x$rules, list(second), after = i)
  path <- tempfile(fileext = ".json")
  jsonlite::write_json(x, path, auto_unbox = TRUE, pretty = TRUE)

  sp <- eval_plot_data()
  header <- as.data.frame(unique(sp["PlotObservationID"]))
  res <- suppressMessages(resy_classify(sp, header, expert = resy_load_expert(expertfile = path),
                                        mc = 1L))
  ev <- .resy_plot_evidence(res, "AN57")
  ty <- ev$lower[[1]]$types
  expect_equal(sum(ty$code == "FB"), 1L)
  expect_equal(ty$rules[ty$code == "FB"], 2L)
  expect_equal(ty$name[ty$code == "FB"], "Beech-fir montane forest")
  expect_length(.resy_plot_evidence(res, "AN57", type = "FB", lower = FALSE)$types[[1]]$rules, 2L)
})

test_that("each code competes at the priority of its highest matching rule", {
  rules <- data.frame(code = c("X", "X", "Y", "X", "Z"),
                      priority = c("9", "1", "5", "7", "5"),
                      expression = c("<Fagus sylvatica GR 90>", "<Fagus sylvatica GR 0>",
                                     "<Fagus sylvatica GR 10>", "<Fagus sylvatica GR 50>",
                                     "<Fagus sylvatica EQ 30>"))
  rules$description <- rules$code
  path <- tempfile(fileext = ".json")
  on.exit(unlink(path))
  jsonlite::write_json(list(metadata = list(scheme = "test", version = "1"),
                            groups = list(), synonyms = list(`Fagus sylvatica` = list()),
                            rules = rules), path, auto_unbox = TRUE)
  ids <- c("sole", "other", "overlap", "priority-tie")
  obs <- data.frame(PlotObservationID = ids, TaxonName = "Fagus sylvatica",
                    Cover_Perc = c(5, 20, 60, 30))
  res <- suppressMessages(resy_classify(obs, obs["PlotObservationID"], expertfile = path, mc = 1L))

  # "priority-tie": Y and Z tie at 5, the highest matched priority, so the plot
  # is "+" and does not fall to X at 1.
  expect_equal(unname(res$result.classification[ids]), c("X", "Y", "X", "+"))
  expect_equal(res$types[["overlap"]], c("X", "Y"))
  expect_equal(as.character(res$candidates[plot_id == "other" & type == "X", priority]), "1")
  ev <- .resy_plot_evidence(res, "overlap", lower = FALSE, type = "X")
  expect_equal(ev$choice, res$result.classification[["overlap"]])
  expect_equal(as.character(ev$holds$priority), c("7", "5"))
  expect_equal(vapply(ev$types[[1]]$rules, `[[`, logical(1), "holds"), c(FALSE, TRUE, TRUE))
  res$result.classification[["overlap"]] <- "+"
  expect_equal(.resy_plot_evidence(res, "overlap", lower = FALSE)$choice, "+")
})

test_that("repeated conditions retain truth and negation per occurrence", {
  res <- apennine_result()
  t <- match("F", res$parsed$vegtype.formula.names.short)
  col <- .resy_rule_words(res$parsed$vegtype.formulas.p[t])$cols[1L]
  res$parsed$vegtype.formulas.p[t] <- sprintf("(col%d & !col%d & col%d)", col, col, col)
  ev <- .resy_plot_evidence(res, "AN57", lower = FALSE, type = "F")$types[[1]]$rules[[1]]
  expect_equal(ev$rule, "[1] and not [2] and [3]")
  expect_equal(ev$conditions$status, c("met", "excludes", "met"))
  expect_equal(ev$conditions$satisfied, c(TRUE, FALSE, TRUE))
})

test_that("lower = FALSE and siblings = FALSE leave the other types out", {
  out <- capture.output(resy_eval_plot(apennine_result(), "AN57", lower = FALSE, siblings = FALSE))
  expect_false(any(grepl("lower level", out, fixed = TRUE)))
  expect_equal(out[2], "Classified as F (Forest).")
  expect_equal(length(out), match("Plot AN57: 10 species", out) + 1 + 10)
})

test_that("an undefined type code is reported", {
  expect_output(resy_eval_plot(apennine_result(), "AN57", lower = FALSE, type = "ZZ"),
                "Type ZZ is not defined.", fixed = TRUE)
})

test_that("rules read with the solver's and/or/not structure", {
  expect_equal(.resy_rule_words("(col2 & col3)")$text, "[1] and [2]")
  r <- .resy_rule_words("(col4 | col5) &! col2")
  expect_equal(r$text, "([1] or [2]) and not [3]")
  expect_equal(r$cols, c(4L, 5L, 2L))
  expect_equal(r$negated, 3L)
  expect_equal(.resy_rule_words("(col1 &! col4 | col5) & col9")$text,
               "([1] and not [2] or [3]) and [4]")
})

test_that("conditions are put in words", {
  w <- function(x) .resy_condition_words(x)$words
  expect_equal(w("#TC Trees"), "total cover of Trees")
  expect_equal(w("#TC Trees EXCEPT #TC Picea"), "total cover of Trees not counting Picea")
  expect_equal(w("##Q +12 Grassland-species"), "sum of square-root covers of Grassland-species")
  expect_equal(w("#03 Coastal-saltmarsh-specialists"),
               "at least 3 species of Coastal-saltmarsh-specialists")
  expect_equal(w("### +01 Arable-weeds"), "number of species of Arable-weeds")
  expect_equal(w("#SC Trees EXCEPT Fagus sylvatica"),
               "highest cover of a single species of Trees not counting Fagus sylvatica")
  expect_equal(w("#T$"), "total cover of all species")
  expect_equal(w("$25"), "25% of the total cover")
  expect_equal(w("$$N DEG_LAT"), "DEG_LAT")
  expect_equal(w("Fagus sylvatica"), "cover of Fagus sylvatica")
  expect_equal(.resy_condition_words("#TC Trees")$unit, "%")
})

toy_groups <- list(c("Fagus sylvatica", "Abies alba"),
                   c("Picea abies", "Abies alba"))
toy_names <- c("Trees", "+12 Conifers")

test_that("a condition resolves to the taxa of the groups it names", {
  taxa <- function(x) .resy_condition_taxa(x, toy_groups, toy_names)

  expect_setequal(taxa("#TC Trees"), c("Fagus sylvatica", "Abies alba"))
  expect_setequal(taxa("##Q +12 Conifers"), c("Picea abies", "Abies alba"))
  expect_setequal(taxa("NON ##Q +12 Conifers"), c("Picea abies", "Abies alba"))
  expect_setequal(taxa("#02 Trees|#02 +12 Conifers"),
                  c("Fagus sylvatica", "Abies alba", "Picea abies"))
  expect_setequal(taxa("#TC Trees EXCEPT #TC Abies alba"), "Fagus sylvatica")
  expect_equal(taxa("Nardus stricta"), "Nardus stricta")
  expect_length(taxa("$$C Country"), 0L)
  expect_length(taxa("#T$"), 0L)
})

test_that("membership expressions become comparisons of condition columns", {
  conds <- c("#TC Trees", "#TC Trees EXCEPT #TC Abies alba", "#TC Abies alba")
  expect_equal(
    .resy_expressions_to_r(c("#TC Trees EXCEPT #TC Abies alba GR 20",
                             "#TC Trees GE #TC Abies alba", "#TC Abies alba EQ 0"), conds),
    c("col2 > 20", "col1 >= col3", "col3 == 0")
  )
})

test_that("an expression's conditions are its sides", {
  conds <- c("#TC Trees", "#TC Trees EXCEPT #TC Abies alba", "#TC Abies alba")
  expect_equal(
    .resy_expression_conditions("<#TC Trees EXCEPT #TC Abies alba GR 20>", conds),
    "#TC Trees EXCEPT #TC Abies alba"
  )
  expect_setequal(
    .resy_expression_conditions("<#TC Trees GR #TC Abies alba>", conds),
    c("#TC Trees", "#TC Abies alba")
  )
})

test_that("the other types at the level of the classified type are explained", {
  res <- apennine_result()
  out <- eval_plot_text(res, "AN57", lower = FALSE)
  expect_match(out, "Why not another top-level type:", fixed = TRUE)
  expect_match(out, "N     Non-forest", fixed = TRUE)
  expect_match(out, "rule not met: 1 of 3 conditions satisfied", fixed = TRUE)

  p <- names(res$result.classification)[res$result.classification == "NG"][1]
  sb <- .resy_plot_evidence(res, p, lower = FALSE)$siblings
  expect_equal(sb$parent, "N")
  expect_equal(sb$types$code, "NS")
  expect_false(sb$types$holds)
  expect_equal(sb$closest$code, "NS")
})

one_beech_plot <- function(rules) {
  obs <- data.frame(PlotObservationID = "p", TaxonName = "Fagus sylvatica", Cover_Perc = 50)
  suppressMessages(resy_classify(obs, obs["PlotObservationID"],
                                 expertfile = tiny_expert(rules), mc = 1L))
}

test_that("a sibling whose rule holds is reported as losing on priority", {
  res <- one_beech_plot(data.frame(
    code = c("A", "A1", "A2", "A3"), priority = c("1", "5", "3", "3"),
    expression = c("<Fagus sylvatica GR 0>", "<Fagus sylvatica GR 10>",
                   "<Fagus sylvatica GR 20>", "<Fagus sylvatica GR 90>")))
  expect_equal(res$result.classification[["p"]], "A1")

  ev <- .resy_plot_evidence(res, "p", type = "A2")
  ty <- ev$siblings$types
  expect_equal(ev$siblings$parent, "A")
  expect_equal(ty$code, c("A2", "A3"))
  expect_equal(ty$holds, c(TRUE, FALSE))
  expect_equal(ty$why[1], "rule holds at priority 3, but A1 has priority 5")
  expect_equal(ev$types[[1]]$verdict, "rule holds at priority 3, but A1 has priority 5")
  expect_equal(.resy_plot_evidence(res, "p", type = "A1")$types[[1]]$verdict,
               "classified as A1 (priority 5)")

  out <- eval_plot_text(res, "p")
  expect_match(out, "Why not another type under A: 2 types, closest first", fixed = TRUE)
  expect_match(out, "A1 has no lower levels.", fixed = TRUE)
  expect_false(grepl("another type", eval_plot_text(res, "p", siblings = FALSE), fixed = TRUE))
})

test_that("a lower level whose rule holds is listed with the priority that beat it", {
  res <- one_beech_plot(data.frame(code = c("A", "A1"), priority = c("5", "3"),
                                   expression = c("<Fagus sylvatica GR 0>", "<Fagus sylvatica GR 10>")))
  lv <- .resy_plot_evidence(res, "p")$lower[[1]]
  expect_equal(lv$types$code, "A1")
  expect_equal(lv$types$why, "rule holds at priority 3, but A has priority 5")
})

test_that("a tie is named in the verdict of each tied type", {
  res <- one_beech_plot(data.frame(code = c("A1", "A2"), priority = c("5", "5"),
                                   expression = c("<Fagus sylvatica GR 10>", "<Fagus sylvatica GR 20>")))
  ev <- .resy_plot_evidence(res, "p", type = "A2")
  expect_equal(ev$choice, "+")
  expect_null(ev$siblings)
  expect_equal(ev$types[[1]]$verdict,
               "rule holds at priority 5, tied with A1, so the plot is not classified")
})

test_that("siblings follow the group levels the codes imply", {
  res <- one_beech_plot(data.frame(code = c("Q51", "Q52", "Q61"), priority = c("2", "2", "2"),
                                   expression = c("<Fagus sylvatica GR 10>", "<Fagus sylvatica GR 60>",
                                                  "<Fagus sylvatica GR 70>")))
  sb <- .resy_plot_evidence(res, "p", lower = FALSE)$siblings
  expect_equal(sb$parent, "Q5")
  expect_equal(sb$types$code, "Q52")
})
