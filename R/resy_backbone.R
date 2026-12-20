# Taxonomic backbone of an expert system.
#
# An expert system whose Section 1 names a taxonomic backbone (instead of
# listing species aggregations) is evaluated along the backbone's taxon tree: a
# plot taxon counts for an expert taxon if the backbone places it at or below
# that taxon. Names are matched with vegdata::taxname.match() when vegdata is
# installed, otherwise by RESY itself (.resy_match_names()), using only
# matching steps that keep the taxon concept.

.resy_backbone_cache <- new.env(parent = emptyenv())

# Matching steps of vegdata::taxname.match() that keep the taxon concept. Left
# out: "infraspecific" and "genus" (widen a name). The "aggregate" step maps
# agg./s. l. to the aggregate; its fallback "aggregate as species" is rejected.
# "simplify" catches spelling variants by the rules of botanical Latin (y/i,
# double letters, gender endings: Fagus sylvaticus, Festuca rupicolla); vegdata
# keeps rank markers and s. str./s. l. (keep.concept), and it counts only for a
# name with an epithet whose genus stays as written: the endings of genus names
# are too short to tell genera apart (Pycreus, Picris), and another genus is no
# spelling variant (Bunias, Bunium). "fuzzy" takes typos only (one letter);
# farther names are often correctly spelled names of other taxa (Knautia
# ceretanica, near K. ceretana), reported with the name they are near
# ("spelling_unclear"). "combination" matches names of several taxa ("Juncus
# effusus/conglomeratus", "+", " or ") to the lowest taxon containing all of
# them: an aggregate, or the genus. Misapplied names ("auct.") are never
# matched by vegdata.
.resy_backbone_steps <- c("exact", "aggregate", "simplify", "fuzzy", "accepted genus", "combination")

# Genus of a name, without a hybrid sign.
.resy_genus <- function(x) sub(" .*", "", sub("^(\u00d7\\s*|x )", "", trimws(x)))

# Determination qualifiers: what such a record represents is unknown, so it is
# never matched.
.resy_uncertain_re <- "(^|\\s)(cf\\.?|\\?)(\\s|$)"
# aff.: related to the named taxon, but probably another one. Such a record is
# matched to the taxon above the named one (its aggregate, species or genus).
.resy_aff_re <- "(^|\\s)aff\\.(\\s|$)"
# Names whose extent differs from the plain species.
.resy_broad_re <- "\\s(aggr?\\.|s\\. ?l\\.|sens\\. ?lat\\.|sensu lato|coll\\.|\\(group\\))(\\s|$)"
.resy_strict_re <- "\\s(s\\. ?str\\.|sens\\. ?str\\.|sensu stricto)(\\s|$)"
# Planted taxa ("Fagus sylvatica (cult.)"): expert systems name them apart from
# the wild taxon, so they are never matched to a backbone concept and count
# only as written.
.resy_cultivated_re <- "\\(cult\\.?\\)"
# Classes of backbone ranks, by the rank names of EuroSL and the rank codes of
# lists standardised by vegdata (GermanSL): `broad`, the ranks a broad name
# (agg., s. l., coll.) may resolve to; `coarse`, the genus and the ranks above
# it, whose records are too coarse to count for any species.
.resy_rank_classes <- list(
  broad = c("Aggregate", "Coll. species", "Aggregate group", "Species Group", "Section",
            "Subsection bot.", "Subgenus", "Section list", "Unranked (infrageneric)",
            "AGG", "AG2", "AG3", "GRP", "SER", "SEC", "SGE"),
  coarse = c("Genus", "Tribe", "Subfamily", "Family", "Order", "Superorder", "Subclass",
             "Class", "Subdivision", "Division", "Phylum", "Suprageneric Taxon", "taxon root",
             "GAT", "TRI", "SFA", "FAM", "ORD", "ORA", "KLA", "UKL", "CL6", "ABT", "UAB", "ROOT")
)

# Whether each rank in `rank` belongs to rank class `class`.
.resy_rank_is <- function(rank, class) rank %in% .resy_rank_classes[[class]]

# Backbone declaration of a Section 1 body: the first line with text holds the
# backbone name, its URL and optionally a version ("EuroSL
# https://eurosl.infinitenature.org 2026-11-24"). NULL when the body is not a
# backbone declaration.
.resy_parse_backbone <- function(lines) {
  x <- trimws(lines[grepl("[^ \t\r\n]", lines)])
  if (!length(x)) return(NULL)
  tok <- strsplit(x[1L], "\\s+")[[1L]]
  if (length(tok) < 2L || !grepl("^https?://", tok[2L])) return(NULL)
  list(name = tok[1L], url = tok[2L],
       version = if (length(tok) >= 3L) tok[3L] else NA_character_)
}

# The Section 1 body declaring `backbone`.
.resy_backbone_line <- function(backbone) {
  trimws(paste(backbone$name, backbone$url,
               if (!is.na(backbone$version %||% NA)) backbone$version else ""))
}

#' Load the taxonomic backbone of an expert system
#'
#' @description
#' `r lifecycle::badge("experimental")`
#' Reads the taxonomic reference list that an expert system declares in
#' Section 1 (for EUNIS: EuroSL).
#'
#' Where the list comes from, in order:
#' 1. `source`, if given: a path to an SQLite file holding the list in a table
#'    named after the backbone, a (compressed) CSV file, or a data frame with
#'    the list;
#' 2. the option `resy.backbone` (same forms), e.g.
#'    `options(resy.backbone = "~/EuroSL.sqlite")`;
#' 3. a release downloaded with [resy_download_backbone()], or the release
#'    that ships with RESY; the version the expert system declares comes
#'    first.
#'
#' A list in the EuroSL layout (columns `TaxonUsageID`, `TaxonName`, `status`,
#' `TaxonConceptID`, `TaxonRank`, `parentTaxonID`) and a list standardised by
#' the vegdata package are both read. The list is read once per session; a
#' list read from a file is also kept in RESY's cache directory (see
#' [resy_load_expert()]) for later sessions.
#'
#' @param expert A `resy_parsed_expert` (from [resy_load_expert()]) declaring
#'   a backbone, or the backbone name (e.g. `"EuroSL"`).
#' @param source Optional path to an SQLite or CSV file, or a data frame; see
#'   above.
#' @return A `data.table` with one row per name of the reference list
#'   (columns `TaxonUsageID`, `TaxonName`, `TaxonConceptID`, `SYNONYM`,
#'   `taxonRank`, `parentTaxonConceptID`).
#' @examples
#' bb <- resy_backbone("EuroSL")
#' nrow(bb)
#' @seealso [resy_download_backbone()], [resy_check_taxonomy()], [resy_classify()]
#' @export
resy_backbone <- function(expert, source = getOption("resy.backbone")) {
  name <- if (inherits(expert, "resy_parsed_expert")) expert$backbone$name else expert
  if (is.null(name) || !nzchar(name))
    stop("The expert system declares no taxonomic backbone.", call. = FALSE)
  version <- if (inherits(expert, "resy_parsed_expert")) expert$backbone$version
  .resy_backbone_get(name, source, version)$list
}

# Where a backbone can be downloaded from, by name. Adding a backbone is one
# entry: the URL of its SQLite file (gzip-compressed or not) holding a table
# named after the backbone.
.resy_backbone_sources <- list(
  EuroSL = "https://eurosl.infinitenature.org/EuroSL/latest/EuroSL.sqlite.gz"
)

# The backbone `name` with its lookups, cached per session: `list` (the
# reference list), `concept_of` (usage -> accepted concept), `parent`,
# `name_of` and `rank_of` (by accepted concept) and `version`. `version` is
# the version the expert system declares; it picks among the backbones RESY
# has.
.resy_backbone_get <- function(name, source = getOption("resy.backbone"), version = NULL) {
  path <- if (is.null(source)) .resy_backbone_locate(name, version) else source
  key <- if (is.data.frame(path)) rlang::hash(path) else
    paste(name, normalizePath(path, winslash = "/", mustWork = FALSE))
  if (!is.null(.resy_backbone_cache[[key]])) return(.resy_backbone_cache[[key]])

  if (is.character(path) && grepl("\\.rds$", path, ignore.case = TRUE)) {
    # a backbone prepared with .resy_backbone_prepare(), with its lookups
    if (!file.exists(path)) stop("Backbone file not found: ", path, call. = FALSE)
    bb <- readRDS(path)
  } else {
    # A list read from a file is kept prepared in RESY's cache directory, so
    # that later sessions skip reading it and computing its lookups.
    file <- if (is.character(path)) .resy_cache_file(path, scheme = "backbone", version = name)
    bb <- .resy_cache_read(file)
    if (is.null(bb)) {
      bb <- .resy_backbone_from(.resy_backbone_standardise(.resy_backbone_read(name, path)))
      if (!is.null(file)) {
        bb <- .resy_backbone_prepare(bb)
        .resy_cache_write(file, bb, path)
      }
    }
  }
  bb <- .resy_backbone_memo(bb)
  .resy_backbone_cache[[key]] <- bb
  bb
}

# The backbone `bb` with a memo of the session holding the lookups computed
# beforehand by .resy_backbone_prepare(); the others are computed when needed.
.resy_backbone_memo <- function(bb) {
  bb$memo <- new.env(parent = emptyenv())
  for (k in c("keys", "expert")) {
    if (!is.null(bb[[k]])) assign(k, bb[[k]], envir = bb$memo)
    bb[[k]] <- NULL
  }
  bb
}

# Folder of the backbones that ship with RESY, one file per backbone and
# version (`<name>_<version>.csv.xz`).
.resy_backbone_shipped_dir <- function() {
  dir <- system.file("extdata", "backbone", package = "RESY")
  if (nzchar(dir)) normalizePath(dir, winslash = "/") else ""
}

# Folder of the backbones downloaded with resy_download_backbone().
.resy_backbone_user_dir <- function() {
  file.path(tools::R_user_dir("RESY", "data"), "backbone")
}

# The file of backbone `name` to read when no source is given: the declared
# `version` before any other, a downloaded backbone before the one that ships
# with RESY. Another version than the declared one is used with a
# message; none at all is an error that says how to get one.
.resy_backbone_locate <- function(name, version = NULL) {
  pattern <- paste0("^", name, "_(.+)\\.(sqlite|csv\\.xz)$")
  files <- c(list.files(.resy_backbone_user_dir(), pattern = pattern, full.names = TRUE),
             list.files(.resy_backbone_shipped_dir(), pattern = pattern, full.names = TRUE))
  if (!length(files))
    stop("Backbone '", name, "' is not available. Download it with ",
         "resy_download_backbone(\"", name, "\") or set ",
         "options(resy.backbone = <path to its SQLite or CSV file>).", call. = FALSE)
  have <- sub(pattern, "\\1", basename(files))
  want <- version %||% NA_character_
  if (!is.na(want) && want %in% have) return(files[match(want, have)])
  pick <- files[order(have, decreasing = TRUE)][1L]
  if (!is.na(want))
    message("The expert system declares ", name, " ", want, "; using ", name, " ",
            sub(pattern, "\\1", basename(pick)), ".")
  pick
}

#' Download a taxonomic backbone
#'
#' @description
#' `r lifecycle::badge("experimental")`
#' Downloads the whole of a taxonomic backbone (for EUNIS: EuroSL) into RESY's
#' data folder, where [resy_classify()] and [resy_backbone()] find it. RESY
#' ships the release of EuroSL its expert systems declare; use this to work
#' with a newer release.
#'
#' @param name Name of the backbone, e.g. `"EuroSL"`.
#' @param url Where to download it from; by default the published file of the
#'   backbone.
#' @return The path of the downloaded file, invisibly.
#' @examples
#' \dontrun{
#' resy_download_backbone("EuroSL")
#' }
#' @seealso [resy_backbone()]
#' @export
resy_download_backbone <- function(name = "EuroSL", url = .resy_backbone_sources[[name]]) {
  if (is.null(url)) stop("No download address known for backbone '", name, "'.", call. = FALSE)
  if (!requireNamespace("RSQLite", quietly = TRUE))
    stop("Reading a backbone from SQLite needs the RSQLite package.", call. = FALSE)
  tmp <- tempfile(fileext = if (grepl("\\.gz$", url)) ".sqlite.gz" else ".sqlite")
  on.exit(unlink(tmp))
  utils::download.file(url, tmp, mode = "wb", quiet = TRUE)
  db <- tmp
  if (grepl("\\.gz$", tmp)) {
    db <- sub("\\.gz$", "", tmp)
    on.exit(unlink(db), add = TRUE)
    inp <- gzfile(tmp, "rb")
    out <- file(db, "wb")
    while (length(chunk <- readBin(inp, "raw", 1e7))) writeBin(chunk, out)
    close(inp); close(out)
  }
  version <- attr(.resy_backbone_standardise(.resy_backbone_read(name, db)), "version")
  dir <- .resy_backbone_user_dir()
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  dest <- file.path(dir, paste0(name, "_", if (is.na(version)) "unknown" else version, ".sqlite"))
  file.copy(db, dest, overwrite = TRUE)
  message("Saved ", name, if (!is.na(version)) paste0(" ", version), " to ", dest)
  invisible(dest)
}

# The reference list `name` from `source`: a data frame, an SQLite file with a
# table `name`, or a (compressed) CSV file.
.resy_backbone_read <- function(name, source) {
  if (is.data.frame(source)) return(source)
  if (!file.exists(source)) stop("Backbone file not found: ", source, call. = FALSE)
  if (grepl("\\.csv(\\.(gz|xz|bz2))?$", source, ignore.case = TRUE)) {
    return(utils::read.csv(source, colClasses = "character", na.strings = "",
                           encoding = "UTF-8"))
  }
  if (!requireNamespace("RSQLite", quietly = TRUE))
    stop("Reading a backbone from SQLite needs the RSQLite package.", call. = FALSE)
  con <- DBI::dbConnect(RSQLite::SQLite(), source)
  on.exit(DBI::dbDisconnect(con))
  DBI::dbReadTable(con, name)
}

# A reference list in the columns RESY reads, with its version. Lists in the
# EuroSL layout (`status`, `TaxonRank`, `parentTaxonID`) and lists already
# standardised by vegdata (`SYNONYM`, `taxonRank`, `parentTaxonConceptID`) are
# both read. The version comes from `EditStatus` ("version 2026-11-24").
.resy_backbone_standardise <- function(sp) {
  sp <- data.table::as.data.table(sp)
  if (!"SYNONYM" %in% names(sp)) {
    if (!"status" %in% names(sp))
      stop("A backbone needs a column `status` (Accepted/Synonym) or `SYNONYM`.", call. = FALSE)
    sp[, SYNONYM := status %in% "Synonym"]
  }
  sp[, SYNONYM := as.logical(SYNONYM)]
  if (!"taxonRank" %in% names(sp)) sp[, taxonRank := TaxonRank]
  if (!"parentTaxonConceptID" %in% names(sp))
    sp[, parentTaxonConceptID := data.table::fifelse(SYNONYM, NA_character_, as.character(parentTaxonID))]
  need <- c("TaxonUsageID", "TaxonName", "TaxonConceptID")
  if (length(miss <- setdiff(need, names(sp))))
    stop("A backbone needs the column(s) ", paste(miss, collapse = ", "), ".", call. = FALSE)
  edit <- if ("EditStatus" %in% names(sp)) sp$EditStatus else character()
  version <- utils::head(sub("^version ", "", edit[grepl("^version ", edit)]), 1L)
  data.table::setattr(sp, "version", if (length(version)) version else NA_character_)
  sp
}

# The lookups of a standardised reference list `sp`. Only the columns RESY
# reads are kept.
.resy_backbone_from <- function(sp, version = attr(sp, "version")) {
  sp <- sp[, c("TaxonUsageID", "TaxonName", "TaxonConceptID", "SYNONYM", "taxonRank",
               "parentTaxonConceptID"), with = FALSE]
  # IDs are looked up by name: numeric IDs (GermanSL) would index by position
  ids <- c("TaxonUsageID", "TaxonConceptID", "parentTaxonConceptID")
  sp[, (ids) := lapply(.SD, as.character), .SDcols = ids]
  acc <- sp[!sp$SYNONYM %in% TRUE]
  list(
    list       = sp,
    concept_of = stats::setNames(sp$TaxonConceptID, sp$TaxonUsageID),
    parent     = stats::setNames(acc$parentTaxonConceptID, acc$TaxonConceptID),
    name_of    = stats::setNames(acc$TaxonName, acc$TaxonConceptID),
    rank_of    = stats::setNames(acc$taxonRank, acc$TaxonConceptID),
    version    = version %||% NA_character_
  )
}

# Resolve `names` to backbone concepts, keeping the concept: one row per
# distinct name with the matched usage, its accepted concept (`concept`, NA
# when not matched), the accepted name, the match type and the reason a name is
# not matched (`issue`: "uncertain_determination", "concept_unclear",
# "misapplied_name", "spelling_unclear", "not_found"; `near`: for
# "spelling_unclear", the backbone name the name is close to). Each name is
# matched once per backbone and session; classifying data in parts reuses the
# matches.
.resy_backbone_match <- function(names, bb) {
  u <- unique(as.character(names[!is.na(names) & nzchar(trimws(names))]))
  memo <- bb$memo %||% new.env(parent = emptyenv())
  done <- memo$match
  new <- if (is.null(done)) u else u[is.na(fastmatch::fmatch(u, done$name))]
  if (length(new)) {
    # an aff. name is matched without aff., then moved to the taxon above
    aff <- grepl(.resy_aff_re, new, ignore.case = TRUE)
    base <- new
    base[aff] <- trimws(gsub("\\s+", " ", gsub(.resy_aff_re, " ", new[aff], ignore.case = TRUE)))
    ub <- unique(base)
    m <- .resy_match_names(ub, bb)
    m <- m[fastmatch::fmatch(base, ub)]
    m$name <- new
    concept <- unname(bb$concept_of[m$usage])
    concept[aff] <- unname(bb$parent[concept[aff]])
    m$match[aff & !is.na(concept)] <- "aff.: taxon above"
    rank <- unname(bb$rank_of[concept])
    issue <- data.table::fcase(
      grepl(.resy_uncertain_re, m$name, ignore.case = TRUE), "uncertain_determination",
      m$match %in% "misapplied name", "misapplied_name",
      is.na(m$usage) & !is.na(m$near), "spelling_unclear",
      m$match %in% "aggregate as species", "concept_unclear",
      !is.na(concept) & grepl(.resy_broad_re, m$name) & !.resy_rank_is(rank, "broad"),
      "concept_unclear",
      grepl(.resy_strict_re, m$name), "concept_unclear",
      is.na(concept), "not_found",
      default = NA_character_)
    concept[!is.na(issue)] <- NA_character_
    done <- data.table::rbindlist(list(done, data.table::data.table(
      name = m$name, usage = m$usage, concept = concept,
      accepted = unname(bb$name_of[concept]), match = m$match, issue = issue,
      near = m$near)), fill = TRUE)
    memo$match <- done
  }
  done[fastmatch::fmatch(u, done$name)]
}

# Whether names are matched with vegdata (2.0.0 or later): when it is
# installed, unless options(resy.backbone_match = "light") asks for RESY's own
# matching.
.resy_backbone_vegdata <- function() {
  !identical(getOption("resy.backbone_match"), "light") &&
    requireNamespace("vegdata", quietly = TRUE) &&
    utils::packageVersion("vegdata") >= "2.0.0"
}

# Matching of names against a backbone: with vegdata when it is installed
# (.resy_match_vegdata()), otherwise RESY's own matching without spelling
# correction (.resy_match_light()). Planted taxa ("(cult.)") are never matched.
# Columns name, usage, match and near (for a name that is not matched, the
# backbone names it is close to in spelling).
.resy_match_names <- function(names, bb) {
  m <- if (.resy_backbone_vegdata()) .resy_match_vegdata(names, bb) else .resy_match_light(names, bb)
  cult <- grepl(.resy_cultivated_re, names)
  m$usage[cult] <- NA_character_
  m$match[cult] <- "none"
  m$near[cult] <- NA_character_
  m
}

# Matching with vegdata::taxname.match(): columns name, usage, match and near.
.resy_match_vegdata <- function(names, bb) {
  m <- data.table::as.data.table(suppressMessages(suppressWarnings(
    vegdata::taxname.match(names, refl = bb$list, steps = .resy_backbone_steps, max.dist = 1,
                           keep.concept = TRUE, check.file = NULL))))
  m <- unique(m, by = "Name")
  m <- m[fastmatch::fmatch(names, m$Name)]
  usage <- m$TaxonUsageID
  match <- m$match
  near <- if ("near" %in% names(m)) m$near else rep(NA_character_, length(names))
  # a simplified name counts only with an epithet and its genus as written
  simp <- which(match %in% "simplify")
  if (length(simp)) {
    epithet <- grepl("^\\S+ +\\S", sub("^(\u00d7\\s*|x )", "", trimws(m$CleanName[simp])))
    same_genus <- .resy_genus(m$CleanName[simp]) == .resy_genus(m$TaxonName[simp])
    k <- simp[!(epithet & same_genus)]
    near[k] <- m$TaxonName[k]
    usage[k] <- NA_character_
    match[k] <- "none"
  }
  data.table::data.table(name = names, usage = usage, match = match, near = near)
}

# RESY's own matching, without vegdata: a name as written, without its author
# citation, or a genus written as "X sp."; an aggregate (agg., aggr., s. l.,
# coll.) only as an aggregate of the backbone ("aggregate as species" when the
# backbone has the species only); misapplied names (auct.) never; names of
# several taxa written with "/" as the lowest taxon holding all of them. There
# is no correction of spelling. Columns name, usage, match, near.
.resy_match_light <- function(names, bb) {
  slash <- grepl("/", .resy_name_key(names), fixed = TRUE)
  if (any(slash)) {
    out <- rbind(.resy_match_light(names[!slash], bb), .resy_match_alternatives(names[slash], bb))
    return(out[match(names, out$name)])
  }
  keys <- .resy_backbone_keys(bb)
  look <- function(x) unname(keys[x])
  k <- .resy_name_key(names)
  usage <- look(k)
  plain <- .resy_name_key(.resy_strip_authors(k))
  open <- is.na(usage)
  usage[open] <- look(plain[open])
  broad <- grepl(.resy_broad_re, plain)
  base <- trimws(sub(paste0(.resy_broad_re, ".*$"), "", plain))
  open <- is.na(usage) & broad
  usage[open] <- look(paste(base[open], "agg."))
  as_species <- is.na(usage) & broad & !is.na(look(base))
  auct <- grepl(" auct\\.?( |$)", names)
  usage[auct | usage %in% "ambiguous"] <- NA_character_
  data.table::data.table(
    name = names, usage = usage,
    match = data.table::fcase(auct, "misapplied name", !is.na(usage) & broad, "aggregate",
                              !is.na(usage), "exact", as_species, "aggregate as species",
                              default = "none"),
    near = NA_character_)
}

# Records naming several species the recorder could not tell apart
# ("Juncus inflexus/effusus/conglomeratus", "Rumex crispus/R. obtusifolius"):
# each alternative is matched on its own, and the record stands for the lowest
# backbone taxon that holds all of them ("alternatives"), so it counts only for
# expert taxa at or above that taxon. When an alternative is not matched, the
# record is not matched either.
.resy_match_alternatives <- function(names, bb) {
  alts <- lapply(names, .resy_slash_alternatives)
  m <- .resy_match_names(unique(unlist(alts)), bb)
  ok <- m$match %in% c("exact", "aggregate")
  concept_of <- stats::setNames(ifelse(ok, unname(bb$concept_of[m$usage]), NA_character_), m$name)
  acc <- bb$list[!bb$list$SYNONYM %in% TRUE]
  usage <- vapply(alts, function(a) {
    cc <- unname(concept_of[a])
    if (length(a) < 2L || anyNA(cc)) return(NA_character_)
    common <- .resy_backbone_common_ancestor(cc, bb$parent)
    if (is.na(common)) NA_character_ else acc$TaxonUsageID[match(common, acc$TaxonConceptID)]
  }, character(1))
  data.table::data.table(name = names, usage = usage,
                         match = ifelse(is.na(usage), "none", "alternatives"), near = NA_character_)
}

# The alternatives of a record "Genus a/b/c" or "Genus a/G. b/Other c" as full
# names.
.resy_slash_alternatives <- function(x) {
  x <- gsub("\\s*/\\s*", "/", gsub("\\s+", " ", trimws(x)))
  genus <- sub(" .*", "", x)
  parts <- strsplit(sub("^\\S+ ", "", x), "/", fixed = TRUE)[[1L]]
  parts <- parts[nzchar(parts)]
  vapply(parts, function(p) {
    if (grepl("^[A-Z]\\. ", p)) paste(genus, sub("^[A-Z]\\. ", "", p))
    else if (grepl("^[A-Z]", p)) p
    else paste(genus, p)
  }, character(1), USE.NAMES = FALSE)
}

# The lowest concept that is an ancestor of (or equal to) every concept in
# `concepts`, NA when they share none.
.resy_backbone_common_ancestor <- function(concepts, parent) {
  anc <- .resy_backbone_ancestors(concepts, parent)
  per <- split(anc$ancestor, anc$concept)
  shared <- Reduce(intersect, per)
  if (!length(shared)) return(NA_character_)
  first <- anc[anc$concept == concepts[1L]]
  first$ancestor[first$ancestor %in% shared][which.min(first$depth[first$ancestor %in% shared])]
}

# Lookup key of a name: without a remark "(= ...)", single spaces, hybrids as "x ", "aggr." as "agg.",
# "ssp." as "subsp.", and "X sp." as the genus X.
.resy_name_key <- function(x) {
  x <- gsub("\\s*\\(=[^)]*\\)", "", x)
  x <- gsub("\u00d7\\s*", "x ", x)
  x <- gsub("\\s+", " ", trimws(x))
  x <- gsub(" aggr\\.?( |$)", " agg.\\1", x)
  x <- gsub(" ssp\\.", " subsp.", x)
  x <- sub(" (sp|spec|spp|species)\\.?$", "", x)
  trimws(x)
}

# A name without its author citation: the genus, then the lower-case words
# (epithets, rank markers, agg., s. l.) apart from the particles of authors.
.resy_strip_authors <- function(x) {
  particles <- c("ex", "et", "in", "de", "du", "van", "von", "der", "den", "la", "le", "&")
  # nomenclatural remarks: ", nom. illeg.", "nom. inval.", ...
  x <- sub(",? nom\\. .*$", "", x)
  vapply(strsplit(x, " ", fixed = TRUE), function(tok) {
    if (length(tok) < 2L) return(paste(tok, collapse = " "))
    rest <- tok[-1L]
    keep <- (grepl("^[a-z\u00e0-\u00ff-]", rest) & !rest %in% particles &
      !grepl("^d'", rest)) | rest == "(group)"
    paste(c(tok[1L], rest[keep]), collapse = " ")
  }, character(1))
}

# Lookup keys of the backbone's names (misapplied names left out): the usage
# a key stands for, or "ambiguous" when it names several concepts.
.resy_backbone_keys <- function(bb) {
  memo <- bb$memo %||% new.env(parent = emptyenv())
  if (!is.null(memo$keys)) return(memo$keys)
  sp <- bb$list
  ok <- !grepl(" auct\\.?( |$)", sp$TaxonName)
  key <- .resy_name_key(sp$TaxonName[ok])
  usage <- sp$TaxonUsageID[ok]
  concept <- sp$TaxonConceptID[ok]
  # accepted names first, so a key keeps the usage of its accepted name
  o <- order(sp$SYNONYM[ok] %in% TRUE)
  key <- key[o]; usage <- usage[o]; concept <- concept[o]
  n_concepts <- tapply(concept, key, function(x) length(unique(x)))
  first <- !duplicated(key)
  keys <- stats::setNames(usage[first], key[first])
  keys[names(n_concepts)[n_concepts > 1L]] <- "ambiguous"
  memo$keys <- keys
  keys
}

# A backbone ready to be saved as RDS for the pages (the RESY App), with the
# lookup keys of the matching and the resolved names of
# the expert systems `experts` (parsed) computed beforehand.
.resy_backbone_prepare <- function(bb, experts = list()) {
  bb$memo <- bb$memo %||% new.env(parent = emptyenv())
  bb$keys <- .resy_backbone_keys(bb)
  for (p in experts) .resy_backbone_expert(p, bb)
  bb$expert <- bb$memo$expert
  bb$memo <- NULL
  bb
}

# Ancestors of each concept in `concepts`, the concept itself included at
# depth 0: a table with columns `concept`, `ancestor` and `depth`.
.resy_backbone_ancestors <- function(concepts, parent) {
  concepts <- unique(concepts[!is.na(concepts)])
  out <- list()
  cur <- concepts
  depth <- 0L
  while (length(cur) && any(!is.na(cur)) && depth < 100L) {
    keep <- !is.na(cur)
    out[[length(out) + 1L]] <- data.table::data.table(
      concept = concepts[keep], ancestor = cur[keep], depth = depth)
    concepts <- concepts[keep]
    cur <- unname(parent[cur[keep]])
    depth <- depth + 1L
  }
  if (!length(out))
    return(data.table::data.table(concept = character(), ancestor = character(),
                                  depth = integer()))
  data.table::rbindlist(out)
}

# Species an expert system names, resolved against its backbone: for each name
# the concept and the expert names below it in the backbone tree (`sets`), and
# the expert name a plot taxon at or below each referenced concept counts as.
.resy_backbone_expert <- function(parsed, bb) {
  ref <- .resy_expert_used(parsed)
  # resolved once per backbone and set of names, so that data classified in
  # parts resolves the expert system once
  memo <- bb$memo %||% new.env(parent = emptyenv())
  key <- rlang::hash(ref)
  if (!is.null(memo$expert[[key]])) return(memo$expert[[key]])
  out <- .resy_backbone_expert_resolve(ref, bb)
  if (is.null(memo$expert)) memo$expert <- list()
  memo$expert[[key]] <- out
  out
}

# An expert aggregate the backbone lacks ("X agg." where the backbone has only
# the species X) is anchored at the species: whatever else the aggregate
# includes, the species and the taxa below it belong to it, so their records
# count for it. Returns the anchor concept per name, NA for other names.
.resy_backbone_anchor <- function(ref, m, bb) {
  broad <- !is.na(m$issue) & m$issue == "concept_unclear" & grepl(.resy_broad_re, ref)
  out <- rep(NA_character_, length(ref))
  if (!any(broad)) return(out)
  base <- trimws(sub(.resy_broad_re, " ", ref[broad]))
  mb <- .resy_backbone_match(base, bb)
  mb <- mb[match(base, mb$name)]
  out[broad] <- ifelse(is.na(mb$issue), mb$concept, NA_character_)
  out
}

.resy_backbone_expert_resolve <- function(ref, bb) {
  m <- .resy_backbone_match(ref, bb)
  m <- m[match(ref, m$name)]
  rc <- m$concept
  anchor <- .resy_backbone_anchor(ref, m, bb)
  anchored <- is.na(rc) & !is.na(anchor)
  rc[anchored] <- anchor[anchored]
  # one expert name stands for each concept; further names of the same concept
  # are evaluated as that one. A name of the concept itself goes before an
  # aggregate anchored at it.
  first <- order(anchored)
  ok <- first[!is.na(rc[first])]
  rep_of <- tapply(ref[ok], factor(rc[ok], levels = unique(rc[ok])), `[`, 1L)
  rep_of <- stats::setNames(as.character(rep_of), names(rep_of))
  anc <- .resy_backbone_ancestors(rc, bb$parent)
  anc <- anc[anc$ancestor %in% names(rep_of)]
  below <- split(unname(rep_of[anc$concept]), anc$ancestor)
  sets <- lapply(seq_along(ref), function(i)
    unique(c(ref[i], if (!is.na(rc[i])) below[[rc[i]]])))
  names(sets) <- ref
  # concepts whose expert name is an anchored aggregate: the aggregate has no
  # ID of its own in the backbone
  anchored_concepts <- names(rep_of)[rep_of %in% ref[anchored]]
  list(names = ref, match = m, concept = rc, rep_of = rep_of, sets = sets,
       anchored = anchored_concepts)
}

# Plot taxon names against the backbone and the expert taxa: one row per
# distinct name with the backbone concept it is matched to (`backbone_concept`,
# the accepted name of the concept), the expert taxon concept it counts for
# (`TaxonConcept`, with its backbone `TaxonConceptID`; NA when it counts for
# none) and, for names that do not count,
# how important that may be.
.resy_backbone_plot_taxa <- function(taxa, ex, bb) {
  taxa <- unique(as.character(taxa[!is.na(taxa)]))
  m <- .resy_backbone_match(taxa, bb)
  m <- m[match(taxa, m$name)]
  m$name <- taxa
  anc <- .resy_backbone_ancestors(m$concept, bb$parent)
  hit <- anc[anc$ancestor %in% names(ex$rep_of)]
  data.table::setorderv(hit, c("concept", "depth"))
  hit <- hit[!duplicated(hit$concept)]
  concept_id <- hit$ancestor[match(m$concept, hit$concept)]
  counts_as <- unname(ex$rep_of[concept_id])
  concept_id[concept_id %in% ex$anchored] <- NA_character_
  # a name the expert system uses literally, but the backbone lacks
  literal <- is.na(counts_as) & taxa %in% ex$names
  counts_as[literal] <- taxa[literal]

  # resolved taxa above an expert taxon (e.g. "Festuca ovina agg." for an
  # expert "Festuca ovina")
  ref_anc <- .resy_backbone_ancestors(ex$concept, bb$parent)
  above <- ref_anc[ref_anc$depth > 0L]
  above_of <- tapply(unname(ex$rep_of[above$concept]), above$ancestor,
                     function(x) paste(utils::head(unique(x), 3L), collapse = ", "))
  is_above <- is.na(counts_as) & !is.na(m$concept) & m$concept %in% names(above_of)
  coarse <- .resy_rank_is(unname(bb$rank_of[m$concept]), "coarse")

  # expert names without a backbone concept, by genus and epithet: plot taxa of
  # the same species cannot count for them
  stem <- function(x) sub("^(\\S+ \\S+).*$", "\\1", x)
  unresolved <- ex$names[is.na(ex$concept)]
  unresolved_of <- tapply(unresolved, stem(unresolved), paste, collapse = ", ")
  same_stem <- unname(unresolved_of[stem(taxa)])
  same_stem[is.na(same_stem)] <- unname(unresolved_of[stem(m$accepted[is.na(same_stem)])])

  ref_genera <- unique(sub(" .*", "", ex$names))
  genus <- sub(" .*", "", sub("^(cf\\.?|aff\\.)\\s+", "", taxa, ignore.case = TRUE))
  relevant_genus <- genus %in% ref_genera

  status <- data.table::fcase(
    !is.na(counts_as), "matched",
    !is.na(m$issue), m$issue,
    is_above & !coarse, "broader_than_expert_taxon",
    is_above, "coarse_rank",
    !is.na(same_stem), "expert_taxon_not_in_backbone",
    default = "not_used")
  importance <- data.table::fcase(
    status %in% c("matched", "not_used"), NA_character_,
    status == "uncertain_determination", "unimportant",
    status == "broader_than_expert_taxon", "important",
    status == "expert_taxon_not_in_backbone", "important",
    status == "coarse_rank", "unimportant",
    relevant_genus, "important",
    default = "unimportant")
  reason <- data.table::fcase(
    status == "uncertain_determination", "cf./? record: ignored",
    status == "broader_than_expert_taxon",
    paste0("broader than expert taxon ", above_of[m$concept], ": not counted"),
    status == "coarse_rank", "genus or higher rank: not counted",
    status == "expert_taxon_not_in_backbone",
    paste0("expert taxon ", same_stem, " has no backbone concept: not counted"),
    status == "concept_unclear", "rank is clear, but not the extent of the taxon (s. l./agg./s. str.)",
    status == "misapplied_name", "misapplied name (auct.): no concept",
    status == "spelling_unclear",
    paste0("close to ", m$near, ", but not a typo of it: check the name"),
    status == "not_found" & relevant_genus, "not in the backbone; genus used by the expert system",
    status == "not_found", "not in the backbone; genus not used by the expert system",
    default = NA_character_)
  data.frame(
    scientificName = taxa,
    TaxonConcept   = counts_as,
    TaxonConceptID = concept_id,
    matched        = status %in% c("matched", "not_used"),
    backbone_concept = m$accepted,
    match          = m$match,
    status         = status,
    importance     = importance,
    reason         = reason,
    stringsAsFactors = FALSE
  )
}

# Classification input for an expert system with a backbone: the expert taxon
# concept each plot record counts for in `obs$TaxonConcept` and its backbone ID
# in `obs$TaxonConceptID` (NA when none; the
# name as recorded stays in `obs$TaxonName`), and the expert system with each species
# group and species condition widened to the expert taxa below it in the
# backbone tree. Returns `obs`, `parsed` and the plot taxon table (`taxa`).
.resy_backbone_apply <- function(obs, parsed, source = getOption("resy.backbone")) {
  bb <- .resy_backbone_get(parsed$backbone$name, source, parsed$backbone$version)
  ex <- .resy_backbone_expert(parsed, bb)
  taxa <- .resy_backbone_plot_taxa(obs$TaxonName, ex, bb)
  i <- fastmatch::fmatch(obs$TaxonName, taxa$scientificName)
  obs$TaxonConcept <- taxa$TaxonConcept[i]
  obs$TaxonConceptID <- taxa$TaxonConceptID[i]

  is_header <- startsWith(names(parsed$groups), "$$")
  parsed$groups[!is_header] <- lapply(parsed$groups[!is_header], function(g)
    unique(c(g, unlist(ex$sets[intersect(trimws(g), names(ex$sets))], use.names = FALSE))))
  parsed$species_sets <- ex$sets
  list(obs = obs, parsed = parsed, taxa = taxa, version = bb$version)
}

# The plot taxon table as a resy_taxa object.
.resy_backbone_taxa_table <- function(taxa, input_col, backbone) {
  .resy_taxa(
    taxa, input_col = input_col, name_col = "scientificName",
    columns = c(
      scientificName = "Name as submitted",
      TaxonConcept   = "Expert taxon concept it counts for; NA if none",
      TaxonConceptID = "Backbone ID of that concept; NA if none or not in the backbone",
      backbone_concept = "Accepted name of the backbone concept matched; NA if none",
      matched        = "FALSE if the name could not be matched in a usable way",
      status         = "matched, not_used (not in the expert system) or why not matched",
      importance     = "For names not matched: potentially important or probably unimportant"
    ),
    reference = sprintf("matched against the taxonomic backbone %s%s", backbone$name,
                        if (!is.na(backbone$version %||% NA)) paste0(" ", backbone$version) else "")
  )
}

# One-line account of the plot taxa that do not count for any expert taxon.
.resy_backbone_message <- function(taxa) {
  imp <- taxa$importance
  n_imp <- sum(imp %in% "important")
  n_un <- sum(imp %in% "unimportant")
  if (!n_imp && !n_un) return(invisible())
  message(sprintf(paste0(
    "%d plot taxon name(s) not matched to the backbone in a way the expert ",
    "system can use: %d potentially important, %d probably unimportant. ",
    "See `taxon_resolution` of the result or resy_check_taxonomy()."), n_imp + n_un, n_imp, n_un))
}
