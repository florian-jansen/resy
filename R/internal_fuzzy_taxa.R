# Spelling-tolerant matching for plot species names that match no reference
# name exactly, as a synonym or after removing authors. Each such name gets
# candidate reference names: names in genera at most 2 edits away whose
# epithets are close in spelling. A conditional logit over the candidates and
# one "outside" option (the intended taxon is not among the reference names)
# gives the probability of each; the best candidate is accepted when its
# probability reaches the threshold. Candidates of one taxon compete as one
# option, so a name close to several taxa stays unresolved.

# Infraspecific rank words. They are compared apart from the epithets, so
# "Festuca rubra commutata" and "F. rubra var. commutata" are compared with
# "F. rubra subsp. commutata".
.RESY_FUZZY_RANKS <- c("subsp.", "var.", "f.", "forma", "subvar.", "convar.", "s.",
                       "nothosubsp.", "nothovar.")

# Coefficients of the conditional logit, fitted on 10,354 names of the European
# Vegetation Archive that the exact, synonym and cleaned steps leave unresolved
# against the EUNIS expert system, each with the name EVA's taxonomic editors
# linked it to. `spelling` uses the spelling terms only; `context` adds the
# share of the user's plots in which each candidate occurs among the resolved
# records and how well it fits the other species in the plots where the name
# occurs.
.RESY_FUZZY_BETA <- list(
  spelling = c(outside = -5.5470, d_genus = -1.2457, d_phon = -0.1325, d_orth = -0.7151,
               d_gend = -0.4535, init_diff = -1.6657, rel_phon = -10.5059, syn = -1.0592,
               exact_phon = -0.3650, rel_max = -1.1150, rank_diff = -0.8677, d_hyb = -4.8279,
               case_read = 7.1791, auto_read = -0.8996),
  context = c(outside = -7.8940, d_genus = -1.1194, d_phon = -0.1718, d_orth = -0.6127,
              d_gend = -0.1988, init_diff = -1.4979, rel_phon = -10.9340, syn = -0.9771,
              exact_phon = -0.2344, rel_max = 0.5480, rank_diff = -0.8149, d_hyb = -3.9184,
              case_read = 5.3108, auto_read = -0.3685, prior_own = 0.5173, unseen_own = 1.1650,
              cooc_own = 0.6140)
)

# Spelling forms of names: genus, shape (epithet slots and the words that change
# a name's extent, such as agg. or a hybrid formula's x), infraspecific rank
# words, hybrid signs before an epithet, and three forms of the epithets: raw
# (lower case, no hyphens), gender (-ii as -i, Latin gender endings and their
# Greek forms -os/-on unified) and phonetic (gender form with ae/oe as e, y as
# i, ph as f, th as t, rh as r, k as c and doubled letters single).
.resy_fuzzy_forms <- function(x) {
  x <- gsub(paste0(intToUtf8(215L), "\\s*"), "x ", x)
  x <- gsub("[()*]", "", x)
  x <- gsub("\\s+", " ", trimws(x))
  x <- gsub(" aggr\\.?( |$)", " agg.\\1", x)
  x <- gsub(" ssp\\.", " subsp.", x)
  x <- sub(" (sp|spec|spp|species)\\.?$", "", x)
  genus <- sub("^((?:[xX] )?\\S+).*", "\\1", x, perl = TRUE)
  tail <- tolower(substring(x, nchar(genus) + 2L))
  tok <- strsplit(tail, " ", fixed = TRUE)
  id <- rep(seq_along(x), lengths(tok))
  t <- unlist(tok, use.names = FALSE)
  keep <- nzchar(t)
  id <- id[keep]
  t <- t[keep]
  n <- length(t)
  # tokens of one name are contiguous: the first and last token of each name
  first_tok <- c(TRUE, id[-1L] != id[-n])[seq_len(n)]
  last_tok <- c(id[-1L] != id[-n], TRUE)[seq_len(n)]
  is_rank <- t %in% .RESY_FUZZY_RANKS
  epi <- grepl("^[[:alpha:]-]+$", t) & grepl("[[:alpha:]]", t) & t != "x" & !is_rank
  prev_rank <- c(FALSE, is_rank[-n])[seq_len(n)] & !first_tok
  next_epi <- c(epi[-1L], FALSE)[seq_len(n)] & !last_tok
  hyb <- t == "x" & (first_tok | prev_rank)
  rank <- is_rank & next_epi
  # the kept tokens of each name joined by spaces, "" for a name with none
  join <- function(v) {
    ok <- !is.na(v)
    i <- id[ok]
    v <- v[ok]
    pos <- seq_along(i) - match(i, i) + 1L
    out <- character(length(x))
    for (k in seq_len(max(c(pos, 0L)))) {
      s <- pos == k
      out[i[s]] <- if (k == 1L) v[s] else paste(out[i[s]], v[s])
    }
    out
  }
  shape <- join(ifelse(hyb | rank, NA_character_, ifelse(epi, "*", t)))
  ranks <- join(ifelse(rank, sub("^s\\.$", "subsp.", t), NA_character_))
  n_hyb <- tabulate(id[hyb], length(x))
  # the gender and phonetic forms change letters within an epithet only, so
  # they are computed once per distinct epithet
  w <- ifelse(epi, gsub("-", "", t, fixed = TRUE), NA_character_)
  u <- unique(w[epi])
  u_gen <- gsub("ii\\b", "i", u, perl = TRUE)
  u_gen <- gsub("er(a|um)\\b", "er", u_gen, perl = TRUE)
  u_gen <- gsub("(us|um|os|on)\\b", "a", u_gen, perl = TRUE)
  u_gen <- gsub("is\\b", "e", u_gen, perl = TRUE)
  u_phon <- u_gen
  for (p in list(c("ae", "e"), c("oe", "e"), c("y", "i"), c("ph", "f"), c("th", "t"),
                 c("rh", "r"), c("k", "c")))
    u_phon <- gsub(p[1L], p[2L], u_phon, fixed = TRUE)
  u_phon <- gsub("([a-z])\\1+", "\\1", u_phon, perl = TRUE)
  at <- match(w, u)
  raw <- join(w)
  gen <- join(u_gen[at])
  phon <- join(u_phon[at])
  data.frame(genus = tolower(genus),
             shape = shape,
             ranks = ranks,
             hyb = n_hyb,
             raw = raw, gen = gen, phon = phon, first = substr(raw, 1L, 1L),
             stringsAsFactors = FALSE)
}

# A second reading of a name whose last word is capitalised and has no period,
# as in "Festuca rubra Commutata": that word read as an infraspecific epithet
# instead of an author. NA where the name has no such word.
.resy_fuzzy_case_reading <- function(input, clean) {
  k <- strsplit(gsub("\\s+", " ", trimws(input)), " ", fixed = TRUE)
  last <- vapply(k, function(t) t[length(t)], "")
  prev <- vapply(k, function(t) if (length(t) >= 3L) t[length(t) - 1L] else "", "")
  ok <- grepl("^[A-Z][a-z-]+$", last) & grepl("^[a-z-]+$", prev) &
    endsWith(clean, paste0(" ", prev))
  ifelse(ok, paste(clean, tolower(last)), NA_character_)
}

# The species reading of an autonym ("Astragalus microcephalus subsp.
# microcephalus" read as "Astragalus microcephalus"), for reference names that
# hold the species but not its autonym. NA where the name is not an autonym.
.resy_fuzzy_autonym_reading <- function(clean) {
  k <- gsub("\\s+", " ", trimws(gsub("[()]", "", clean)))
  k <- gsub(" ssp\\.", " subsp.", k)
  re <- paste0("^((?:x )?\\S+ ([a-z-]+)) (?:",
               paste(gsub(".", "\\.", .RESY_FUZZY_RANKS, fixed = TRUE), collapse = "|"),
               ") \\2$")
  ifelse(grepl(re, k, perl = TRUE), sub(re, "\\1", k, perl = TRUE), NA_character_)
}

# Levenshtein distances between every a and every b (a matrix with a row per
# a), with a swap of two neighbouring letters counted as one edit (exact for
# distances up to 2).
.resy_edit_dist <- function(a, b) {
  d <- utils::adist(a, b)
  storage.mode(d) <- "integer"
  s <- which(d == 2L & outer(nchar(a), nchar(b), "=="), arr.ind = TRUE)
  if (nrow(s)) {
    sw <- mapply(function(p, q) {
      p <- strsplit(p, "", fixed = TRUE)[[1L]]
      q <- strsplit(q, "", fixed = TRUE)[[1L]]
      i <- which(p != q)
      length(i) == 2L && diff(i) == 1L && all(p[i] == rev(q[i]))
    }, a[s[, 1L]], b[s[, 2L]])
    d[s[sw, , drop = FALSE]] <- 1L
  }
  d
}

# Candidate index of the reference names: `name` the reference name, `output`
# the name a match returns, `concept` the name the expert system evaluates it
# as, `synonym` whether the reference name is a synonym of its concept. Names
# below genus level only.
.resy_fuzzy_index <- function(name, output, concept, synonym = name != concept) {
  ok <- !is.na(name) & grepl("^\\S+ \\S+", name) & !is.na(output)
  f <- .resy_fuzzy_forms(name[ok])
  f$output <- output[ok]
  f$concept <- concept[ok]
  f$synonym <- synonym[ok] %in% TRUE
  list(forms = f, by_genus = split(seq_len(nrow(f)), f$genus), genera = unique(f$genus))
}

# Candidates of each query (q indexes `clean`): reference names of the same
# shape in the query's genus when it is one of the reference genera, otherwise
# in genera at most 2 edits away (1 for genera of up to 5 letters), whose
# phonetic epithets are at most max(2, 40%) edits away, as a whole and each on
# its own. Queries are also read with their capitalised last word as an epithet
# and, for autonyms, as the species. One row per query and concept, with the
# closest of the concept's names.
.resy_fuzzy_candidates <- function(clean, input, index) {
  reads <- data.table::data.table(q = seq_along(clean), name = clean, case_read = 0L, auto_read = 0L)
  alt <- .resy_fuzzy_case_reading(input, clean)
  aut <- .resy_fuzzy_autonym_reading(clean)
  reads <- rbind(reads,
                 data.table::data.table(q = which(!is.na(alt)), name = alt[!is.na(alt)],
                                        case_read = 1L, auto_read = 0L),
                 data.table::data.table(q = which(!is.na(aut)), name = aut[!is.na(aut)],
                                        case_read = 0L, auto_read = 1L))
  reads <- reads[grepl("^\\S+ \\S+", reads$name)]
  if (!nrow(reads)) return(NULL)
  qf <- .resy_fuzzy_forms(reads$name)
  lim_of <- function(s) pmax(2L, ceiling(0.4 * nchar(s)))
  pair <- function(a, b) vapply(seq_along(a), function(i) .resy_edit_dist(a[i], b[i])[1L], integer(1))
  # reference genera within reach of each query genus, compared once per
  # genus length with the genera at most 2 letters longer or shorter
  gq <- unique(qf$genus)
  ql <- nchar(gq)
  glen <- nchar(index$genera)
  near <- stats::setNames(vector("list", length(gq)), gq)
  # a genus written as one of the reference genera is taken as written
  own <- gq %in% index$genera
  near[own] <- lapply(gq[own], function(g) list(genus = g, d = 0L))
  for (len in unique(ql[!own])) {
    qi <- which(ql == len & !own)
    gi <- which(abs(glen - len) <= 2L)
    if (!length(gi)) next
    D <- utils::adist(gq[qi], index$genera[gi])
    lim <- if (len <= 5L) 1L else 2L
    for (a in seq_along(qi)) {
      h <- which(D[a, ] <= lim)
      near[[qi[a]]] <- list(genus = index$genera[gi[h]], d = as.integer(D[a, h]))
    }
  }
  # queries of one genus spelling and shape share their reference names, so
  # their distances are computed as one matrix (queries x reference names)
  blocks <- split(seq_len(nrow(reads)), paste(qf$genus, qf$shape, sep = "|"))
  ix <- index$forms
  out <- vector("list", length(blocks))
  for (b in seq_along(blocks)) {
    j <- blocks[[b]]
    nb <- near[[qf$genus[j[1L]]]]
    gens <- nb$genus
    if (!length(gens)) next
    rows <- unlist(index$by_genus[gens], use.names = FALSE)
    rows <- rows[ix$shape[rows] == qf$shape[j[1L]]]
    if (!length(rows) || !nzchar(qf$phon[j[1L]])) next
    d_phon <- .resy_edit_dist(qf$phon[j], ix$phon[rows])
    qw <- data.table::tstrsplit(qf$phon[j], " ", fixed = TRUE)
    rw <- data.table::tstrsplit(ix$phon[rows], " ", fixed = TRUE)
    keep <- d_phon <= lim_of(qf$phon[j])
    rel_max <- matrix(0, nrow(d_phon), ncol(d_phon))
    for (k in seq_along(qw)) {
      d_k <- .resy_edit_dist(qw[[k]], rw[[k]])
      keep <- keep & d_k <= lim_of(qw[[k]])
      rel_max <- pmax(rel_max, d_k / pmax(nchar(qw[[k]]), 1L))
    }
    hit <- which(keep, arr.ind = TRUE)
    if (!nrow(hit)) next
    qi <- j[hit[, 1L]]
    ri <- rows[hit[, 2L]]
    dp <- d_phon[hit]
    d_gen <- pair(qf$gen[qi], ix$gen[ri])
    d_raw <- pair(qf$raw[qi], ix$raw[ri])
    out[[b]] <- data.table::data.table(
      q = reads$q[qi], concept = ix$concept[ri], output = ix$output[ri],
      d_genus = nb$d[match(ix$genus[ri], nb$genus)], d_phon = dp,
      d_orth = pmax(d_gen - dp, 0L), d_gend = pmax(d_raw - d_gen, 0L),
      init_diff = as.integer(ix$first[ri] != qf$first[qi]),
      rel_phon = dp / pmax(nchar(qf$phon[qi]), 1L), syn = as.integer(ix$synonym[ri]),
      rel_max = rel_max[hit], rank_diff = as.integer(ix$ranks[ri] != qf$ranks[qi]),
      d_hyb = abs(ix$hyb[ri] - qf$hyb[qi]), case_read = reads$case_read[qi],
      auto_read = reads$auto_read[qi])
  }
  cand <- data.table::rbindlist(out)
  if (!nrow(cand)) return(NULL)
  cand[, exact_phon := as.integer(d_genus + d_phon == 0)]
  data.table::setorderv(cand, c("q", "d_genus", "d_phon", "d_orth", "d_gend", "rank_diff", "d_hyb",
                                "case_read", "auto_read", "syn"))
  cand[!duplicated(cand[, c("q", "concept")])]
}

# Context of the candidates from the user's own data: `own` holds the plots
# and concepts of the records that resolved without the fuzzy step, `qplots`
# the plots where each query occurs (q, plot). Terms per (q, concept):
#   prior_own   log of the share of the plots with the concept
#   unseen_own  the concept occurs in no plot
#   cooc_own    log P(s | concept) - log P(s), summed over the other species s
#               of each of the query's plots, divided by their number, then
#               averaged over the plots
.resy_fuzzy_context <- function(cand, own, qplots) {
  own <- unique(own)
  n_plots <- data.table::uniqueN(c(own$plot, qplots$plot))
  freq <- own[, list(f = .N), by = "concept"]
  d <- unique(cand[, c("q", "concept")])
  d[freq, f := i.f, on = "concept"]
  d[is.na(f), f := 0]
  d[, `:=`(prior_own = log((f + 0.5) / (n_plots + 1)), unseen_own = as.integer(f == 0), cooc_own = 0)]
  cq <- d[f > 0, c("q", "concept")]
  if (nrow(cq) && nrow(qplots)) {
    qp <- unique(qplots)[, k := .I]
    qps <- own[qp, on = "plot", allow.cartesian = TRUE, nomatch = NULL]
    data.table::setnames(qps, "concept", "s")
    qps <- qps[!cq, on = c("q", s = "concept")]
    qps[, ns := .N, by = "k"]
    cc <- unique(cq$concept)
    co <- own[own[concept %in% cc], on = "plot", allow.cartesian = TRUE, nomatch = NULL]
    co <- co[, list(co = .N), by = list(concept = i.concept, s = concept)]
    t4 <- cq[qps, on = "q", allow.cartesian = TRUE, nomatch = NULL]
    t4[co, co := i.co, on = c("concept", "s")]
    t4[is.na(co), co := 0]
    t4[freq, f_c := i.f, on = "concept"]
    t4[freq, f_s := i.f, on = c(s = "concept")]
    t4[, L := log((co + 1) / (f_c + 2)) - log((f_s + 1) / (n_plots + 2))]
    sc <- t4[, list(sc = sum(L) / ns[1L]), by = c("q", "concept", "k")]
    sc <- sc[, list(cooc = mean(sc)), by = c("q", "concept")]
    d[sc, cooc_own := i.cooc, on = c("q", "concept")]
  }
  d[, c("q", "concept", "prior_own", "unseen_own", "cooc_own")]
}

# Fuzzy matches of `input` (with their author-free forms `clean`) against
# `index`. With `context` (from .resy_fuzzy_context's arguments: list(own,
# qplots) with q indexing `input`) the context coefficients are used. Returns
# per input the best candidate's output name, its probability and whether it
# reaches `threshold`.
.resy_fuzzy_match <- function(input, clean, index, context = NULL, threshold = 0.9) {
  n <- length(input)
  res <- data.frame(input = input, name = NA_character_, p = NA_real_, accepted = FALSE,
                    stringsAsFactors = FALSE)
  cand <- .resy_fuzzy_candidates(clean, input, index)
  if (is.null(cand)) return(res)
  beta <- .RESY_FUZZY_BETA[[if (is.null(context)) "spelling" else "context"]]
  if (!is.null(context)) {
    cf <- .resy_fuzzy_context(cand, context$own, context$qplots)
    cand <- cf[cand, on = c("q", "concept")]
  }
  out <- data.table::data.table(q = unique(cand$q), concept = NA_character_, output = NA_character_)
  opt <- rbind(cand[, outside := 0L], out[, outside := 1L], fill = TRUE)
  feats <- names(beta)
  for (v in feats) data.table::set(opt, which(is.na(opt[[v]])), v, 0)
  opt[, u := drop(as.matrix(opt[, feats, with = FALSE]) %*% beta)]
  opt[, p := exp(u - max(u)), by = "q"]
  opt[, p := p / sum(p), by = "q"]
  best <- opt[outside == 0L][order(q, -p)][!duplicated(q)]
  res$name[best$q] <- best$output
  res$p[best$q] <- best$p
  res$accepted[best$q] <- best$p >= threshold
  res
}
