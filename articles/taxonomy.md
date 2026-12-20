# Match species names

This vignette explains how RESY matches the species names of vegetation
plots to the species of an expert system. An expert system names species
in its species groups and rules; a plot record counts for such a species
when it refers to the same taxon or to a taxon within it. RESY decides
this with a **taxonomic backbone**: a reference list of taxon concepts
with their synonyms and their place in the taxonomic hierarchy. As a
pre-requisit the Expert systems needs to define its taxonomic backbone.
The expert systems bundled with RESY use
[EuroSL](https://eurosl.infinitenature.org), the European species list
built on Euro+Med PlantBase.

Plant names raise two kinds of problems:

- **Names**: one taxon is recorded under different names, so-called
  synonyms, spelling variants or with different name author citations. A
  reference list of names and their synonyms solves this largely
  automatically.
- **Taxon concepts** (Berendsohn
  [1995](https://doi.org/10.2307/1222443); Jansen & Dengler
  [2010](https://doi.org/10.1111/j.1654-1103.2010.01209.x)): one name
  stands for taxa of different extent. Depending on the flora the
  surveyor used, *Festuca ovina* means the species in a narrow sense, as
  in Euro+Med, or the whole aggregate of Sheep fescues as it has been
  used mostly in the past. Taxa are recorded at different resolution, as
  an aggregate, a species or a subspecies. All of these can be valid
  descriptions of a taxon, often refering to the same herbarium sheet,
  which defines the valid taxonomic name incl. the name author but not
  the degree of belonging. **Even an exact name match does not guarantee
  that the same taxon is meant.**

Matching names as character strings, or through tables of synonyms,
deals with the first kind only. Matching along a backbone also places
each name in the taxonomic hierarchy and keeps the qualifiers that set
the extent of a taxon, so records of different resolution can count for
the right expert taxon.

## Why not a name resolution service?

Name resolution tools such as the Taxonomic Name Resolution Service TNRS
(Boyle et al. [2013](https://doi.org/10.1186/1471-2105-14-16); R package
[TNRS](https://cran.r-project.org/package=TNRS), offline batch version
[TNRSbatch](https://github.com/ojalaquellueva/TNRSbatch)), `WFO.match()`
of [WorldFlora](https://cran.r-project.org/package=WorldFlora) (Kindt
[2020](https://doi.org/10.1002/aps3.11388)), `name_backbone_checklist()`
of [rgbif](https://cran.r-project.org/package=rgbif), `gna_verifier()`
of [taxize](https://doi.org/10.32614/CRAN.package.taxize) (Chamberlain &
Szöcs [2013](https://f1000research.com/articles/2-191/v2)) or
[taxify](https://doi.org/10.32614/CRAN.package.taxify) (Colling
[2026](https://doi.org/10.32614/CRAN.package.taxify)), which matches
names offline against Darwin Core backbones, solve the first problem.
They answer the question *what is the correctly written, taxonomically
accepted name of this name?*: they parse a name, correct its spelling by
fuzzy matching, and return one accepted name mostly from global
checklists such as World Flora Online or the World Checklist of Vascular
Plants, with a score for the quality of the match. Santovito et
al. ([2026](https://doi.org/10.1016/j.ecoinf.2025.103543)) compare these
tools.

Classifying with an expert system needs in addition the answer to
another question: *does this plot record count for this taxon of the
expert system?* That needs three things the above mentioned tools do not
provide:

- **The taxonomy of the expert system.** An expert system is written for
  one concept of each taxon. The EUNIS expert system follows Euro+Med,
  like the European Vegetation Archive; a global checklist may lump or
  split the same taxa differently, so its accepted name can stand for a
  taxon of another extent.
- **Aggregates and the taxonomic hierarchy.** Expert systems often name
  aggregates (`aggr.`), which global checklists do not contain. A record
  of *Festuca ovina* aggr. is then matched to the species of the same
  name, a narrower taxon, or not at all. To decide whether a subspecies,
  a species or a synonym counts for an expert taxon, RESY needs to know
  which taxa lie within which.
- **Qualifiers that change the concept.** `aggr.`, `s. l.`, `s. str.`
  and `auct.` change which taxon a name refers to. A tool that drops
  them as noise turns a record of an aggregate into a record of a
  species.

EuroSL provides all three: it is built on Euro+Med PlantBase, adds the
aggregates, hybrids and synonyms that vegetation-plot data need, places
every taxon in a hierarchy, and has dated versions, so the expert system
can name the version it was written for. It is matched offline. Global
checklists are the better choice for data from several continents; for
European plots a continental list reflects the taxonomic tradition of
the data, aggregates included.

If the names in your data were already standardised with such a tool,
RESY can still match them; but give the names as they were recorded
where you can, so that no qualifier has been lost on the way.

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

In our case this is

    SECTION 1: Taxonomic backbone
    EuroSL https://eurosl.infinitenature.org 2026-11-24
    SECTION 1: End

or, in a JSON expert file, a `backbone` object with the same three
fields.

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

Each row is a name usage: `TaxonName` is a name, accepted or a synonym
(`SYNONYM`), and `TaxonConceptID` the taxon concept it refers to.
Synonyms share the `TaxonConceptID` of their accepted name.

## How names are matched

[`resy_check_taxonomy()`](https://florian-jansen.github.io/resy/reference/resy_check_taxonomy.md)
matches the names of a species table and reports, for each name, how it
was matched and which expert taxon it counts for. The following names
show the cases:

``` r

names <- data.frame(TaxonName = c(
  "Fagus sylvatica L.",       # with author citation
  "Fagus sylvatca",           # spelling error
  "Abies pectinata",          # synonym
  "Senecio fuchsii",          # synonym of a species in an aggregate
  "Festuca rubra agg.",       # an aggregate
  "Betula pendula/pubescens", # two species the recorder could not tell apart
  "Quercus cf. robur",        # uncertain determination
  "Quercus sp.",              # genus only, however, EUNIS uses the genus
  "Planta inventa"            # not in the backbone
))
checked <- resy_check_taxonomy(names, eunis)
checked[, c("scientificName", "backbone_concept", "TaxonConcept", "match", "status")]
#>             scientificName    backbone_concept             TaxonConcept
#> 1       Fagus sylvatica L.     Fagus sylvatica          Fagus sylvatica
#> 2           Fagus sylvatca     Fagus sylvatica          Fagus sylvatica
#> 3          Abies pectinata          Abies alba               Abies alba
#> 4          Senecio fuchsii      Senecio ovatus Senecio nemorensis aggr.
#> 5       Festuca rubra agg.  Festuca rubra agg.      Festuca rubra aggr.
#> 6 Betula pendula/pubescens Betula pendula agg.     Betula pendula aggr.
#> 7        Quercus cf. robur                <NA>                     <NA>
#> 8              Quercus sp.             Quercus                  Quercus
#> 9           Planta inventa                <NA>                     <NA>
#>         match                  status
#> 1       exact                 matched
#> 2       fuzzy                 matched
#> 3       exact                 matched
#> 4       exact                 matched
#> 5       exact                 matched
#> 6 combination                 matched
#> 7       exact uncertain_determination
#> 8       exact                 matched
#> 9        none               not_found
```

The columns hold one name and two taxon concepts for each record:

- `scientificName`: the name as it is written in your data, here in the
  column `TaxonName` of `names`. It is a name only; it does not say
  which taxon concept is meant.
- `backbone_concept`: the taxon concept of the backbone that the name
  was matched to, given by its accepted name. A synonym such as
  `Abies pectinata` gives `Abies alba`; `NA` when the name was not
  matched.
- `TaxonConcept`: the taxon concept of the expert system that the record
  counts for, under the name the expert system uses for it. It is the
  backbone concept itself or a concept above it: `Senecio fuchsii` is a
  synonym of `Senecio ovatus`, which the EUNIS expert system does not
  name; it counts for the aggregate the expert system does name,
  `Senecio nemorensis aggr.` `NA` when the record counts for no taxon of
  the expert system. `TaxonConceptID` gives the ID of this concept in
  the backbone.

[`resy_classify()`](https://florian-jansen.github.io/resy/reference/resy_classify.md)
keeps the names of your data in `TaxonName` of its result `res$obs` and
adds the concept each record counts for as `TaxonConcept` and
`TaxonConceptID`.

`match` says how the name was found in the backbone (`exact`, `simplify`
for a spelling variant, `fuzzy` for a typo, `none`), and `status`
whether it counts for an expert taxon (`matched`), is a name the expert
system does not use (`not_used`), or why it cannot be used (see [Names
that cannot be used](#names-that-cannot-be-used)).

RESY uses the matching of vegdata
([`vegdata::taxname.match()`](https://rdrr.io/pkg/vegdata/man/taxname.match.html),
version 2.0.0 or later), restricted to steps that keep the taxon
concept. Without vegdata, RESY matches names as written, without author
and as aggregate, with no correction of spelling.

| Name in the data | Matched? |
|----|----|
| with an author citation, e.g. `Fagus sylvatica L.` | yes, the author is removed |
| a spelling variant, e.g. `Fagus sylvaticus`, `Festuca rupicolla`, `Salix ×rubra` | yes, if it differs from a name of the backbone only by the rules of botanical Latin that vegdata applies ([`vegdata::taxname.simplify()`](https://rdrr.io/pkg/vegdata/man/taxname.simpl.html): gender endings, y and i, double letters, ph and f, hybrid sign) and the genus stays as written |
| a typo, e.g. `Fagus sylvatca` | yes, if it is one letter from a name of the same genus, and no other taxon of the genus is as close |
| a name close to another one, e.g. `Knautia ceretanica` (two letters from `Knautia ceretana`) | no: it is often the correct name of another taxon. It is reported as `spelling_unclear`, with the name it came near |
| a synonym, e.g. `Abies pectinata` | yes, to the accepted taxon |
| an aggregate, `agg.`, `aggr.`, `s. l.`, `sens. lat.` | only to an aggregate (or section) of the backbone, never to the species of the same name |
| `s. str.`, e.g. `Quercus robur s. str.` | no: authors draw the narrow sense differently, so RESY cannot tell whether it is the same taxon as the backbone species of that name. The name is reported as `concept unclear`; if you know that it is, remove `s. str.` from the name in your data |
| a planted taxon, e.g. `Fagus sylvatica (cult.)` | no: it counts only for an expert taxon written the same way |
| a misapplied name (`auct.`) | no: it does not name the concept of the plain name |
| an uncertain determination (`cf.`, `?`) | no: what it represents is unknown, so it is ignored |
| a related taxon (`aff.`), e.g. `Festuca aff. rubra` | to the taxon above the named one, here `Festuca rubra aggr.` |
| several taxa, written with `/`, `+` or `or`, e.g. `Juncus effusus/conglomeratus` | yes, to the lowest taxon of the backbone that contains all of them: an aggregate if there is one (here `Juncus effusus aggr.`), otherwise the genus (`Rumex crispus/obtusifolius` to `Rumex`), which counts only where the expert system names the genus |

Some decisions only you can make, so RESY leaves them to your data:

- **`cf.`** means *probably this taxon, but not verified*; if you accept
  the determination, remove `cf.` or write the aggregate the taxon
  belongs to.
- **An exact match can still be the wrong concept.** A record of
  `Festuca ovina` is matched to the species in the narrow sense, which
  is what the name means in EuroSL. If the surveyor used the name for
  the whole aggregate, as many older floras do, write
  `Festuca ovina agg.` in your data. No matching can detect this; it
  depends on the flora a dataset was recorded with.

## Which expert taxon a plot taxon counts for

A plot taxon counts for an expert taxon when the backbone places it at
or below that taxon: a synonym counts for its accepted taxon, a
subspecies for its species, a species for its aggregate, and a species
for its genus where the expert system names a genus. When the expert
system names several taxa above a plot taxon, for example a species and
its aggregate, the plot taxon counts as the closest one, and a species
group that holds the aggregate also counts the species. Each plot record
therefore counts once in each species group.

![Diagram: in EuroSL the genus Festuca contains Festuca rubra aggr.,
which contains the species Festuca rubra, Festuca nigrescens (synonym
Festuca rubra subsp. commutata) and Festuca microphylla (synonym Festuca
rubra subsp. microphylla). EUNIS names the aggregate and Festuca
microphylla. Each plot record is first matched to a backbone concept:
Festuca rubra L. to Festuca rubra (or, read in the wide sense, to the
aggregate), Festuca rubra subsp. commutata to Festuca nigrescens,
Festuca rubra subsp. microphylla to Festuca microphylla. From there it
counts up the tree: Festuca rubra and Festuca nigrescens count for the
aggregate, Festuca microphylla for itself. The aggregate does not count
for Festuca microphylla below it.](figures/taxon-counts.svg)

How the Festuca rubra records of the example plots count for the taxa
EUNIS names. Each record is matched to a backbone concept
(`backbone_concept`) and counts for the closest expert taxon at or above
it (`TaxonConcept`), never for a narrower one.

The name *Festuca rubra* shows why a name alone does not tell the extent
of a taxon. EuroSL, following Euro+Med, divides *Festuca rubra* aggr.
into several species, among them *F. rubra* in the narrow sense, *F.
nigrescens* and *F. microphylla*; many floras treat the latter two as
subspecies of *F. rubra*, so a record of `Festuca rubra L.` may mean the
species or the whole aggregate. The example plots hold all of these
names. EUNIS names the aggregate and *F. microphylla*, so the records
count as follows:

- `Festuca rubra L.` is matched to the species in the narrow sense and
  counts for the aggregate. Either reading of the name gives the same
  result here, because EUNIS does not name the narrow species.
- `Festuca rubra subsp. commutata` is a synonym of *F. nigrescens*,
  which EUNIS does not name; it counts for the aggregate as well.
- `Festuca rubra subsp. microphylla` is a synonym of *F. microphylla*
  and counts for it, the closest expert taxon, not for *F. rubra* as its
  name suggests. A species group that holds the aggregate counts it too.
- A record of `Festuca rubra L.` meant in the wide sense may include *F.
  microphylla*, but it does not count for it: a record of a broader
  taxon says nothing about a narrower expert taxon.

Matching the names as strings would give each of the three records a
different answer, depending on whether the tool keeps the subspecies,
cuts the name to the binomial *Festuca rubra*, or looks up the synonym.

The classification of the example plots (Calbi et al. in prep.) shows
the matching in `res$taxon_resolution`:

``` r

species <- utils::read.csv(
  system.file("extdata", "data_example_species.csv", package = "RESY")
)
header <- data.frame(PlotObservationID = unique(species$PlotObservationID))
res <- resy_classify(species, header, expert = eunis, mc = 1L)
head(res$taxon_resolution[, c("scientificName", "TaxonConcept", "status")])
#>                                         scientificName
#> 1                     Dryopteris filix-mas (L.) Schott
#> 2                Cephalanthera longifolia (L.) Fritsch
#> 3                               Prenanthes purpurea L.
#> 4                                  Anemone nemorosa L.
#> 5 Epipactis helleborine (L.) Crantz subsp. helleborine
#> 6                 Sorbus aucuparia L. subsp. aucuparia
#>                  TaxonConcept  status
#> 1  Dryopteris filix-mas aggr. matched
#> 2    Cephalanthera longifolia matched
#> 3         Prenanthes purpurea matched
#> 4            Anemone nemorosa matched
#> 5 Epipactis helleborine aggr. matched
#> 6            Sorbus aucuparia matched
head(res$obs[, c("PlotObservationID", "TaxonName", "TaxonConcept")])
#>    PlotObservationID                                            TaxonName
#>               <char>                                               <char>
#> 1:              HU32                     Dryopteris filix-mas (L.) Schott
#> 2:              HU32                Cephalanthera longifolia (L.) Fritsch
#> 3:              HU32                               Prenanthes purpurea L.
#> 4:              HU32                                  Anemone nemorosa L.
#> 5:              HU32 Epipactis helleborine (L.) Crantz subsp. helleborine
#> 6:              HU32                 Sorbus aucuparia L. subsp. aucuparia
#>                   TaxonConcept
#>                         <char>
#> 1:  Dryopteris filix-mas aggr.
#> 2:    Cephalanthera longifolia
#> 3:         Prenanthes purpurea
#> 4:            Anemone nemorosa
#> 5: Epipactis helleborine aggr.
#> 6:            Sorbus aucuparia
```

## Name matching and concept mapping

A name in the plot data becomes a taxon of the expert system in three
steps:

1.  **Name matching** answers *which name of the backbone does this name
    stand for?* It removes the author citation, checks and corrects the
    spelling and follows a synonym to the accepted name. Every name has
    to pass this step, and it is what name resolution tools do against
    their checklist. It deals with names only.
2.  **Concept assignment** answers *which taxon concept of the backbone
    does the name mean?* The backbone is a closed list of taxon
    concepts, each with a defined extent, that is, a defined set of
    populations. A name can be matched without doubt and still leave
    open which of these concepts is meant, because the same name has
    been used for taxa of different extent. The name itself does not
    tell. Only the context, the other names used in the same survey or
    dataset, or explicit knowledge of how the name was used, for example
    the flora the surveyors followed, can decide. RESY assigns the
    concept the backbone gives the name; a wider reading has to be
    written into the data (`agg.`, `s. l.`). The result is
    `backbone_concept`, named by the accepted name of the concept.
3.  **Counting for an expert taxon** follows the hierarchy of the
    backbone from the assigned concept up to the closest taxon the
    expert system names. Once the concept is fixed, this step is
    unambiguous. The result is `TaxonConcept`.

In the example plots, name matching changes many names, and many records
count for a broader taxon than the one they were matched to:

``` r

chk <- resy_check_taxonomy(species, eunis)
as_written <- vegdata::taxname.removeAuthors(chk$scientificName)
renamed <- !is.na(chk$backbone_concept) & chk$backbone_concept != as_written
broader <- !is.na(chk$TaxonConcept) & !is.na(chk$backbone_concept) &
  chk$TaxonConcept != chk$backbone_concept
c(names = nrow(chk),
  renamed_by_name_matching = sum(renamed),
  counted_for_broader_expert_taxon = sum(broader),
  both = sum(renamed & broader))
#>                            names         renamed_by_name_matching 
#>                             1009                              182 
#> counted_for_broader_expert_taxon                             both 
#>                              164                               43
```

Some of them show what each step does:

``` r

examples <- c("Bromus erectus Huds.", "Tamus communis L.",
              "Galactites tomentosa Moench",
              "Luzula multiflora (Ehrh.) Lej.",
              "Acer obtusatum Waldst. & Kit. ex Willd.",
              "Rubus fruticosus L., nom. amb.", "Lonicera japonica Thunb.")
two_steps <- chk[match(examples, chk$scientificName),
                 c("scientificName", "backbone_concept", "match", "TaxonConcept")]
rownames(two_steps) <- NULL
two_steps
#>                            scientificName      backbone_concept    match
#> 1                    Bromus erectus Huds.      Bromopsis erecta    exact
#> 2                       Tamus communis L.    Dioscorea communis    exact
#> 3             Galactites tomentosa Moench Galactites tomentosus simplify
#> 4          Luzula multiflora (Ehrh.) Lej.     Luzula multiflora    exact
#> 5 Acer obtusatum Waldst. & Kit. ex Willd.        Acer obtusatum    exact
#> 6          Rubus fruticosus L., nom. amb.        Rubus plicatus    exact
#> 7                Lonicera japonica Thunb.     Lonicera japonica    exact
#>              TaxonConcept
#> 1        Bromopsis erecta
#> 2      Dioscorea communis
#> 3   Galactites tomentosus
#> 4 Luzula campestris aggr.
#> 5       Acer opalus aggr.
#> 6       Rubus sect. Rubus
#> 7                Lonicera
```

- **A new name, the same taxon.** `Bromus erectus`, `Tamus communis` and
  the spelling variant `Galactites tomentosa` are names of taxa that
  EuroSL accepts under another name. Name matching finds that name, the
  concept is not in doubt, and the expert system names the taxon itself.
  A name resolution tool does the same, although a global checklist may
  accept yet another name.
- **The same name, counted for a broader taxon.** `Luzula multiflora`
  and `Acer obtusatum` pass name matching unchanged, as correctly
  spelled accepted names. EUNIS names the aggregates they belong to,
  `Luzula campestris aggr.` and `Acer opalus aggr.`, not the species, so
  the records count for these. Only the hierarchy of the backbone makes
  the connection; with the matched name alone, the records would count
  for no taxon of the expert system.
- **A name of unclear extent.** `Rubus fruticosus L.` is an ambiguous
  name. Name matching takes it to the species its type belongs to,
  `Rubus plicatus`, but most surveyors use the name for the whole
  aggregate. Here the difference does not matter, because EUNIS names
  `Rubus sect. Rubus`, which holds both; had EUNIS named
  `Rubus plicatus`, the record would count for it, whatever the surveyor
  meant. Write `Rubus fruticosus agg.` in your data when you mean the
  aggregate.
- **A genus in a species group** stands for all its species. EUNIS names
  the genus `Lonicera` among the shrubs, so `Lonicera japonica`, a
  climber, counts as a shrub. In one of the example plots, a reed bed
  with 15% of this species, the shrub cover keeps the plot out of the
  reed bed types.

The *Festuca rubra* records of the figure above show how context can
decide which concept a name means. Some plots of the example data record
*F. rubra* subsp. *commutata* (*F. nigrescens*) and *F. microphylla*;
others only `Festuca rubra L.`:

``` r

fest <- species[grepl("^Festuca (rubra|nigrescens|microphylla)",
                      species$scientificName), ]
fest$name <- vegdata::taxname.removeAuthors(fest$scientificName)
table(tapply(fest$name, fest$PlotObservationID,
             function(x) paste(sort(unique(x)), collapse = " + ")))
#> 
#>                                  Festuca microphylla 
#>                                                    4 
#> Festuca microphylla + Festuca rubra subsp. commutata 
#>                                                    1 
#>                                   Festuca nigrescens 
#>                                                    1 
#>                                        Festuca rubra 
#>                                                    9 
#>                       Festuca rubra subsp. commutata 
#>                                                   12 
#>                     Festuca rubra subsp. microphylla 
#>                                                    1
```

`Festuca rubra` never occurs in a plot together with one of the narrower
taxa. Where a survey distinguishes them elsewhere, `Festuca rubra` in
that survey most likely means the species in the narrow sense; where a
survey never does, it may mean the aggregate. The example data do not
say which plots come from which survey, so the question stays open here;
with your own data, check the names of each dataset or the flora it was
recorded with.

Name matching can be done with any reference list, global or regional.
Assigning the concept needs knowledge of the data. Counting for an
expert taxon needs a backbone that has the taxa of the expert system,
aggregates included, and their place in a hierarchy; this is why the
expert system declares its backbone.

## Names that cannot be used

[`summary()`](https://rspatial.github.io/terra/reference/summary.html)
lists the names that do not count for any expert taxon although they
might, in two parts:

``` r

summary(res$taxon_resolution)
#> 1009 names checked: 975 matched (96.6%), 34 not matched (3.4%).
#> 
#> Potentially important (12):
#>   broader than expert taxon (1): Salix cinerea L.
#>   concept unclear (1): Alchemilla saxatilis (group)
#>   misapplied name (1): Valantia hispida auct. Fl. Tosc., non L.
#>   not found (3): Odontites rubra (Baumg.) Opiz, Rubus glandulosus Bellardi,
#>     Tanacetum corymbosum (L.) Sch.Bip. var. tenuifolium (Willd.) Briq. et Cavill.
#>   spelling unclear (6): Artemisia caerulescens L. var. palmata (Lam.) Fiori,
#>     Cerastium arvense L. var. etruscum Fiori, Hieracium sylvaticum (L.) L.,
#>     Juniperus communis L. subsp. saxatilis (Pall.) A.E.Murray,
#>     Melica minuta L. var. arrecta (Kuntze) Fiori,
#>     Thymus striatus Vahl var. ophioliticus (Lac.) Fiori
#> 
#> Probably unimportant (22):
#>   coarse rank (22): Allium sp., Anthoxanthum sp., Asparagus sp., Carex sp.,
#>     Cirsium sp., Crocus sp., Cuscuta sp., Dianthus sp., Festuca sp., Galium sp.,
#>     Hieracium sp., Linaria sp., Medicago sp., Odontites sp., Orchis sp.,
#>     Potentilla sp., Rubus sp., Taraxacum sp., Tragopogon sp., Trifolium sp.,
#>     Vicia sp., Viola sp.
```

The names the backbone does not hold at all have the status `not_found`:

``` r

tr <- res$taxon_resolution
tr[tr$status == "not_found", c("scientificName", "reason")]
#>                                                                    scientificName
#> 548                                                    Rubus glandulosus Bellardi
#> 652                                                 Odontites rubra (Baumg.) Opiz
#> 664 Tanacetum corymbosum (L.) Sch.Bip. var. tenuifolium (Willd.) Briq. et Cavill.
#>                                                   reason
#> 548 not in the backbone; genus used by the expert system
#> 652 not in the backbone; genus used by the expert system
#> 664 not in the backbone; genus used by the expert system
```

**Potentially important** names may change a classification:

- `not found` with a genus the expert system uses: check the spelling,
  or whether the taxon is in the backbone under another name.
- `broader than expert taxon`: the record is of a taxon broader than the
  one the expert system names; determine it more precisely if possible.
- `expert taxon not in backbone`: the expert system names a taxon that
  the backbone lacks, so the records of this species cannot count for
  it. This is for the authors of the expert system and of the backbone
  to resolve. An aggregate that the backbone lacks, where it has the
  species of the same name, is no such case: the records of that species
  and the taxa below it count for the aggregate (for example a record of
  `Hedera helix L.` for an expert taxon `Hedera helix agg.` where the
  backbone has only the species); records of the other species the
  aggregate may include do not.
- `concept unclear`: the rank of the name is clear, but not the extent
  of the taxon meant: an aggregate that the backbone does not have, or
  an `s. str.` name.

**Probably unimportant** names cannot affect the rules: records
determined only to genus or a higher rank, uncertain determinations, and
names of genera the expert system does not use.

Names the backbone knows but the expert system does not use (`not_used`)
are no problem: like all records, they count for the total cover and the
number of species of a plot.

The table of
[`resy_check_taxonomy()`](https://florian-jansen.github.io/resy/reference/resy_check_taxonomy.md)
relates every name as submitted to the backbone concept it was matched
to and the expert taxon concept it counts for. RESY does not change the
names in your data; the result of
[`resy_classify()`](https://florian-jansen.github.io/resy/reference/resy_classify.md)
holds them in `TaxonName` next to their `TaxonConcept`. Keep the table
together with the name and version of the backbone (`eunis$backbone`) as
the record of how the names were harmonised: backbones change between
versions, and the same name may be matched differently a year later.

## References

Berendsohn WG ([1995](https://doi.org/10.2307/1222443)) The concept of
“potential taxa” in databases. – *Taxon* 44, 207–212.
<https://doi.org/10.2307/1222443>

Boyle B, Hopkins N, Lu Z, Raygoza Garay JA, Mozzherin D, Rees T, Matasci
N, Narro ML, Piel WH, Mckay SJ, Lowry S, Freeland C, Peet RK, Enquist BJ
([2013](https://doi.org/10.1186/1471-2105-14-16)) The taxonomic name
resolution service: an online tool for automated standardization of
plant names. – *BMC Bioinformatics* 14, 16.
<https://doi.org/10.1186/1471-2105-14-16>

Calbi M, Tordoni E, Viciani D, Muganai M (in prep.) Protection status
and habitat type drive species pool completeness in a Mediterranean
biodiversity hotspot.

Chamberlain S, Szöcs E
([2013](https://f1000research.com/articles/2-191/v2)) taxize: taxonomic
search and retrieval in R. – *F1000Research* 2, 191.
<https://f1000research.com/articles/2-191/v2>

Chytrý M, Tichý L, Hennekens SM, Knollová I et
al. ([2020](https://doi.org/10.1111/avsc.12519)) EUNIS Habitat
Classification: expert system, characteristic species combinations and
distribution maps of European habitats. – *Applied Vegetation Science*
23, 648–675. <https://doi.org/10.1111/avsc.12519>

Colling G ([2026](https://doi.org/10.32614/CRAN.package.taxify)) taxify:
Offline Taxonomic Name Matching Against Darwin Core Backbones. – R
package version 0.7.1. <https://doi.org/10.32614/CRAN.package.taxify>

Euro+Med (2006+) Euro+Med PlantBase – the information resource for
Euro-Mediterranean plant diversity. <https://europlusmed.org>

Jansen F, Dengler J
([2010](https://doi.org/10.1111/j.1654-1103.2010.01209.x)) Plant names
in vegetation databases – a neglected source of bias. – *Journal of
Vegetation Science* 21, 1179–1186.
<https://doi.org/10.1111/j.1654-1103.2010.01209.x>

Kindt R ([2020](https://doi.org/10.1002/aps3.11388)) WorldFlora: An R
package for exact and fuzzy matching of plant names against the World
Flora Online taxonomic backbone data. – *Applications in Plant Sciences*
8, e11388. <https://doi.org/10.1002/aps3.11388>

Santovito D, Chiarucci A, Rocchini D, Santi E et
al. ([2026](https://doi.org/10.1016/j.ecoinf.2025.103543)) Bridging
biodiversity gaps: Assessing R tools for harmonising vascular plant
records. – *Ecological Informatics* 93, 103543.
<https://doi.org/10.1016/j.ecoinf.2025.103543>
