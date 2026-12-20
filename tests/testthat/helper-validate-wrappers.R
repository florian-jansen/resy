# Single-formula forms of the vectorised validator and solver helpers, kept for
# the tests that check one formula or one group expression at a time.

# Validate a single formula string. Returns an error message or NA_character_;
# a warning is appended to `warn_env$w`.
.resy_esy_check_formula <- function(formula, ctx, strict, warn_env) {
  res <- .resy_esy_check_formulas(formula, ctx, strict)
  if (!is.na(res$warning)) warn_env$w <- c(warn_env$w, res$warning)
  res$error
}

# Group names referenced by the membership expressions of one formula.
.resy_esy_extract_group_refs <- function(formula) {
  unique(as.character(unlist(.resy_esy_group_refs_list(formula), use.names = FALSE)))
}

# The taxa of one group expression, groups joined by "|".
.resy_group_taxa_union <- function(x, groups, groups.names, prefix = NULL) {
  .resy_group_taxa_union_list(paste(x, collapse = "|"), groups, groups.names, prefix = prefix)[[1]]
}
