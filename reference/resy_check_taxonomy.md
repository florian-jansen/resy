# Check species names against an expert system's species list

**\[experimental\]** Validates taxon names in a plot observation table
against the species names of the loaded expert system: the aggregates of
Section 1 with the names they include, and the species that a species
group or a membership condition names. Returns a per-name table with the
taxon concept of the expert system each name counts for.

For an expert system with a taxonomic backbone (Section 1 names e.g.
EuroSL), names are matched against the backbone instead (see
[`resy_backbone()`](https://florian-jansen.github.io/resy/reference/resy_backbone.md)):
a name counts for an expert taxon if the backbone places it at or below
that taxon. Names with cf. or ? are ignored; a name with aff. is matched
to the taxon above the one it names. Names that cannot be used are
marked as potentially important (their genus is used by the expert
system, or they are broader than an expert taxon) or probably
unimportant; [`summary()`](https://rdrr.io/r/base/summary.html) lists
both.

With the vegdata package (2.0.0 or later) installed, names are matched
with
[`vegdata::taxname.match()`](https://rdrr.io/pkg/vegdata/man/taxname.match.html):
as written, without author citation, as aggregate, as a spelling variant
by the rules of botanical Latin (y/i, double letters, ph/f, gender
endings: `Fagus sylvaticus`, `Festuca rupicolla`) and with a typo of one
letter (`Fagus sylvatia`). A name farther from a backbone name is not
matched: it may be another taxon (`Knautia ceretanica`, close to
`K. ceretana`); `status` is `"spelling_unclear"` and `reason` gives the
name it is close to. Names of several taxa
(`Juncus effusus/conglomeratus`, also with `+` or `or`) count for the
lowest backbone taxon that holds all of them, an aggregate or the genus.
Without vegdata, RESY matches names as written, without author citation
and as aggregate, and names with `/` as above. Names marked `(cult.)`
count only for an expert taxon written the same way.

This is a purely offline check; no external name-resolution service is
called.

The result is a `resy_taxa` data frame. Printing it shows what each
column holds and how many names matched;
[`base::summary()`](https://rdrr.io/r/base/summary.html) returns the
match counts and the unmatched names.

## Usage

``` r
resy_check_taxonomy(obs, parsed, col = NULL)
```

## Arguments

- obs:

  A data frame or `data.table` with a column holding taxon names.

- parsed:

  A `resy_parsed_expert` object from
  [`resy_load_expert()`](https://florian-jansen.github.io/resy/reference/resy_load_expert.md).

- col:

  Name of the column in `obs` that holds taxon names. If `NULL`
  (default), uses `TaxonName`, then Darwin Core `scientificName`.

## Value

A `resy_taxa` data frame with one row per unique taxon name in `obs`:

- `scientificName`:

  The name as submitted in `obs`.

- `TaxonConcept`:

  The taxon concept of the expert system that the name counts for, under
  the name the expert system uses for it; the value
  [`resy_classify()`](https://florian-jansen.github.io/resy/reference/resy_classify.md)
  writes to `obs$TaxonConcept`. `NA` when the name counts for none.

- `matched`:

  `TRUE` if the name was found among the species names of the expert
  system (with a backbone: matched in a usable way).

With a taxonomic backbone, further columns: `TaxonConceptID` (the
backbone ID of `TaxonConcept`), `backbone_concept` (the accepted name of
the backbone concept the name was matched to), `match`, `status`,
`importance` and `reason`.

## See also

[`resy_load_expert()`](https://florian-jansen.github.io/resy/reference/resy_load_expert.md),
[`resy_harmonize_eunis()`](https://florian-jansen.github.io/resy/reference/resy_harmonize_eunis.md)

## Examples

``` r
parsed <- resy_load_expert(scheme = "Apennine-test", version = "2026-06-27")

obs <- data.frame(
  PlotObservationID = c("p1", "p1", "p2"),
  TaxonName = c("Fagus sylvatica",     # canonical name
                "Abies alba Mill.",    # listed synonym of "Abies alba"
                "Planta inventa")      # unknown to the expert system
)
checked <- resy_check_taxonomy(obs, parsed)
checked
#> <resy_taxa> 3 name(s) from column `TaxonName` checked against 950 species names of the expert system
#>   scientificName  Name as submitted
#>   TaxonConcept    Expert taxon concept it counts for; NA when unmatched
#>   matched         TRUE if found among the species names of the expert system
#> 2 matched (66.7%), 1 unmatched; summary() lists them
#> 
#>     scientificName    TaxonConcept matched
#> 1  Fagus sylvatica Fagus sylvatica    TRUE
#> 2 Abies alba Mill.      Abies alba    TRUE
#> 3   Planta inventa            <NA>   FALSE
summary(checked)
#> 3 names checked: 2 matched (66.7%), 1 not matched (33.3%).
#> 
#> Not matched:
#>   species (1): Planta inventa

# Names held in a differently named column
names(obs)[2] <- "species"
resy_check_taxonomy(obs, parsed, col = "species")
#> <resy_taxa> 3 name(s) from column `species` checked against 950 species names of the expert system
#>   scientificName  Name as submitted
#>   TaxonConcept    Expert taxon concept it counts for; NA when unmatched
#>   matched         TRUE if found among the species names of the expert system
#> 2 matched (66.7%), 1 unmatched; summary() lists them
#> 
#>     scientificName    TaxonConcept matched
#> 1  Fagus sylvatica Fagus sylvatica    TRUE
#> 2 Abies alba Mill.      Abies alba    TRUE
#> 3   Planta inventa            <NA>   FALSE
```
