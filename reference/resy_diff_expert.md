# What changed between two expert systems

**\[experimental\]** Compares two expert systems, for example two
releases of EUNIS-ESy, and lists every aggregate, species group and type
that was added, removed or changed. Systems are compared after parsing,
so a `.txt` and a `.json` file can be compared with each other and
differences in layout or line endings do not count as changes.

## Usage

``` r
resy_diff_expert(from, to, scheme = "EUNIS")
```

## Arguments

- from, to:

  The two expert systems: a `resy_parsed_expert` from
  [`resy_load_expert()`](https://florian-jansen.github.io/resy/reference/resy_load_expert.md),
  the path of an expert file, or a version of `scheme` available to
  [`resy_load_expert()`](https://florian-jansen.github.io/resy/reference/resy_load_expert.md)
  (see
  [`resy_available_classifications()`](https://florian-jansen.github.io/resy/reference/resy_available_classifications.md)).

- scheme:

  Scheme of `from` and `to` when they are given as versions.

## Value

A data frame of class `resy_expert_diff`, one row per change, with
columns

- `section`:

  `"backbone"` (taxonomic backbone declared in Section 1), `"aggregate"`
  (Section 1 aggregation of taxa), `"group"` (Section 2 species group)
  or `"type"` (Section 3 definition).

- `key`:

  Aggregate name, group name or type code.

- `change`:

  `"added"`, `"removed"` or `"changed"`.

- `what`:

  For a changed aggregate or group, the members that were added (`+`)
  and removed (`-`); for a changed type, which of `priority`, `name` and
  `formula` changed.

- `from`, `to`:

  For a type, the definition (priority, name and formula) in each
  system; `NA` where the type is absent. For an aggregate or group, the
  number of members.

[`print()`](https://rdrr.io/r/base/print.html) shows the number of
changes per section; [`summary()`](https://rdrr.io/r/base/summary.html)
lists the changed keys.

## See also

[`resy_load_expert()`](https://florian-jansen.github.io/resy/reference/resy_load_expert.md),
[`resy_available_classifications()`](https://florian-jansen.github.io/resy/reference/resy_available_classifications.md)

## Examples

``` r
# Two versions of the shipped Apennine-test system: the second names a
# taxonomic backbone instead of aggregating species itself.
d <- resy_diff_expert("2026-06-27", "2026-11-25", scheme = "Apennine-test")
d
#> Changes from Apennine-test 2026-06-27 (expert.json) to Apennine-test 2026-11-25 (expert.json):
#>    section added removed changed
#>  aggregate     0     919       0
#>      group    11       0       0
#>       type    14       0       4
summary(d)
#> Changes from Apennine-test 2026-06-27 (expert.json) to Apennine-test 2026-11-25 (expert.json):
#>    section added removed changed
#>  aggregate     0     919       0
#>      group    11       0       0
#>       type    14       0       4
#> 
#> backbone added (1):
#>   EuroSL
#> 
#> group added (11):
#>   Annual-grassland, Aquatic, Coastal-dunes, Dry-grassland,
#>   Heath-maquis, Marsh, Riparian-trees, Saltmarsh, Thermophilous-trees,
#>   Trees, Wetland
#> 
#> type added (14):
#>   W, FF, FC, FQ, FI, FR, NA, NB, NT, NH, ND, WA, WM, WS
#> 
#> type changed (4):
#>   F, N, NG, NS
#> 
#> aggregate removed (919):
#>   Abies alba, Acer campestre, Acer monspessulanum, Acer obtusatum, Acer
#>   pseudoplatanus, Achillea collina, Achillea millefolium, Acinos
#>   arvensis, Adenostyles australis, Adenostyles glabra, Adonis annua,
#>   Aegilops geniculata, Aegilops neglecta, Aegopodium podagraria,
#>   Aetheorhiza bulbosa, Aethionema saxatile, Agrimonia eupatoria,
#>   Agropyron caninum, Agropyron repens, Agrostis capillaris, Agrostis
#>   stolonifera, Agrostis tenuis, Aira caryophyllea, Aira elegans, Ajuga
#>   reptans, Alchemilla saxatilis, Alchemilla transiens, Alchemilla
#>   xanthochlora, Alisma plantago-aquatica, Alliaria petiolata
#>   ... and 889 more
subset(d, section == "type" & change == "added")
#> Changes from Apennine-test 2026-06-27 (expert.json) to Apennine-test 2026-11-25 (expert.json):
#>    section added removed changed
#>  aggregate     0       0       0
#>      group     0       0       0
#>       type    14       0       0
if (FALSE) { # \dontrun{
# Two published EUNIS releases, which are downloaded first (this needs an
# internet connection)
resy_add_classification(scheme = "EUNIS", version = "2020-06-08")
resy_add_classification(scheme = "EUNIS", version = "2021-06-01")
resy_diff_expert("2020-06-08", "2021-06-01")
} # }
```
