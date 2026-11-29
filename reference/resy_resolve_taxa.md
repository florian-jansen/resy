# Resolve plot species names to canonical ESy names

Maps a column of plot species names to the canonical ESy names used by
the expert system, so the result can be classified with
[`resy_classify`](https://florian-jansen.github.io/resy/reference/resy_classify.md)
without hand-harmonising names. A name already equal to a canonical ESy
name resolves to itself (`"exact"`); otherwise it is looked up in the
synonym table (`"synonym"`). A name that matches neither as given is
tried again with its author citation removed by
[`resy_clean_names`](https://florian-jansen.github.io/resy/reference/resy_clean_names.md)
(`"cleaned_exact"`, `"cleaned_synonym"`); the cleaned form is used only
for matching, so a name is never altered when it already matches.

## Usage

``` r
resy_resolve_taxa(
  obs,
  species_col = NULL,
  synonyms = NULL,
  canonical = NULL,
  expert = NULL,
  fuzzy = TRUE,
  context = FALSE
)
```

## Arguments

- obs:

  A data frame (or `data.table`) of plot observations.

- species_col:

  Name of the column in `obs` holding the species name. If `NULL`
  (default), uses `TaxonName`, then Darwin Core `scientificName`.

- synonyms:

  `NULL` (default) uses the shipped synonym layer anchored on `expert`
  (see
  [`resy_read_synonyms`](https://florian-jansen.github.io/resy/reference/resy_read_synonyms.md));
  pass a path or data frame to override it.

- canonical:

  `NULL` (default) uses every species name in `expert` for the
  exact-match step, so a name the expert system already uses is left
  untouched; pass a path, a data frame, or a character vector of names
  to override it.

- expert:

  An expert system read with
  [`resy_load_expert`](https://florian-jansen.github.io/resy/reference/resy_load_expert.md),
  whose species names the plot names are resolved to. `NULL` (default)
  uses the newest EUNIS release. Not read when both `synonyms` and
  `canonical` are given.

- fuzzy:

  Logical; `TRUE` (default) matches names that match nothing exactly by
  their spelling, as described above.

- context:

  Logical; `TRUE` lets the fuzzy step use the other records of `obs`,
  which then needs a plot column (`PlotObservationID`, `PlotID` or
  `eventID`). `FALSE` (default) uses the spelling alone.

## Value

A `resy_taxa` data frame: `obs` with appended columns `canonical` (the
resolved ESy name, `NA` when unresolved), `taxon_confidence` (`"exact"`,
`"synonym"`, `"cleaned_exact"`, `"cleaned_synonym"`, `"fuzzy"`, or
`"unresolved"`) and `matched` (`TRUE` unless unresolved). With
`fuzzy = TRUE` also `fuzzy_p`, the probability of the closest reference
name for each name the fuzzy step compared, and `possible`, that name
when its probability stays below 0.9.

## Details

A name that still matches nothing is compared in spelling with the
reference names (`fuzzy = TRUE`). Its candidates are reference names in
genera at most two letters away whose epithets differ in a few letters,
a Latin gender ending, a Greek or Latin spelling variant (*ae*/*e*,
*y*/*i*, *-ii*/*-i*, doubled letters) or only in the infraspecific rank
word. A model fitted on misspelled names of the European Vegetation
Archive gives each candidate a probability, together with the
possibility that the intended taxon is none of them; the closest name is
accepted (`"fuzzy"`) when its probability is at least 0.9, and is
otherwise reported in `possible`. Candidates the expert system evaluates
as the same name count as one, so a name close to two different taxa
stays unresolved. A name that matches nothing at all is left `NA` and
flagged `"unresolved"`.

With `context = TRUE` the fuzzy step also uses the rest of `obs`: how
often each candidate occurs among the names that resolved without it,
and how well it fits the other species of the plots where the name
occurs. On misspelled names from the European Vegetation Archive this
added 3\\ correct matches and cut the wrong ones by a third.

The synonym table pools synonymy from six backbones (Euro+Med, WFO,
GBIF, COL, ITIS, NCBI), so plot data named under any of them resolves
without the caller needing to say which backbone the names came from.

The result is a `resy_taxa` data frame, the same class
[`resy_check_taxonomy`](https://florian-jansen.github.io/resy/reference/resy_check_taxonomy.md)
returns. Printing it shows what each column holds and how many distinct
names resolved; [`summary()`](https://rdrr.io/r/base/summary.html)
returns the counts per name and per record, the records by match type,
and the names that stayed unresolved.

## See also

[`resy_read_synonyms`](https://florian-jansen.github.io/resy/reference/resy_read_synonyms.md),
[`resy_check_taxonomy`](https://florian-jansen.github.io/resy/reference/resy_check_taxonomy.md),
[`resy_classify`](https://florian-jansen.github.io/resy/reference/resy_classify.md)

## Examples

``` r
obs <- data.frame(
  PlotObservationID = c("p1", "p2"),
  TaxonName = c("Quercus robur", "Poa annua")
)

resolved <- resy_resolve_taxa(obs, species_col = "TaxonName")
resolved[, c("PlotObservationID", "TaxonName", "canonical", "taxon_confidence", "matched")]
#> <resy_taxa> 2 name(s) from column `TaxonName` resolved against 122535 reference names
#>   TaxonName         name as submitted
#>   canonical         resolved canonical name; NA when unresolved
#>   taxon_confidence  exact, synonym, cleaned_exact, cleaned_synonym, fuzzy or unresolved
#>   matched           TRUE if the name resolved
#>   (1 other column(s) not shown: PlotObservationID)
#> 2 matched (100.0%), 0 unmatched
#> 
#>       TaxonName     canonical taxon_confidence matched
#> 1 Quercus robur Quercus robur            exact    TRUE
#> 2     Poa annua     Poa annua            exact    TRUE
```
