# Lookup from every name an expert system knows to the aggregate it belongs to:
# each member of an aggregation maps to the aggregate, and each aggregate to
# itself. Empty and missing names are dropped; a name listed under several
# aggregates keeps the first.
.resy_agg_lookup <- function(aggs) {
  if (!length(aggs)) return(stats::setNames(character(), character()))
  canon <- names(aggs)
  lookup <- c(
    stats::setNames(rep(canon, lengths(aggs)), as.character(unlist(aggs, use.names = FALSE))),
    stats::setNames(canon, canon)
  )
  keep <- !is.na(names(lookup)) & nzchar(names(lookup)) & !is.na(lookup) & nzchar(lookup)
  lookup <- lookup[keep]
  lookup[!duplicated(names(lookup))]
}

# Lookup for an expert system without a backbone, from every name it knows to
# the taxon concept that name counts for: Section 1 maps aggregate names and
# their members to the aggregate; a species that only a species group or a
# membership condition names counts for itself.
.resy_section1_lookup <- function(parsed) {
  targets <- .resy_expert_names(parsed, mapping = FALSE)$targets
  lookup  <- c(.resy_agg_lookup(parsed$aggs), stats::setNames(targets, targets))
  lookup[!duplicated(names(lookup))]
}

# Sets `obs$TaxonConcept` for an expert system without a backbone: the taxon
# concept in `lookup` (see .resy_section1_lookup()) that each record counts
# for. A record is looked up by the concept it already has (from the
# deprecated synonym resolution), otherwise by `TaxonName`. A record that
# counts for no concept of `lookup` keeps its concept, or NA.
.resy_aggregate_taxa <- function(obs, lookup) {
  if (!inherits(obs, "data.table")) obs <- data.table::as.data.table(obs)
  current <- if ("TaxonConcept" %in% names(obs)) as.character(obs$TaxonConcept) else
    rep(NA_character_, nrow(obs))
  key <- data.table::fcoalesce(current, as.character(obs$TaxonName))
  obs$TaxonConcept <- data.table::fcoalesce(unname(lookup[key]), current)
  obs
}

# The taxon key the solver matches against the species of the expert system:
# the taxon concept of a record, or for a record that counts for none, the name
# as recorded. That name matches no expert species, but keeps records of
# different names distinct when taxa are counted.
.resy_taxon_key <- function(obs) {
  name <- as.character(obs$TaxonName)
  if (!"TaxonConcept" %in% names(obs)) return(name)
  data.table::fcoalesce(as.character(obs$TaxonConcept), name)
}
