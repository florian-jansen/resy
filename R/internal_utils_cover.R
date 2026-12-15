#' Calculate Total Cover from Individual Cover Values
#'
#' @description
#' Computes the total coverage from a vector of individual cover percentages,
#' accounting for overlapping coverage between species or layers. Uses the
#' complement method: total cover = 1 - (product of complements).
#'
#' @details
#' This function is designed for use with vegetation plot data where multiple
#' species or layers can overlap. Instead of simple addition, which would
#' overestimate total cover, this function uses the mathematical complement
#' formula:
#'
#' Total Cover = (1 - ∏(1 - cover_i/100)) × 100
#'
#' This approach is standard in vegetation science for combining cover values
#' from different species or strata where overlapping coverage exists.
#'
#' The result is rounded to 10 decimal places to minimize floating-point
#' arithmetic artifacts.
#'
#' @param x numeric vector of cover values (0-100), typically representing
#'   individual species or layer coverage percentages in a vegetation plot.
#'
#' @return numeric scalar representing the total cover percentage (0-100),
#'   rounded to 10 decimal places.
#'
#' @keywords internal
#' @noRd
.total_cover <- function(x) round((1 - prod(1 - x/100)) * 100, 10)

#' Merge the records of one taxon in a plot
#'
#' @description
#' A species recorded in several layers of a plot (tree, shrub and herb layer)
#' has one row per layer. The rows of the same plot and the same name are
#' merged into one record whose cover combines the layer covers with
#' `.total_cover()`, assuming the layers overlap at random (Fischer 2015,
#' Applied Vegetation Science 18, https://doi.org/10.1111/avsc.12130). The
#' species then counts once in species numbers, and its cover in sums and
#' maxima is its cover in the whole plot. Missing covers are left out; a
#' record with only missing covers keeps `NA`. The first row of each plot and
#' name keeps its other columns.
#'
#' @param obs A `data.table` or data frame with `PlotObservationID`,
#'   `TaxonName` and optionally `Cover_Perc`.
#' @return `obs` with one row per plot and name.
#' @keywords internal
#' @noRd
.resy_merge_layers <- function(obs) {
  key <- paste(obs$PlotObservationID, obs$TaxonName, sep = "\r")
  if (!anyDuplicated(key)) return(obs)
  first <- !duplicated(key)
  if ("Cover_Perc" %in% names(obs)) {
    layered <- key %in% key[!first]
    combined <- vapply(split(as.numeric(obs$Cover_Perc[layered]), key[layered]),
                       function(v) if (all(is.na(v))) NA_real_ else .total_cover(v[!is.na(v)]),
                       numeric(1))
    cover <- as.numeric(obs$Cover_Perc)
    at <- layered & first
    cover[at] <- unname(combined[key[at]])
    obs$Cover_Perc <- cover
  }
  if (data.table::is.data.table(obs)) obs[first] else obs[first, , drop = FALSE]
}
