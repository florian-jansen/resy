# Classifying vegetation plots with RESY

This vignette classifies 200 example vegetation plots from Tuscany with
[`resy_classify()`](https://florian-jansen.github.io/resy/reference/resy_classify.md),
from reading the species table to looking at why a plot was assigned to
its type. It assumes basic knowledge of R and data frames.

RESY assigns plots to vegetation or habitat types with an expert system
(ESy; Bruelheide [1997](https://doi.org/10.1007/BF02803883); Bruelheide
et al. [2021](https://doi.org/10.1111/avsc.12562)), a text file of rules
with three sections:

1.  **Taxonomy**: the taxonomic backbone the species names refer to, for
    example [EuroSL](https://eurosl.infinitenature.org). A species
    counts together with everything the backbone places below it, such
    as its subspecies and synonyms.
2.  **Species groups**: sets of indicator species, such as beech-forest
    herbs, that the rules refer to.
3.  **Vegetation types**: for each type, a rule on the cover of the
    species groups, for example “beech and silver fir together cover
    more than 15%”.

RESY can use any expert system written in this format. This vignette
uses `Apennine-test`, a small expert system for the Italian Apennines
whose rules need no site data (Calbi et al. in prep.). The EUNIS expert
system (Chytrý et al. [2020](https://doi.org/10.1111/avsc.12519)) also
uses site data, such as the ecoregion and the country;
[`vignette("EUNIS")`](https://florian-jansen.github.io/resy/articles/EUNIS.md)
shows how to add them.

``` r

library(readr)
library(dplyr)
library(RESY)
```

### The taxonomic backbone

RESY ships the release of EuroSL that its expert systems declare, so
species names are matched without further setup.
`resy_download_backbone("EuroSL")` downloads a newer release, which RESY
then uses;
[`vignette("taxonomy")`](https://florian-jansen.github.io/resy/articles/taxonomy.md)
explains how names are matched.

## Load and prepare species data

[`resy_classify()`](https://florian-jansen.github.io/resy/reference/resy_classify.md)
expects a species table (argument `obs`) with one row per species in
each plot and three columns. Each column can also have its [Darwin
Core](https://dwc.tdwg.org/) name, the standard set of field names for
biodiversity data:

| Column | Darwin Core name | Description |
|----|----|----|
| `PlotObservationID` | `eventID` | Plot identifier |
| `TaxonName` | `scientificName` | Species name |
| `Cover_Perc` | `organismQuantity`, with `organismQuantityType` `"% cover"` | Cover of the species in percent |

A species recorded in several layers of a plot (tree, shrub and herb
layer) may have one row per layer.
[`resy_classify()`](https://florian-jansen.github.io/resy/reference/resy_classify.md)
merges these rows into one record, combining the layer covers on the
assumption that the layers overlap at random (Fischer
[2015](https://doi.org/10.1111/avsc.12130)): covers of 50% and 30% give
1 - 0.5 x 0.7 = 65%. The species then counts once.

For a species column with any other name, set `species_col`. The example
data uses `scientificName`.

``` r

data_species <- read_csv(
  system.file("extdata", "data_example_species.csv", package = "RESY"),
  show_col_types = FALSE
)

glimpse(data_species)
#> Rows: 3,580
#> Columns: 3
#> $ PlotObservationID <chr> "HU32", "HU32", "HU32", "HU32", "HU32", "HU32", "HU3…
#> $ Cover_Perc        <dbl> 0.1, 0.1, 0.5, 0.5, 0.5, 0.5, 87.5, 3.0, 3.0, 3.0, 0…
#> $ scientificName    <chr> "Dryopteris filix-mas (L.) Schott", "Cephalanthera l…
```

The **header** table has one row per plot, with the plot ID and the site
data the rules use, such as the country or the altitude. `Apennine-test`
uses no site data, so here the header table contains only the plot IDs,
but
[`resy_classify()`](https://florian-jansen.github.io/resy/reference/resy_classify.md)
still requires it. It must contain the same plot ID column as the
species table.

``` r

header <- data_species |>
  distinct(PlotObservationID) |>
  as.data.frame()
```

## Load expert systems

[`resy_available_classifications()`](https://florian-jansen.github.io/resy/reference/resy_available_classifications.md)
lists the schemes and versions bundled with the package.

``` r

resy_available_classifications() |> select(scheme, version)
#>          scheme           version
#> 1 Apennine-test        2026-06-27
#> 2 Apennine-test 2026-06-27-EuroSL
#> 3 Apennine-test        2026-11-25
#> 4         EUNIS 2025-10-03-EuroSL
```

To add your own expert system, use
[`resy_add_classification()`](https://florian-jansen.github.io/resy/reference/resy_add_classification.md).

[`resy_load_expert()`](https://florian-jansen.github.io/resy/reference/resy_load_expert.md)
reads a bundled expert system into a `resy_parsed_expert` object, which
the taxonomy check below uses.
[`resy_classify()`](https://florian-jansen.github.io/resy/reference/resy_classify.md)
does not need this object: it loads the expert system itself from
`scheme` and `version`. Without `version`, the newest version is used;
for `Apennine-test` that is `2026-11-25`, which declares EuroSL as its
backbone:

``` r

parsed_apennine <- resy_load_expert(scheme = "Apennine-test")
parsed_apennine$backbone
#> $name
#> [1] "EuroSL"
#> 
#> $url
#> [1] "https://eurosl.infinitenature.org"
#> 
#> $version
#> [1] "2026-11-24"
```

### Sections of an expert file

An expert file is a plain text file in three sections, each opened by a
line `SECTION <n>: <title>` and closed by `SECTION <n>: End` (Chytrý et
al. [2020](https://doi.org/10.1111/avsc.12519)).

**Section 1** declares the taxonomic backbone: its name, address and
version (see
[`vignette("taxonomy")`](https://florian-jansen.github.io/resy/articles/taxonomy.md)).
The published EUNIS-ESy releases use Section 1 for species aggregations
instead: an aggregate name, marked `- 0`, followed by the indented names
it includes:

    Abies cilicica                                            -  0
         Abies cilicica subsp. cilicica                          0
         Abies cilicica subsp. isaurica                          0

**Section 2** defines species groups: a header line with a prefix and
the group name, followed by the indented species of the group:

    ### Acidophilous-oak-forest-trees
         Castanea sativa
         Quercus petraea
         Quercus pyrenaica
         Quercus robur

`###` opens an ordinary species group. `##D +01` opens a discriminating
group: the groups that share a number (`+01`) form a set, and a
condition `<##Q +01 ...>` on such a group holds when its species have a
higher sum of square-rooted covers than those of every other group of
the set.

**Section 3** defines the types. Each type has a header line with its
priority, its code and its name, followed by its rule:

    7          N11  Atlantic, Baltic and Arctic sand beach
    ((<#TC +01 N11-Atlantic-Baltic-and-Arctic-sand-beach GR #T$> AND <##Q +01 N11-...>) NOT <#TC Trees|#TC Shrubs GR 15>) AND (<$$C Coast_EEA EQ ATL_COAST> OR ...)

A rule combines conditions in angle brackets with `AND`, `OR` and `NOT`.
Each condition starts with a code for what it measures in a plot:

| Code | Measure |
|----|----|
| `###` | number of species of the group |
| `#01` to `#99` | at least this many species of the group |
| `##Q` | square root of the summed covers of the group |
| `##C`, `#TC` | total cover of the group |
| `#T$` | total cover of the plot, or of all species outside the named groups |
| `#SC` | cover of a single species or of any species of the group |
| `#$$` | highest cover of any species |
| `$$C`, `$$N` | site data, categorical (`Coast_EEA EQ ATL_COAST`) or numeric (`DEG_LAT GR 40`) |

`GR` (greater than), `GE` (greater than or equal) and `EQ` (equal)
compare a measure with a number, another measure or a value; `|` joins
groups and `EXCEPT` removes species from them. Where several types hold
for a plot, the type with the highest priority number is chosen.

The types of an expert system form a hierarchy.
[`resy_expert_tree()`](https://florian-jansen.github.io/resy/reference/resy_expert_tree.md)
prints it; `fill = TRUE` adds the group levels that the type codes imply
but the expert system does not list:

``` r

tree_filled <- resy_expert_tree(parsed_apennine, fill = TRUE)
print(tree_filled)
#> <resy_expert_tree> 19 node(s), 3 top-level
#> F Forest
#>   FB Beech-fir montane forest
#>   FC Chestnut forest
#>   FF Beech and fir forest
#>   FI Holm oak forest
#>   FQ Thermophilous deciduous forest
#>   FR Riparian forest
#> N Non-forest
#>   NA Ampelodesmos grassland
#>   NB Dry grassland
#>   ND Coastal dunes
#>   NG Nardus acidic grassland
#>   NH Heath and maquis
#>   NS Sub-Mediterranean scrub and woodland
#>   NT Mediterranean annual grassland
#> W Wetland and water
#>   WA Open water
#>   WM Marsh and tall herb vegetation
#>   WS Saltmarsh
```

`Apennine-test` has three top-level types, forest (`F`), non-forest
(`N`) and wetland (`W`), each with lower-level types. Some of its
species groups name a genus, such as `Quercus` in the group of trees:
along the backbone, a genus stands for all its species. To browse the
hierarchy in the browser, use
[`resy_view_expert()`](https://florian-jansen.github.io/resy/reference/resy_view_expert.md).

## Check taxonomy

[`resy_check_taxonomy()`](https://florian-jansen.github.io/resy/reference/resy_check_taxonomy.md)
matches the species names of the species table to the taxon concepts of
the backbone and finds, for each name, the taxon of the expert system it
counts for. Author citations may stay in the names. The result has one
row per distinct name: `scientificName` is the name as submitted,
`TaxonConcept` the taxon concept of the expert system it counts for
(`NA` when none), `backbone_concept` the backbone concept it was matched
to, `status` how it was matched, and `importance`, for names that could
not be used, whether that may matter. Printing it lists what each column
holds.

``` r

tax_apennine <- resy_check_taxonomy(obs = data_species, parsed = parsed_apennine)
tax_apennine
#> <resy_taxa> 1009 name(s) from column `scientificName` matched against the taxonomic backbone EuroSL 2026-11-24
#>   scientificName    Name as submitted
#>   TaxonConcept      Expert taxon concept it counts for; NA if none
#>   TaxonConceptID    Backbone ID of that concept; NA if none or not in the backbone
#>   backbone_concept  Accepted name of the backbone concept matched; NA if none
#>   matched           FALSE if the name could not be matched in a usable way
#>   status            matched, not_used (not in the expert system) or why not matched
#>   importance        For names not matched: potentially important or probably unimportant
#>   (2 other column(s) not shown: match, reason)
#> 993 matched (98.4%), 16 unmatched; summary() lists them
#> 
#>                                          scientificName
#> 1                      Dryopteris filix-mas (L.) Schott
#> 2                 Cephalanthera longifolia (L.) Fritsch
#> 3                                Prenanthes purpurea L.
#> 4                                   Anemone nemorosa L.
#> 5  Epipactis helleborine (L.) Crantz subsp. helleborine
#> 6                  Sorbus aucuparia L. subsp. aucuparia
#> 7                                    Fagus sylvatica L.
#> 8                           Rubus hirtus Waldst. & Kit.
#> 9                                      Abies alba Mill.
#> 10                                 Oxalis acetosella L.
#>                TaxonConcept TaxonConceptID
#> 1      Dryopteris filix-mas       68VK8D9P
#> 2  Cephalanthera longifolia       70S3CDSQ
#> 3       Prenanthes purpurea       6GV30DHH
#> 4          Anemone nemorosa       6CS30E1Q
#> 5                      <NA>           <NA>
#> 6                      <NA>           <NA>
#> 7           Fagus sylvatica       70T38CSK
#> 8                      <NA>           <NA>
#> 9                Abies alba       68VKJCSQ
#> 10        Oxalis acetosella       68SKJD9K
#>                            backbone_concept matched   status importance
#> 1                      Dryopteris filix-mas    TRUE  matched       <NA>
#> 2                  Cephalanthera longifolia    TRUE  matched       <NA>
#> 3                       Prenanthes purpurea    TRUE  matched       <NA>
#> 4                          Anemone nemorosa    TRUE  matched       <NA>
#> 5  Epipactis helleborine subsp. helleborine    TRUE not_used       <NA>
#> 6         Sorbus aucuparia subsp. aucuparia    TRUE not_used       <NA>
#> 7                           Fagus sylvatica    TRUE  matched       <NA>
#> 8                         Rubus hirtus agg.    TRUE not_used       <NA>
#> 9                                Abies alba    TRUE  matched       <NA>
#> 10                        Oxalis acetosella    TRUE  matched       <NA>
#> # ... 999 more row(s)
```

[`summary()`](https://rspatial.github.io/terra/reference/summary.html)
lists the names that could not be used, in two parts:

``` r

summary(tax_apennine)
#> 1009 names checked: 993 matched (98.4%), 16 not matched (1.6%).
#> 
#> Potentially important (0):
#> 
#> Probably unimportant (16):
#>   coarse rank (5): Asparagus sp., Carex sp., Festuca sp., Potentilla sp.,
#>     Trifolium sp.
#>   concept unclear (1): Alchemilla saxatilis (group)
#>   misapplied name (1): Valantia hispida auct. Fl. Tosc., non L.
#>   not found (3): Odontites rubra (Baumg.) Opiz, Rubus glandulosus Bellardi,
#>     Tanacetum corymbosum (L.) Sch.Bip. var. tenuifolium (Willd.) Briq. et Cavill.
#>   spelling unclear (6): Artemisia caerulescens L. var. palmata (Lam.) Fiori,
#>     Cerastium arvense L. var. etruscum Fiori, Hieracium sylvaticum (L.) L.,
#>     Juniperus communis L. subsp. saxatilis (Pall.) A.E.Murray,
#>     Melica minuta L. var. arrecta (Kuntze) Fiori,
#>     Thymus striatus Vahl var. ophioliticus (Lac.) Fiori
```

- **Potentially important** names may change a classification: names the
  backbone does not know whose genus the expert system uses, names
  broader than an expert taxon (a record of `Festuca ovina agg.` does
  not count for an expert’s `Festuca ovina`), and species whose expert
  taxon has no concept in the backbone. Check their spelling, or
  determine them more precisely.
- **Probably unimportant** names cannot affect the rules: records
  determined only to genus, uncertain determinations (`cf.`, `?`), and
  names of genera the expert system does not use.

Names that the backbone knows but the expert system does not use (status
`not_used`) are not a problem: they still count for the total cover and
the number of species of a plot.

## Classify

[`resy_classify()`](https://florian-jansen.github.io/resy/reference/resy_classify.md)
evaluates the rules of every type for every plot and returns a
`resy_result` object. `scheme` selects the bundled expert system.

``` r

res_apennine <- resy_classify(
  obs    = data_species,
  header = header,
  scheme = "Apennine-test"
)
```

Each plot is assigned to one type.
[`resy_candidates()`](https://florian-jansen.github.io/resy/reference/resy_candidates.md)
with `wide = TRUE` gives one row per plot; counting its `classification`
column shows how many plots went to each type:

``` r

cand_wide <- resy_candidates(res_apennine, wide = TRUE)
table(cand_wide$classification)
#> 
#>  F FB FC FF FQ FR  N NA NB ND NG NH NS NT WA WM WS 
#>  1  8  5 33 16  3 20 11 19  4 20 13 24  9  4  8  2
```

A plot marked `?` would meet no type’s rule. In the example data every
plot gets a type; a plot that meets only the rule of a broad type (`F`,
`N`, `W`) keeps that type.

## Inspect results

### Candidate types for all plots

A plot often meets the rules of several types, for example a lower-level
type and its parent. Each type has a priority in the expert system, and
the plot is assigned to the type with the highest priority.
[`resy_candidates()`](https://florian-jansen.github.io/resy/reference/resy_candidates.md)
lists every type whose rule a plot meets, highest priority first.
`priority_rank` is the priority level of the type: the higher the rank,
the higher the priority. Use `top_n` to limit the number of types
returned per plot.

``` r

cand_apennine <- resy_candidates(res_apennine, top_n = 3)
head(cand_apennine)
#>    plot_id   type priority priority_rank
#>     <char> <char>    <ord>         <int>
#> 1:    AE28     WM        4             3
#> 2:    AE28     NT        3             2
#> 3:    AE28      W        2             1
#> 4:    AM30     FF        4             3
#> 5:    AM30      F        2             1
#> 6:    AN57     FF        4             3
```

### Plot-level details

[`resy_eval_plot()`](https://florian-jansen.github.io/resy/reference/resy_eval_plot.md)
prints the full evidence for one plot: its species, which
vegetation-type formulas evaluated to `TRUE`, and the type it is
classified as. It then lists the lower-level types the plot did not
reach, with the result of each of their conditions, which shows why the
classification stopped at this level.

``` r

# Replace "AN57" with a PlotObservationID present in your data
resy_eval_plot(res_apennine, p = "AN57")
#> Types whose rule holds: F (priority 2), FF (priority 4)
#> Classified as FF (Beech and fir forest), the type with the highest priority.
#> 
#> Plot AN57: 10 species
#>  species                                           cover
#>  Fagus sylvatica                                   62.5 
#>  Vaccinium myrtillus                               37.5 
#>  Abies alba                                         0.5 
#>  Oxalis acetosella                                  0.5 
#>  Sorbus aucuparia L. subsp. aucuparia               0.5 
#>  Athyrium filix-femina (L.) Roth                    0.1 
#>  Dryopteris expansa (C.Presl) Fraser-Jenk. & Jermy  0.1 
#>  Gymnocarpium dryopteris (L.) Newman                0.1 
#>  Polypodium vulgare L.                              0.1 
#>  Prenanthes purpurea                                0.1 
#> 
#> FF has no lower levels.
#> 
#> Why not another type under F: 5 types, closest first
#>   FB    Beech-fir montane forest                           rule not met: 1 of 2 conditions satisfied
#>   FI    Holm oak forest                                    rule not met: 1 of 2 conditions satisfied
#>   FC    Chestnut forest                                    rule not met: 0 of 1 conditions satisfied
#>   FQ    Thermophilous deciduous forest                     rule not met: 0 of 1 conditions satisfied
#>   FR    Riparian forest                                    rule not met: 0 of 1 conditions satisfied
#> 
#> Closest, in full (show any other with `type = "FI"`):
#> 
#> FB    Beech-fir montane forest: rule not met
#>       Rule: [1] and [2]
#>       [1] met      total cover of Beech-forest-trees is 62.7%, needs more than 15%
#>                    Fagus sylvatica 62.5, Abies alba 0.5
#>       [2] not met  total cover of Beech-forest-herbs is 0.6%, needs more than 10%
#>                    Oxalis acetosella 0.5, Prenanthes purpurea 0.1
```

Passing `type` explains any other type in the same way, whether or not
its rule holds for the plot:

``` r

resy_eval_plot(res_apennine, p = "AN57", type = "FB")
#> Types whose rule holds: F (priority 2), FF (priority 4)
#> Classified as FF (Beech and fir forest), the type with the highest priority.
#> 
#> Plot AN57: 10 species
#>  species                                           cover
#>  Fagus sylvatica                                   62.5 
#>  Vaccinium myrtillus                               37.5 
#>  Abies alba                                         0.5 
#>  Oxalis acetosella                                  0.5 
#>  Sorbus aucuparia L. subsp. aucuparia               0.5 
#>  Athyrium filix-femina (L.) Roth                    0.1 
#>  Dryopteris expansa (C.Presl) Fraser-Jenk. & Jermy  0.1 
#>  Gymnocarpium dryopteris (L.) Newman                0.1 
#>  Polypodium vulgare L.                              0.1 
#>  Prenanthes purpurea                                0.1 
#> 
#> FF has no lower levels.
#> 
#> Why not another type under F: 5 types, closest first
#>   FB    Beech-fir montane forest                           rule not met: 1 of 2 conditions satisfied
#>   FI    Holm oak forest                                    rule not met: 1 of 2 conditions satisfied
#>   FC    Chestnut forest                                    rule not met: 0 of 1 conditions satisfied
#>   FQ    Thermophilous deciduous forest                     rule not met: 0 of 1 conditions satisfied
#>   FR    Riparian forest                                    rule not met: 0 of 1 conditions satisfied
#> 
#> Closest, in full (show any other with `type = "FI"`):
#> 
#> FB    Beech-fir montane forest: rule not met
#>       Rule: [1] and [2]
#>       [1] met      total cover of Beech-forest-trees is 62.7%, needs more than 15%
#>                    Fagus sylvatica 62.5, Abies alba 0.5
#>       [2] not met  total cover of Beech-forest-herbs is 0.6%, needs more than 10%
#>                    Oxalis acetosella 0.5, Prenanthes purpurea 0.1
#> 
#> FB: rule not met: 1 of 2 conditions satisfied
#> 
#> FB    Beech-fir montane forest: rule not met
#>       Rule: [1] and [2]
#>       [1] met      total cover of Beech-forest-trees is 62.7%, needs more than 15%
#>                    Fagus sylvatica 62.5, Abies alba 0.5
#>       [2] not met  total cover of Beech-forest-herbs is 0.6%, needs more than 10%
#>                    Oxalis acetosella 0.5, Prenanthes purpurea 0.1
```

## Next steps

The classification above used an expert system without site data and
species names that already match it. With your own plots, one of these
usually comes next:

- **Your plots have coordinates and you want EUNIS habitat types:**
  [`vignette("EUNIS")`](https://florian-jansen.github.io/resy/articles/EUNIS.md)
  adds the ecoregion, country and coastal position from the coordinates
  and classifies the plots.
- **[`resy_check_taxonomy()`](https://florian-jansen.github.io/resy/reference/resy_check_taxonomy.md)
  reports potentially important names**, or you want to know how names
  are matched to the backbone:
  [`vignette("taxonomy")`](https://florian-jansen.github.io/resy/articles/taxonomy.md).
- **Your plots have no altitude:**
  [`vignette("altitude-vignette")`](https://florian-jansen.github.io/resy/articles/altitude-vignette.md)
  takes the altitude that some EUNIS rules use from a separately
  downloaded elevation map.
- **You have your own expert system:**
  [`resy_validate_esy()`](https://florian-jansen.github.io/resy/reference/resy_validate_esy.md)
  checks the file, and
  [`resy_add_classification()`](https://florian-jansen.github.io/resy/reference/resy_add_classification.md)
  makes it available to
  [`resy_classify()`](https://florian-jansen.github.io/resy/reference/resy_classify.md).

## References

Bruelheide H ([1997](https://doi.org/10.1007/BF02803883)) Using formal
logic to classify vegetation. – *Folia Geobotanica* 32, 41–46.
<https://doi.org/10.1007/BF02803883>

Bruelheide H, Tichý L, Chytrý M, Jansen F
([2021](https://doi.org/10.1111/avsc.12562)) Implementing the formal
language of the vegetation classification expert systems (ESy) in the
statistical computing environment R. – *Applied Vegetation Science* 24,
e12562. <https://doi.org/10.1111/avsc.12562>

Calbi M, Tordoni E, Viciani D, Muganai M (in prep.) Protection status
and habitat type drive species pool completeness in a Mediterranean
biodiversity hotspot.

Chytrý M, Tichý L, Hennekens SM, Knollová I et
al. ([2020](https://doi.org/10.1111/avsc.12519)) EUNIS Habitat
Classification: expert system, characteristic species combinations and
distribution maps of European habitats. – *Applied Vegetation Science*
23, 648–675. <https://doi.org/10.1111/avsc.12519>

Fischer HS ([2015](https://doi.org/10.1111/avsc.12130)) On the
combination of species cover values from different vegetation layers. –
*Applied Vegetation Science* 18, 169–170.
<https://doi.org/10.1111/avsc.12130>
