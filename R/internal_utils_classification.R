#' Resolve Multiple Classification Results to a Single Choice
#'
#' @description
#' Selects a single vegetation type classification when multiple expert system
#' rules have been triggered. Uses a priority-based resolution strategy to
#' determine the most appropriate classification outcome.
#'
#' @details
#' This function implements a conflict resolution mechanism for cases where a
#' vegetation plot satisfies the criteria of multiple classification rules
#' simultaneously. The resolution strategy prioritizes classifications according
#' to a predefined priority hierarchy:
#'
#' - If no classifications match: returns `"?"`
#' - If exactly one classification matches: returns that classification
#' - If multiple match: returns the one with the highest priority
#' - If several share the highest priority: returns `"+"`, the plot belongs to
#'   all of them
#'
#' This follows the procedure of the EUNIS-ESy expert system (Chytrý et al.
#' 2020, Applied Vegetation Science 23: 648-675, section 2.3.3): the rules of
#' the highest priority are applied first, and only plots that none of them
#' assigns go on to lower priorities. A plot matched by several rules of the
#' highest priority is therefore assigned to several types and never reaches
#' a lower priority.
#'
#' @param type_short_names character vector of matched classification short names
#'   (e.g., vegetation type abbreviations) from triggered expert system rules.
#'
#' @param vegtype.priority factor with ordered priority levels; later levels
#'   are higher priorities and take precedence.
#'
#' @param vegtype.formula.names.short character vector of all known vegetation
#'   type short names in the expert system, in the same order as the priority
#'   values in `vegtype.priority`.
#'
#' @return character scalar representing the chosen classification:
#'   - A vegetation type short name if a single highest-priority match is found
#'   - `"?"` if no classifications are provided
#'   - `"+"` if multiple classifications share the highest priority level
#' @keywords internal
#' @noRd
.resy_classify_choice <- function(
    type_short_names, vegtype.priority, vegtype.formula.names.short
) {
  
  if (length(type_short_names) == 0) return("?")
  if (length(type_short_names) == 1) return(type_short_names)

  p <- as.integer(vegtype.priority[fastmatch::fmatch(
    type_short_names, vegtype.formula.names.short
  )])
  top <- which(p == max(p, na.rm = TRUE))
  if (length(top) == 1L) type_short_names[top] else "+"
}

# Keep the strongest matching rule for each code, in code encounter order.
.resy_type_rule_indices <- function(hit, codes, priority) {
  ranked <- hit[order(as.integer(priority[hit]), decreasing = TRUE)]
  ranked[match(unique(codes[hit]), codes[ranked])]
}
