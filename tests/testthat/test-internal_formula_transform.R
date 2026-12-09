# .resy_transform_formulas() completes the membership expressions of a system
# before the solver reads them. The test checks that an #SC comparison gets its
# EXCEPT clause by its literal text, so a condition holding a regular-expression
# character such as "|" or "+" changes exactly the expressions that contain it.

transform_sc <- function(formulas) {
  RESY:::.resy_transform_formulas(
    aggs = list(), groups = list(), membership.formulas = formulas,
    membership.formula.names = paste(seq_along(formulas), paste0("T", seq_along(formulas)))
  )
}

test_that("an #SC condition with '|' completes only its own expression", {
  out <- transform_sc(c("<#SC A|#SC B GR #SC C>", "<#SC A GR 5>"))
  expect_equal(out$membership.expressions,
               c("#SC A|#SC B GR #SC C EXCEPT #SC A|#SC B", "#SC A GR 5"))
  expect_equal(unname(out$formulas),
               c("<#SC A|#SC B GR #SC C EXCEPT #SC A|#SC B>", "<#SC A GR 5>"))
})

test_that("an #SC condition on a discriminating group with '+' is completed", {
  out <- transform_sc("<#SC +12 Conifers GR #SC Pinus>")
  expect_equal(out$membership.expressions,
               "#SC +12 Conifers GR #SC Pinus EXCEPT #SC +12 Conifers")
  expect_equal(unname(out$formulas), "<#SC +12 Conifers GR #SC Pinus EXCEPT #SC +12 Conifers>")
})

test_that("a ##D condition is read as ##Q, with a warning naming the rule", {
  # EUNIS-ESy 2021-06-01, rule N: written "##D +11", in 2025-10-03 "##Q +12".
  expect_warning(
    out <- transform_sc(c("(<##D +11 Sand> NOT <#TC Trees GR 05>)", "<##Q +11 Marsh>")),
    "group's set): T1.", fixed = TRUE
  )
  expect_equal(out$membership.expressions,
               c("##Q +11 Sand GR NON ##Q +11 Sand", "#TC Trees GR 05",
                 "##Q +11 Marsh GR NON ##Q +11 Marsh"))
  expect_false(any(grepl("##D", out$formulas, fixed = TRUE)))
  expect_no_warning(transform_sc("<##Q +11 Marsh>"))
})

test_that("a system without numbers in its conditions keeps all its conditions", {
  out <- transform_sc(c("<$$C Country EQ Italy>", "<$$C Country EQ France>"))
  expect_setequal(out$group.defs, c("$$C Country", "France", "Italy"))
})
