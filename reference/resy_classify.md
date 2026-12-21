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
  mc = .resy_default_cores(),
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
  names are kept as recorded in `obs$TaxonName` of the result; the taxon
  concept of the expert system each record counts for is written to
  `obs$TaxonConcept`, with a taxonomic backbone its ID in the backbone
  to `obs$TaxonConceptID` (`NA` when it counts for none). `TaxonConcept`
  and `TaxonConceptID` columns of `obs` are replaced.

- mc:

  Number of CPU cores to use. By default the value of
  `getOption("mc.cores")` when it is set, otherwise three quarters of
  the cores of the machine; at most 2 while `R CMD check` limits the
  cores (environment variable `_R_CHECK_LIMIT_CORES_`). On Windows the
  plots are always classified on one core.

- expert:

  An expert system already read with
  [`resy_load_expert()`](https://florian-jansen.github.io/resy/reference/resy_load_expert.md).
  When given, `expertfile`, `scheme`, `version` and `location` are not
  used, so data classified in several parts reads the expert system only
  once.

## Value

An object of class `resy_result`. Its `obs` holds the plot records with
`TaxonName` (the name as recorded), `TaxonConcept` (the expert taxon
concept it counts for) and `TaxonConceptID` (its backbone ID). For an
expert system with a taxonomic backbone, `taxon_resolution` is the table
of plot taxon names matched against the backbone (as from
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
#> adapt conditions 2026-12-21 13:14:20.93123
#> classification from here on 2026-12-21 13:14:20.931831
head(res$result.classification)
#> HU32 KW76 YB18 NX70 OL48 YL40 
#>  "F"  "F"  "F"  "F"  "F"  "F" 
# }
```
