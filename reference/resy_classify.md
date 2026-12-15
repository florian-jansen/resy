# Classify vegetation plots with the expert system

**\[experimental\]** Loads an expert system (by file or by
scheme/version), matches the species of the plots to it, evaluates the
membership conditions, and returns plot classifications.

How species names are matched depends on Section 1 of the expert system:

- An expert system with a taxonomic backbone (the bundled defaults, e.g.
  EUNIS `2025-10-03-EuroSL` with EuroSL) resolves the plot names to
  taxon concepts of the backbone (see
  [`resy_backbone()`](https://florian-jansen.github.io/resy/reference/resy_backbone.md)).
  A plot taxon counts for an expert taxon if the backbone places it at
  or below that taxon. Names that cannot be used are reported in the
  result's `taxon_resolution`, split into potentially important and
  probably unimportant ones (see the taxonomy vignette).

- An expert system with species aggregations in Section 1 (the published
  EUNIS-ESy releases) classifies the names as they are given, after
  merging the names each aggregation lists.

## Usage

``` r
resy_classify(
  obs,
  header,
  expertfile = NULL,
  scheme = "EUNIS",
  version = NULL,
  location = c("user", "package"),
  id_col = NULL,
  species_col = NULL,
  fuzzy_context = FALSE,
  mc = max(1L, floor(parallel::detectCores() * 0.75)),
  expert = NULL
)
```

## Arguments

- obs:

  Observations as a data frame or `data.table` with at least columns
  describing plot id, the species name (see `species_col`), and the
  cover `Cover_Perc`. Darwin Core names are accepted: `eventID` for the
  plot id, `scientificName` for the species, and `organismQuantity` for
  the cover when `organismQuantityType` is a percent cover such as
  `"\% cover"`. Rows of the same plot and species name, such as one
  species recorded in several layers, are merged into one record whose
  cover combines the layer covers assuming random overlap (Fischer 2015,
  [doi:10.1111/avsc.12130](https://doi.org/10.1111/avsc.12130) ).

- header:

  Plot header data frame with one row per plot; required for evaluating
  \$\$C/\$\$N. Darwin Core `country` is accepted for `Country`, and
  `Altitude` or Darwin Core
  `minimumElevationInMeters`/`maximumElevationInMeters` for
  `Altitude (m)`.

- expertfile:

  Optional path to expert-system file (.json/.txt). If set, takes
  precedence.

- scheme:

  Scheme name (default: "EUNIS").

- version:

  Version identifier. If NULL, uses latest available version for the
  scheme.

- location:

  Where to look for `scheme`/`version`, in search order; see
  [`resy_load_expert()`](https://florian-jansen.github.io/resy/reference/resy_load_expert.md).
  Defaults to both `"user"` and `"package"`.

- id_col:

  Optional name of the plot id column. If NULL, tries PlotObservationID,
  then PlotID, then Darwin Core eventID.

- species_col:

  Name of the column in `obs` holding the species name. If `NULL`
  (default), uses `TaxonName`, then Darwin Core `scientificName`. The
  matched names are written to `TaxonName`.

- fuzzy_context:

  Logical; for an expert system with a taxonomic backbone, `TRUE` lets
  the spelling step use the other records of `obs`: how often each
  candidate name occurs among the records matched without spelling, and
  how well it fits the other species of the plots where the misspelled
  name occurs. On misspelled names of the European Vegetation Archive,
  matched against the species names of an expert system, this added 3%
  more correct matches and cut the wrong ones by a third. Matching then
  depends on the rest of the data.

- mc:

  Number of CPU cores to use.

- expert:

  An expert system already read with
  [`resy_load_expert()`](https://florian-jansen.github.io/resy/reference/resy_load_expert.md).
  When given, `expertfile`, `scheme`, `version` and `location` are not
  used, so data classified in several parts reads the expert system only
  once.

## Value

An object of class `resy_result`. For an expert system with a taxonomic
backbone, `taxon_resolution` is the table of plot taxon names matched
against the backbone (as from
[`resy_check_taxonomy()`](https://florian-jansen.github.io/resy/reference/resy_check_taxonomy.md));
its [`summary()`](https://rdrr.io/r/base/summary.html) lists the names
not matched, split into potentially important and probably unimportant
ones, and `backbone_version` is the version of the backbone used;
otherwise both are `NULL`. The expert-system release is reported by
[`resy_provenance()`](https://florian-jansen.github.io/resy/reference/resy_provenance.md).

## See also

[`resy_check_taxonomy()`](https://florian-jansen.github.io/resy/reference/resy_check_taxonomy.md),
[`resy_backbone()`](https://florian-jansen.github.io/resy/reference/resy_backbone.md),
[`resy_provenance()`](https://florian-jansen.github.io/resy/reference/resy_provenance.md)

## Examples

``` r
# \donttest{
# Classify the bundled example plots with the minimal Apennine-test scheme.
species <- utils::read.csv(
  system.file("extdata", "data_example_species.csv", package = "RESY")
)

# A one-row-per-plot header is required even without geographic conditions.
header <- as.data.frame(unique(species["PlotObservationID"]))

res <- resy_classify(species, header, scheme = "Apennine-test", version = "2026-06-27",
                     species_col = "scientificName")
#> Step 5.1  Number of conditions with number of species of a group: 0
#> Step 5.2  Number of conditions with minimum number of species: 0
#> Step 5.3  Number of conditions with sum of square rooted Cover_Perc of species: 0
#> Step 5.4  Number of conditions with total Cover_Perc of the group: 0
#> Step 5.5  Number of conditions with total Cover_Perc of all other species: 0
#>           Number of conditions with total Cover_Perc of all other species except those on the left-hand side: 0
#>           Number of conditions with $05, $25 etc.: 0
#> Step 5.6  Number of conditions with maximum cover of the group: 0
#> Step 5.7  Number of conditions with single species, header levels (e.g. country names): 1
#> Step 5.8  Number of conditions with maximum Cover_Perc in plot: 0
#>           Number of conditions with maximum Cover_Perc in plot EXCEPT species of target group: 0
#> Step 5.9  Number of T$ NON conditions: 0
#> Step 5.10  Header conditions with numeric values: 0
#>   Header conditions with character values: 0
#> adapt conditions 2026-12-15 21:05:17.558029
#> classification from here on 2026-12-15 21:05:17.558919
head(res$result.classification)
#> HU32 KW76 YB18 NX70 OL48 YL40 
#>  "F"  "F"  "F"  "F"  "F"  "F" 
# }
```
