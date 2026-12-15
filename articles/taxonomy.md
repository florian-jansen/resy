# Match species names

This vignette explains how RESY matches the species names of vegetation
plots to the species of an expert system. An expert system names species
in its species groups and rules; a plot record counts for such a species
when it refers to the same taxon or to a taxon within it. RESY decides
this with a **taxonomic backbone**: a reference list of taxon concepts
with their synonyms and their place in the taxonomic hierarchy. The
expert systems bundled with RESY use
[EuroSL](https://eurosl.infinitenature.org), the European species list
built on Euro+Med PlantBase.

Plant names are ambiguous: the same name can stand for taxa of different
extent, and one taxon can have many names (Jansen & Dengler
[2010](https://doi.org/10.1111/j.1654-1103.2010.01209.x)). Matching
names as character strings, or through tables of synonyms, therefore
either misses records or merges taxa that differ. Matching along a
backbone keeps taxon concepts apart.

``` r

library(RESY)
```

## The backbone of an expert system

Section 1 of an expert system declares its backbone, with the name, the
address and the version of the list:

``` r

eunis <- resy_load_expert(scheme = "EUNIS")
eunis$backbone
#> $name
#> [1] "EuroSL"
#> 
#> $url
#> [1] "https://eurosl.infinitenature.org"
#> 
#> $version
#> [1] "2026-11-24"
```

In an expert file this is

    SECTION 1: Taxonomic backbone
    EuroSL https://eurosl.infinitenature.org 2026-11-24
    SECTION 1: End

or, in a JSON expert file, a `backbone` object with the same three
fields. The published EUNIS-ESy releases (versions `2020-06-08`,
`2021-06-01`, `2025-10-03`) list species aggregations in Section 1
instead; see [Older expert systems](#older-expert-systems) below.

RESY ships the EuroSL release its expert systems declare, so nothing
needs to be installed. A newer release is downloaded with

``` r

resy_download_backbone("EuroSL")
```

and RESY uses it from then on. A list in another place is named with
`options(resy.backbone = <path>)`, either an SQLite file (read with the
RSQLite package) or a CSV file.

[`resy_backbone()`](https://florian-jansen.github.io/resy/reference/resy_backbone.md)
returns the list itself:

``` r

bb <- resy_backbone(eunis)
nrow(bb)
#> [1] 158173
head(bb[, c("TaxonName", "SYNONYM", "taxonRank", "TaxonConceptID")])
#>                                  TaxonName SYNONYM  taxonRank TaxonConceptID
#>                                     <char>  <lgcl>     <char>         <char>
#> 1:                             Sempervivum   FALSE      Genus             64
#> 2:                Petrocoptis montsicciana   FALSE    Species           64R0
#> 3:                     Gentiana scilloides    TRUE    Species           74T0
#> 4:       Erucaria hispanica var. hispanica    TRUE    Variety          74WK4
#> 5: Cymbalaria aequitriloba subsp. fragilis   FALSE Subspecies       64R30C1G
#> 6:                     Thymus leucotrichus   FALSE    Species     64R30C1G60
```

## How names are matched

[`resy_check_taxonomy()`](https://florian-jansen.github.io/resy/reference/resy_check_taxonomy.md)
matches the names of a species table and reports, for each name, how it
was matched and which expert taxon it counts for. Three columns hold
names:

- `scientificName`: the name as written in the plot data.
- `backbone_name`: the accepted name of the backbone taxon the name was
  matched to (for a synonym, the accepted name; `NA` when not matched).
- `TaxonName`: the expert taxon the record counts for, the name
  [`resy_classify()`](https://florian-jansen.github.io/resy/reference/resy_classify.md)
  uses (`NA` when the record counts for none).

`match` says how the name was matched, `status` whether and why it
counts. The following names show the cases:

``` r

names <- data.frame(TaxonName = c(
  "Fagus sylvatica L.",       # with author citation
  "Fagus sylvatca",           # spelling variant
  "Abies pectinata",          # synonym
  "Festuca rubra agg.",       # an aggregate
  "Betula pendula/pubescens", # two species the recorder could not tell apart
  "Quercus cf. robur",        # uncertain determination
  "Quercus sp.",              # genus only, EUNIS names the genus
  "Planta inventa"            # not in the backbone
))
checked <- resy_check_taxonomy(names, eunis)
checked[, c("scientificName", "TaxonName", "backbone_name", "match", "status")]
#>             scientificName           TaxonName       backbone_name        match
#> 1       Fagus sylvatica L.     Fagus sylvatica     Fagus sylvatica        exact
#> 2           Fagus sylvatca     Fagus sylvatica     Fagus sylvatica        fuzzy
#> 3          Abies pectinata          Abies alba          Abies alba        exact
#> 4       Festuca rubra agg.  Festuca rubra agg.  Festuca rubra agg.    aggregate
#> 5 Betula pendula/pubescens Betula pendula agg. Betula pendula agg. alternatives
#> 6        Quercus cf. robur                <NA>                <NA>         none
#> 7              Quercus sp.             Quercus             Quercus        exact
#> 8           Planta inventa                <NA>                <NA>         none
#>                    status
#> 1                 matched
#> 2                 matched
#> 3                 matched
#> 4                 matched
#> 5                 matched
#> 6 uncertain_determination
#> 7                 matched
#> 8               not_found
```

RESY matches the names itself, with steps that keep the taxon concept:

| Name in the data | Matched? |
|----|----|
| with an author citation, e.g. `Fagus sylvatica L.` | yes, the author is removed |
| a spelling variant, e.g. `Fagus sylvatca` | yes, when the closest taxon of the backbone has a probability of at least 0.9; otherwise the closest name is reported (`fuzzy unconfirmed`) |
| a synonym, e.g. `Abies pectinata` | yes, to the accepted taxon |
| an aggregate, `agg.`, `aggr.`, `s. l.`, `sens. lat.` | only to an aggregate (or section) of the backbone, never to the species of the same name |
| several species written as alternatives, e.g. `Betula pendula/pubescens` | yes, to the lowest taxon of the backbone that holds all of them |
| a planted taxon, e.g. `Fagus sylvatica (cult.)` | no: it counts only for an expert taxon written the same way |
| a species in the narrow sense, `s. str.`, e.g. `Festuca ovina s. str.` | no: the backbone does not say whether the narrow sense of the data is the same taxon as its species of that name, so the record is reported as `level unclear` |
| a misapplied name (`auct.`) | no: it does not name the concept of the plain name |
| an uncertain determination (`cf.`, `aff.`, `?`) | no: what it represents is unknown, so it is ignored |

The probability of a spelling variant comes from a model fitted on
misspelled names of the European Vegetation Archive, each with the name
the archive’s taxonomic editors linked it to. It compares the genus and
the epithets letter by letter, keeps a genus the backbone has as written
(*Malus pumila* is not read as *Mazus pumilus*), treats Latin gender
endings (*sylvaticus*, *sylvatica*) and Greek or Latin spellings (*ae*
and *e*, *y* and *i*, *-ii* and *-i*) as close, and keeps some
probability for the case that the intended taxon is not in the backbone.
Names of one taxon compete as one, so a name between two taxa is not
matched. With `resy_classify(fuzzy_context = TRUE)`, the model also uses
the other records of the data: how often each candidate occurs, and how
well it fits the other species of the plots where the misspelled name
occurs.

## Which expert taxon a plot taxon counts for

A plot taxon counts for an expert taxon when the backbone places it at
or below that taxon: a synonym counts for its accepted taxon, a
subspecies for its species, a species for its aggregate, and a species
for its genus where the expert system names a genus. When the expert
system names several taxa above a plot taxon, for example a species and
its aggregate, the plot taxon counts as the closest one, and a species
group that holds the aggregate also counts the species. Each plot record
therefore counts once in each species group.

![Part of the EuroSL hierarchy of Festuca: the genus Festuca above the
aggregate Festuca ovina agg. s. l., which holds the species Festuca
ovina and Festuca valesiaca; Festuca ovina holds the subspecies Festuca
ovina subsp. ovina and has the synonym Festuca vulgaris. Green arrows
lead upward from each taxon to the taxa it counts for; a red dashed
arrow from the aggregate down to Festuca ovina marks that a record of
the aggregate does not count for the
species.](taxonomy_files/figure-html/hierarchy-figure-1.png)

A record of a broader taxon does not count for a narrower expert taxon:
a plot record of `Festuca ovina agg.` says nothing about `Festuca ovina`
in the narrow sense.

The classification of the example plots (Calbi et al. in prep.) shows
the matching in `res$taxon_resolution`:

``` r

species <- utils::read.csv(
  system.file("extdata", "data_example_species.csv", package = "RESY")
)
header <- data.frame(PlotObservationID = unique(species$PlotObservationID))
res <- resy_classify(species, header, expert = eunis, mc = 1L)
head(res$taxon_resolution[, c("scientificName", "TaxonName", "status")])
#>                                         scientificName
#> 1                     Dryopteris filix-mas (L.) Schott
#> 2                Cephalanthera longifolia (L.) Fritsch
#> 3                               Prenanthes purpurea L.
#> 4                                  Anemone nemorosa L.
#> 5 Epipactis helleborine (L.) Crantz subsp. helleborine
#> 6                 Sorbus aucuparia L. subsp. aucuparia
#>                    TaxonName  status
#> 1  Dryopteris filix-mas agg. matched
#> 2   Cephalanthera longifolia matched
#> 3        Prenanthes purpurea matched
#> 4           Anemone nemorosa matched
#> 5 Epipactis helleborine agg. matched
#> 6           Sorbus aucuparia matched
```

## Names that cannot be used

[`summary()`](https://rspatial.github.io/terra/reference/summary.html)
lists the names that do not count for any expert taxon although they
might, in two parts:

``` r

summary(res$taxon_resolution)
#> 1009 names checked: 970 matched (96.1%), 39 not matched (3.9%).
#> 
#> Potentially important (16):
#>   broader than expert taxon (1): Salix cinerea L.
#>   expert taxon not in backbone (4): Bupleurum baldense Turra,
#>     Centaurea triumfetti All., Centaurea triumfettii All.,
#>     Polygala nicaeensis Risso ex W.D.J.Koch
#>   fuzzy unconfirmed (3): Hieracium sylvaticum (L.) L., Narcissus poëticus L.,
#>     Populus canescens (Aiton) Sm.
#>   level unclear (1): Alchemilla saxatilis (group)
#>   misapplied name (1): Valantia hispida auct. Fl. Tosc., non L.
#>   not found (6): Artemisia caerulescens L. var. palmata (Lam.) Fiori,
#>     Cerastium arvense L. var. etruscum Fiori, Odontites rubra (Baumg.) Opiz,
#>     Tanacetum corymbosum (L.) Sch.Bip. var. tenuifolium (Willd.) Briq. et Cavill.,
#>     Taraxacum erythrosperma (group),
#>     Thymus striatus Vahl var. ophioliticus (Lac.) Fiori
#> 
#> Probably unimportant (23):
#>   coarse rank (23): Allium sp., Anthoxanthum sp., Asparagus sp., Carex sp.,
#>     Cirsium sp., Crocus sp., Cuscuta sp., Dianthus sp., Festuca sp., Galium sp.,
#>     Hieracium sp., Linaria sp., Medicago sp., Odontites sp., Orchis sp.,
#>     Potentilla sp., Ranunculus sp., Rubus sp., Taraxacum sp., Tragopogon sp.,
#>     Trifolium sp., Vicia sp., Viola sp.
```

The names the backbone does not hold at all have the status `not_found`:

``` r

tr <- res$taxon_resolution
tr[tr$status == "not_found", c("scientificName", "reason")]
#>                                                                    scientificName
#> 461                                      Cerastium arvense L. var. etruscum Fiori
#> 652                                                 Odontites rubra (Baumg.) Opiz
#> 664 Tanacetum corymbosum (L.) Sch.Bip. var. tenuifolium (Willd.) Briq. et Cavill.
#> 704                           Thymus striatus Vahl var. ophioliticus (Lac.) Fiori
#> 712                                               Taraxacum erythrosperma (group)
#> 943                           Artemisia caerulescens L. var. palmata (Lam.) Fiori
#>                                                   reason
#> 461 not in the backbone; genus used by the expert system
#> 652 not in the backbone; genus used by the expert system
#> 664 not in the backbone; genus used by the expert system
#> 704 not in the backbone; genus used by the expert system
#> 712 not in the backbone; genus used by the expert system
#> 943 not in the backbone; genus used by the expert system
```

**Potentially important** names may change a classification:

- `not found` with a genus the expert system uses: check the spelling,
  or whether the taxon is in the backbone under another name.
- `broader than expert taxon`: the record is of a taxon broader than the
  one the expert system names; determine it more precisely if possible.
- `expert taxon not in backbone`: the expert system names a taxon that
  the backbone lacks (for example an aggregate it does not distinguish),
  so the records of this species cannot count for it. This is for the
  authors of the expert system and of the backbone to resolve.
- `level unclear`: an aggregate or `s. str.` name that the backbone
  cannot place.

**Probably unimportant** names cannot affect the rules: records
determined only to genus or a higher rank, uncertain determinations, and
names of genera the expert system does not use.

Names the backbone knows but the expert system does not use (`not_used`)
are no problem: like all records, they count for the total cover and the
number of species of a plot.

## Other name-matching tools

Several tools standardise plant names. The Taxonomic Name Resolution
Service (TNRS; Boyle et
al. [2013](https://doi.org/10.1186/1471-2105-14-16)), available in R
through the [TNRS package](https://cran.r-project.org/package=TNRS),
corrects spellings and resolves synonyms to the accepted names of a
global source such as World Flora Online, through an online service. It
answers the question “what is the accepted name of this name?”.

An expert system asks a further question: does a record count for a
taxon the expert system names, which may be an aggregate, a section or a
genus? This needs the hierarchy of taxon concepts, aggregates included,
as EuroSL holds it (the *Festuca ovina* aggregate above). EuroSL is also
the list the bundled expert systems declare, so their names and the
backbone share one set of taxon concepts, and RESY ships it, so names
are matched without a connection. Data that follow another list can be
standardised with TNRS first; RESY then matches the accepted names along
EuroSL.

## Older expert systems

The published EUNIS-ESy releases list species aggregations in Section 1:
each aggregate name with the names it includes. For these expert systems
the names in the plot data must be written as in the expert system; RESY
merges the names each aggregation lists and classifies them as they are.

``` r

res_2025 <- resy_classify(species, header, scheme = "EUNIS",
                          version = "2025-10-03")
```

## References

Boyle B, Hopkins N, Lu Z, Raygoza Garay JA et
al. ([2013](https://doi.org/10.1186/1471-2105-14-16)) The taxonomic name
resolution service: an online tool for automated standardization of
plant names. – *BMC Bioinformatics* 14, 16.
<https://doi.org/10.1186/1471-2105-14-16>

Calbi M, Tordoni E, Viciani D, Muganai M (in prep.) Protection status
and habitat type drive species pool completeness in a Mediterranean
biodiversity hotspot.

Chytrý M, Tichý L, Hennekens SM, Knollová I et
al. ([2020](https://doi.org/10.1111/avsc.12519)) EUNIS Habitat
Classification: expert system, characteristic species combinations and
distribution maps of European habitats. – *Applied Vegetation Science*
23, 648–675. <https://doi.org/10.1111/avsc.12519>

Euro+Med (2006+) Euro+Med PlantBase – the information resource for
Euro-Mediterranean plant diversity. <https://europlusmed.org>

Jansen F, Dengler J
([2010](https://doi.org/10.1111/j.1654-1103.2010.01209.x)) Plant names
in vegetation databases – a neglected source of bias. – *Journal of
Vegetation Science* 21, 1179–1186.
<https://doi.org/10.1111/j.1654-1103.2010.01209.x>
