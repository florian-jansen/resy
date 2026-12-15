# Which expert system and taxonomic backbone produced a result

**\[experimental\]** Reports the expert-system release a parsed expert
system or a classification result rests on, so it can be stored next to
the result or cited: the scheme and version, the file that was read, the
MD5 checksum of its content, the DOI of the published release, and
whether the file is byte-identical to the published `.txt`. For an
expert system with a taxonomic backbone, the backbone it declares (name,
URL, version) is added, and for a classification result also the version
of the backbone that was actually used.

## Usage

``` r
resy_provenance(x)
```

## Arguments

- x:

  A `resy_parsed_expert` from
  [`resy_load_expert()`](https://florian-jansen.github.io/resy/reference/resy_load_expert.md)
  or a `resy_result` from
  [`resy_classify()`](https://florian-jansen.github.io/resy/reference/resy_classify.md).

## Value

A one-row data frame with columns `scheme`, `version`, `expert_file`,
`expert_md5`, `release_doi`, `identical_to_release`, `backbone`,
`backbone_url`, `backbone_version`, `backbone_version_used` and
`resy_version`. `identical_to_release` is `NA` when no published release
of that scheme and version is known (for example a user's own system);
the `backbone*` columns are `NA` for an expert system without a backbone
(`backbone_version_used` also for a parsed expert system).

## See also

[`resy_load_expert()`](https://florian-jansen.github.io/resy/reference/resy_load_expert.md),
[`resy_classify()`](https://florian-jansen.github.io/resy/reference/resy_classify.md)

## Examples

``` r
resy_provenance(resy_load_expert(scheme = "EUNIS", version = "2021-06-01"))
#>   scheme    version   expert_file                       expert_md5
#> 1  EUNIS 2021-06-01 expert.txt.xz 775ea4542b1ef7a7ea23e9f1dac01bc6
#>              release_doi identical_to_release backbone backbone_url
#> 1 10.5281/zenodo.4812736                 TRUE     <NA>         <NA>
#>   backbone_version backbone_version_used resy_version
#> 1             <NA>                  <NA>          0.3
```
