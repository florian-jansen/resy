# Load the taxonomic backbone of an expert system

**\[experimental\]** Reads the taxonomic reference list that an expert
system declares in Section 1 (for EUNIS: EuroSL).

Where the list comes from, in order:

1.  `source`, if given: a path to an SQLite file holding the list in a
    table named after the backbone, a (compressed) CSV file, or a data
    frame with the list;

2.  the option `resy.backbone` (same forms), e.g.
    `options(resy.backbone = "~/EuroSL.sqlite")`;

3.  a release downloaded with
    [`resy_download_backbone()`](https://florian-jansen.github.io/resy/reference/resy_download_backbone.md),
    or the release that ships with RESY; the version the expert system
    declares comes first.

A list in the EuroSL layout (columns `TaxonUsageID`, `TaxonName`,
`status`, `TaxonConceptID`, `TaxonRank`, `parentTaxonID`) and a list
standardised by the vegdata package are both read. The list is read once
per session; a list read from a file is also kept in RESY's cache
directory (see
[`resy_load_expert()`](https://florian-jansen.github.io/resy/reference/resy_load_expert.md))
for later sessions.

## Usage

``` r
resy_backbone(expert, source = getOption("resy.backbone"))
```

## Arguments

- expert:

  A `resy_parsed_expert` (from
  [`resy_load_expert()`](https://florian-jansen.github.io/resy/reference/resy_load_expert.md))
  declaring a backbone, or the backbone name (e.g. `"EuroSL"`).

- source:

  Optional path to an SQLite or CSV file, or a data frame; see above.

## Value

A `data.table` with one row per name of the reference list (columns
`TaxonUsageID`, `TaxonName`, `TaxonConceptID`, `SYNONYM`, `taxonRank`,
`parentTaxonConceptID`).

## See also

[`resy_download_backbone()`](https://florian-jansen.github.io/resy/reference/resy_download_backbone.md),
[`resy_check_taxonomy()`](https://florian-jansen.github.io/resy/reference/resy_check_taxonomy.md),
[`resy_classify()`](https://florian-jansen.github.io/resy/reference/resy_classify.md)

## Examples

``` r
bb <- resy_backbone("EuroSL")
nrow(bb)
#> [1] 158173
```
