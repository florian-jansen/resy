# Download a taxonomic backbone

**\[experimental\]** Downloads the whole of a taxonomic backbone (for
EUNIS: EuroSL) into RESY's data folder, where
[`resy_classify()`](https://florian-jansen.github.io/resy/reference/resy_classify.md)
and
[`resy_backbone()`](https://florian-jansen.github.io/resy/reference/resy_backbone.md)
find it. RESY ships the release of EuroSL its expert systems declare;
use this to work with a newer release.

## Usage

``` r
resy_download_backbone(name = "EuroSL", url = .resy_backbone_sources[[name]])
```

## Arguments

- name:

  Name of the backbone, e.g. `"EuroSL"`.

- url:

  Where to download it from; by default the published file of the
  backbone.

## Value

The path of the downloaded file, invisibly.

## See also

[`resy_backbone()`](https://florian-jansen.github.io/resy/reference/resy_backbone.md)

## Examples

``` r
if (FALSE) { # \dontrun{
resy_download_backbone("EuroSL")
} # }
```
