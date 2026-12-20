#' Check species names against an expert system's species list
#'
#' @description
#' `r lifecycle::badge("experimental")`
#' Validates taxon names in a plot observation table against the species names
#' of the loaded expert system: the aggregates of Section 1 with the names they
#' include, and the species that a species group or a membership condition
#' names. Returns a per-name table with the taxon concept of the expert system
#' each name counts for.
#'
#' For an expert system with a taxonomic backbone (Section 1 names e.g.
#' EuroSL), names are matched against the backbone instead (see
#' [resy_backbone()]): a name counts for an expert taxon if the backbone places
#' it at or below that taxon. Names with cf. or ? are ignored; a name with aff.
#' is matched to the taxon above the one it names. Names that
#' cannot be used are marked as potentially important (their genus is used by
#' the expert system, or they are broader than an expert taxon) or probably
#' unimportant; `summary()` lists both.
#'
#' With the vegdata package (2.0.0 or later) installed, names are matched with
#' [vegdata::taxname.match()]: as written, without author citation, as
#' aggregate, as a spelling variant by the rules of botanical Latin (y/i, double
#' letters, ph/f, gender endings: `Fagus sylvaticus`, `Festuca rupicolla`) and
#' with a typo of one letter (`Fagus sylvatia`). A name farther from a backbone
#' name is not matched: it may be another taxon (`Knautia ceretanica`, close to
#' `K. ceretana`); `status` is `"spelling_unclear"` and `reason` gives the name
#' it is close to. Names of several taxa (`Juncus effusus/conglomeratus`, also
#' with `+` or ` or `) count for the lowest backbone taxon that holds all of
#' them, an aggregate or the genus. Without vegdata, RESY matches names as
#' written, without author citation and as aggregate, and names with `/` as
#' above. Names marked `(cult.)` count only for an expert taxon written the
#' same way.
#'
#' This is a purely offline check; no external name-resolution service is
#' called.
#'
#' The result is a `resy_taxa` data frame. Printing it shows what each column
#' holds and how many names matched; [base::summary()] returns the match counts and
#' the unmatched names.
#'
#' @param obs A data frame or `data.table` with a column holding taxon names.
#' @param parsed A `resy_parsed_expert` object from [resy_load_expert()].
#' @param col Name of the column in `obs` that holds taxon names. If `NULL`
#'   (default), uses `TaxonName`, then Darwin Core `scientificName`.
#' @return A `resy_taxa` data frame with one row per unique taxon name in `obs`:
#'   \describe{
#'     \item{`scientificName`}{The name as submitted in `obs`.}
#'     \item{`TaxonConcept`}{The taxon concept of the expert system that the
#'       name counts for, under the name the expert system uses for it; the
#'       value [resy_classify()] writes to `obs$TaxonConcept`. `NA` when the
#'       name counts for none.}
#'     \item{`matched`}{`TRUE` if the name was found among the species names
#'       of the expert system (with a backbone: matched in a usable way).}
#'   }
#'   With a taxonomic backbone, further columns: `TaxonConceptID` (the
#'   backbone ID of `TaxonConcept`), `backbone_concept` (the
#'   accepted name of the backbone concept the name was matched to), `match`,
#'   `status`, `importance` and `reason`.
#' @seealso [resy_load_expert()], [resy_harmonize_eunis()]
#' @examples
#' parsed <- resy_load_expert(scheme = "Apennine-test", version = "2026-06-27")
#'
#' obs <- data.frame(
#'   PlotObservationID = c("p1", "p1", "p2"),
#'   TaxonName = c("Fagus sylvatica",     # canonical name
#'                 "Abies alba Mill.",    # listed synonym of "Abies alba"
#'                 "Planta inventa")      # unknown to the expert system
#' )
#' checked <- resy_check_taxonomy(obs, parsed)
#' checked
#' summary(checked)
#'
#' # Names held in a differently named column
#' names(obs)[2] <- "species"
#' resy_check_taxonomy(obs, parsed, col = "species")
#' @export
resy_check_taxonomy <- function(obs, parsed, col = NULL) {

  if (!inherits(parsed, "resy_parsed_expert"))
    stop("`parsed` must be a resy_parsed_expert object (from resy_load_expert()).")
  col <- .resy_species_col(obs, col, arg = "col")

  if (!is.null(parsed$backbone)) {
    bb <- .resy_backbone_get(parsed$backbone$name, version = parsed$backbone$version)
    taxa <- .resy_backbone_plot_taxa(obs[[col]], .resy_backbone_expert(parsed, bb), bb)
    return(.resy_backbone_taxa_table(taxa, col, parsed$backbone))
  }

  lookup <- .resy_section1_lookup(parsed)
  taxa      <- unique(as.character(obs[[col]]))
  taxa      <- taxa[!is.na(taxa)]
  matched   <- taxa %in% names(lookup)
  concept   <- lookup[taxa]
  concept[!matched] <- NA_character_

  out <- data.frame(
    scientificName = taxa,
    TaxonConcept   = unname(concept),
    matched        = matched,
    stringsAsFactors = FALSE
  )
  .resy_taxa(
    out, input_col = col, name_col = "scientificName",
    columns = c(
      scientificName = "Name as submitted",
      TaxonConcept   = "Expert taxon concept it counts for; NA when unmatched",
      matched        = "TRUE if found among the species names of the expert system"
    ),
    reference = sprintf("checked against %d species names of the expert system",
                        length(unique(lookup)))
  )
  
}
