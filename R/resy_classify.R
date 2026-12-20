
#' @noRd
.resy_init_plot_conditions <- function(obs, membership.expressions) {
  if (!inherits(obs, "data.table")) obs <- data.table::as.data.table(obs)
  if (!"PlotObservationID" %in% names(obs)) stop("obs must contain PlotObservationID")
  plots <- as.character(unique(obs$PlotObservationID))
  
  k <- length(membership.expressions %||% character(0))
  cn <- paste0("col", seq_len(k))
  
  array(0, c(length(plots), k),
        dimnames = list(plots, cn))
}



#' Classify vegetation plots with the expert system
#'
#' @description
#' `r lifecycle::badge("experimental")`
#' Loads an expert system (by file or by scheme/version), matches the species
#' of the plots to it, evaluates the membership conditions, and returns plot
#' classifications.
#'
#' How species names are matched depends on Section 1 of the expert system:
#' * An expert system with a taxonomic backbone (the bundled defaults, e.g.
#'   EUNIS `2025-10-03-EuroSL` with EuroSL) resolves the plot names to taxon
#'   concepts of the backbone (see [resy_backbone()]). A plot taxon counts for
#'   an expert taxon if the backbone places it at or below that taxon. Names
#'   that cannot be used are reported in the result's `taxon_resolution`,
#'   split into potentially important and probably unimportant ones (see the
#'   taxonomy vignette).
#' * An expert system with species aggregations in Section 1 (the published
#'   EUNIS-ESy releases) classifies the names as they are given, after merging
#'   the names each aggregation lists.
#'
#' @param obs Observations as a data frame or `data.table` with at least columns
#'   describing plot id, the species name (see `species_col`), and the cover
#'   `Cover_Perc`. Darwin Core names are accepted: `eventID` for the plot id,
#'   `scientificName` for the species, and `organismQuantity` for the cover when
#'   `organismQuantityType` is a percent cover such as `"\% cover"`. Rows of
#'   the same plot and species name, such as one species recorded in several
#'   layers, are merged into one record whose cover combines the layer covers
#'   assuming random overlap (Fischer 2015, \doi{10.1111/avsc.12130}).
#' @param header Plot header data frame with one row per plot; required for
#'   evaluating $$C/$$N. Darwin Core `country` is accepted for `Country`, and
#'   `Altitude` or Darwin Core
#'   `minimumElevationInMeters`/`maximumElevationInMeters` for `Altitude (m)`.
#' @param expertfile Optional path to expert-system file (.json/.txt). If set, takes precedence.
#' @param scheme Scheme name (default: "EUNIS").
#' @param version Version identifier. If NULL, uses latest available version for the scheme.
#' @param location Where to look for `scheme`/`version`, in search order; see
#'   [resy_load_expert()]. Defaults to both `"user"` and `"package"`.
#' @param id_col Optional name of the plot id column. If NULL, tries
#'   PlotObservationID, then PlotID, then Darwin Core eventID.
#' @param species_col Name of the column in `obs` holding the species name. If
#'   `NULL` (default), uses `TaxonName`, then Darwin Core `scientificName`.
#'   The names are kept as recorded in `obs$TaxonName` of the result; the
#'   taxon concept of the expert system each record counts for is written to
#'   `obs$TaxonConcept`, with a taxonomic backbone its ID in the backbone to
#'   `obs$TaxonConceptID` (`NA` when it counts for none). `TaxonConcept` and
#'   `TaxonConceptID` columns of `obs` are replaced.
#' @param mc Number of CPU cores to use. By default the value of
#'   `getOption("mc.cores")` when it is set, otherwise three quarters of the
#'   cores of the machine; at most 2 while `R CMD check` limits the cores
#'   (environment variable `_R_CHECK_LIMIT_CORES_`). On Windows the plots are
#'   always classified on one core.
#' @param expert An expert system already read with [resy_load_expert()]. When
#'   given, `expertfile`, `scheme`, `version` and `location` are not used, so
#'   data classified in several parts reads the expert system only once.
#' @return An object of class `resy_result`. Its `obs` holds the plot records
#'   with `TaxonName` (the name as recorded), `TaxonConcept` (the expert
#'   taxon concept it counts for) and `TaxonConceptID` (its backbone ID). For an expert system with a
#'   taxonomic backbone, `taxon_resolution` is the table of plot taxon names
#'   matched against the backbone (as from [resy_check_taxonomy()]); its
#'   `summary()` lists the names not matched, split into potentially important
#'   and probably unimportant ones, and `backbone_version` is the version of the
#'   backbone used; otherwise both are `NULL`. The expert-system release is
#'   reported by [resy_provenance()].
#' @seealso [resy_check_taxonomy()], [resy_backbone()], [resy_provenance()]
#' @examples
#' \donttest{
#' # Classify the bundled example plots with the minimal Apennine-test scheme.
#' species <- utils::read.csv(
#'   system.file("extdata", "data_example_species.csv", package = "RESY")
#' )
#'
#' # A one-row-per-plot header is required even without geographic conditions.
#' header <- as.data.frame(unique(species["PlotObservationID"]))
#'
#' res <- resy_classify(species, header, scheme = "Apennine-test", version = "2026-06-27",
#'                      species_col = "scientificName")
#' head(res$result.classification)
#' }
#' @export
resy_classify <- function(obs,
                          header,
                          expertfile = NULL,
                          scheme = "EUNIS",
                          version = NULL,
                          location = c("user", "package"),
                          id_col = NULL,
                          species_col = NULL,
                          mc = .resy_default_cores(),
                          expert = NULL) {
  if (!inherits(obs, "data.table")) obs <- data.table::as.data.table(obs)
  species_col <- .resy_species_col(obs, species_col)
  obs <- .resy_adopt_columns(obs, "Cover_Perc")
  header <- .resy_adopt_columns(header, c("Country", "Altitude (m)"))

  parsed <- expert %||% resy_load_expert(expertfile = expertfile, scheme = scheme,
                                         version = version, location = location)

  # The names as recorded go to TaxonName, whatever column held them; the
  # concepts they count for are set below.
  obs$TaxonConcept <- NA_character_
  obs$TaxonConceptID <- NA_character_
  if (species_col != "TaxonName") obs$TaxonName <- as.character(obs[[species_col]])

  tmp <- .resy_standardize_plot_id(obs, header, id_col = id_col)
  obs <- tmp$obs
  header <- tmp$header

  # A species recorded in several layers counts once, with the layer covers
  # combined.
  obs <- .resy_merge_layers(obs)

  # Numeric header conditions ($$N) on a column the header lacks or on a
  # missing value are evaluated as 0 by the solver; categorical ones ($$C) as
  # equal to no value. Say which columns and how many plots this affects.
  header_conds <- parsed$conditions[startsWith(parsed$conditions, "$$C") |
                                      startsWith(parsed$conditions, "$$N")]
  header_cols <- trimws(substring(header_conds, 4L))
  missing_cols <- setdiff(unique(header_cols), names(header))
  if (length(missing_cols)) {
    warning("`header` is missing columns used by the expert system: ",
            paste(missing_cols, collapse = ", "),
            ". Rules using these columns are evaluated with a value of 0 ",
            "(numeric columns) or as equal to no value (categorical columns).",
            call. = FALSE)
  }
  num_cols <- intersect(unique(header_cols[startsWith(header_conds, "$$N")]),
                        names(header))
  in_obs <- header$PlotObservationID %in% obs$PlotObservationID
  n_na <- vapply(num_cols, function(col) sum(is.na(header[[col]][in_obs])),
                 integer(1))
  n_na <- n_na[n_na > 0]
  if (length(n_na)) {
    warning("Header columns used by the expert system have missing values: ",
            paste0(names(n_na), " (", n_na, ifelse(n_na == 1, " plot)", " plots)"),
                   collapse = ", "),
            ". Conditions on them are evaluated as if the value were 0.",
            call. = FALSE)
  }

  # Expert systems with a taxonomic backbone: plot taxa count for an expert
  # taxon if the backbone places them at or below it. Otherwise Section 1
  # maps them to the concepts it defines.
  if (!is.null(parsed$backbone)) {
    bb <- .resy_backbone_apply(obs, parsed)
    obs2 <- bb$obs
    parsed <- bb$parsed
    taxon_resolution <- .resy_backbone_taxa_table(bb$taxa, species_col, parsed$backbone)
    backbone_version <- bb$version
    .resy_backbone_message(bb$taxa)
  } else {
    obs2 <- .resy_aggregate_taxa(obs, .resy_section1_lookup(parsed))
    taxon_resolution <- backbone_version <- NULL
  }
  plot.cond <- .resy_init_plot_conditions(obs2, parsed$conditions)
  
  res <- .resy_solve_membership(
    obs = obs2,
    header = header,
    parsed = parsed,
    plot.cond = plot.cond,
    mc = mc
  )
  
  # Build a long table of all possible assignments (types) per plot with priorities.
  empty_cand <- data.table::data.table(
    plot_id       = character(),
    type          = character(),
    priority      = character(),
    priority_rank = integer()
  )
  cand <- empty_cand
  n_types <- lengths(res$types)
  if (sum(n_types) > 0) {
    ty <- as.character(unlist(res$types, use.names = FALSE))
    pr <- parsed$vegtype.priority[unlist(res$type_rules, use.names = FALSE)]
    cand <- data.table::data.table(
      plot_id       = rep(as.character(names(res$types)), n_types),
      type          = ty,
      priority      = pr,
      priority_rank = as.integer(pr)
    )
    data.table::setorder(cand, plot_id, -priority_rank, type)
  }
  
  src <- parsed$source
  structure(
    c(list(obs = obs2, header = header, expertfile = expertfile,
           scheme = src$scheme %||% scheme, version = src$version %||% version,
           prefer = location, candidates = cand, taxon_resolution = taxon_resolution,
           backbone_version = backbone_version),
      res,
      list(parsed = parsed)),
    class = "resy_result"
  )
}
