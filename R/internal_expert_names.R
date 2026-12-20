# Species names an expert system uses.

# Species named in groups and membership conditions.
# Values of header groups ($$C, $$N) are not species names.
.resy_expert_used <- function(parsed) {
  norm <- function(x) gsub("\\s+", " ", trimws(x))
  is_header <- startsWith(as.character(names(parsed$groups)), "$$")
  header_values <- norm(unlist(parsed$groups[is_header], use.names = FALSE))
  group_members <- norm(unlist(parsed$groups[!is_header], use.names = FALSE))

  cond <- trimws(parsed$conditions)
  cond <- trimws(sub("^NON ", "", cond))
  cond <- cond[!startsWith(cond, "$")]
  # values compared with EQ are header categories (countries, coast types)
  eq <- grep("\\sEQ\\s", parsed$membership.expressions, value = TRUE)
  cond <- setdiff(cond, trimws(sub("^.*\\sEQ\\s+", "", eq)))
  sides <- trimws(unlist(strsplit(cond, "EXCEPT", fixed = TRUE), use.names = FALSE))
  tok <- norm(.resy_membership_parts(sides[nzchar(sides)]))
  tok <- tok[!startsWith(tok, "#") & !startsWith(tok, "$") &
               is.na(match(tok, parsed$groups.names))]

  used <- setdiff(unique(c(group_members, tok)), header_values)
  used[!is.na(used) & nzchar(used)]
}

# Species names an expert system uses. `vocab` holds every name it knows: the
# aggregate names of Section 1 with their members, the members of the species
# groups of Section 2, and the species named directly in membership conditions.
# `targets` holds the names the classifier evaluates as themselves: the
# aggregate names, and the group or condition names that no aggregate absorbs.
.resy_expert_names <- function(parsed, mapping = TRUE) {
  agg_names <- gsub("\\s+", " ", trimws(names(parsed$aggs)))
  agg_members <- gsub("\\s+", " ", trimws(unlist(parsed$aggs, use.names = FALSE)))
  used <- .resy_expert_used(parsed)
  targets <- unique(c(agg_names, setdiff(used, agg_members)))
  if (!mapping) return(list(targets = targets))
  vocab <- unique(c(agg_names, agg_members, used))

  # The name each vocabulary name is evaluated as: a target as itself, an
  # aggregate member as its aggregate. A member of several aggregates keeps its
  # own name.
  agg_of <- rep(agg_names, lengths(parsed$aggs))
  first <- !duplicated(paste(agg_members, agg_of, sep = "\r"))
  in_several <- unique(agg_members[first][duplicated(agg_members[first])])
  evaluated_as <- vocab
  is_member <- !vocab %in% targets & vocab %in% agg_members & !vocab %in% in_several
  evaluated_as[is_member] <- agg_of[match(vocab[is_member], agg_members)]
  names(evaluated_as) <- vocab
  list(targets = targets, vocab = vocab, evaluated_as = evaluated_as)
}
