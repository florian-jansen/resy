# RESY: rule-based expert classification of vegetation plots

RESY assigns vegetation plots to vegetation or habitat types with
formalised expert systems: rule sets that combine indicator species
groups, species covers and plot header data (for example ecoregion,
country or coast) into membership formulas. The EUNIS-ESy expert system
for European EUNIS habitat types (Chytrý et al. 2020) ships with the
package, and any other system in the ESy `.txt` or `.json` format can be
added.

## Workflow

1.  Pick an expert system:
    [`resy_available_classifications()`](https://florian-jansen.github.io/resy/reference/resy_available_classifications.md)
    lists the shipped ones,
    [`resy_add_classification()`](https://florian-jansen.github.io/resy/reference/resy_add_classification.md)
    stores your own, and
    [`resy_load_expert()`](https://florian-jansen.github.io/resy/reference/resy_load_expert.md)
    loads one.

2.  Prepare the plot data:
    [`resy_check_taxonomy()`](https://florian-jansen.github.io/resy/reference/resy_check_taxonomy.md)
    matches the species names to the taxonomic backbone of the expert
    system
    ([`resy_backbone()`](https://florian-jansen.github.io/resy/reference/resy_backbone.md)),
    and
    [`resy_harmonize_eunis()`](https://florian-jansen.github.io/resy/reference/resy_harmonize_eunis.md)
    adds the header columns EUNIS-ESy needs.

3.  Classify with
    [`resy_classify()`](https://florian-jansen.github.io/resy/reference/resy_classify.md).

4.  Inspect the result:
    [`resy_candidates()`](https://florian-jansen.github.io/resy/reference/resy_candidates.md)
    lists the candidate types per plot,
    [`resy_eval_plot()`](https://florian-jansen.github.io/resy/reference/resy_eval_plot.md)
    shows why a plot matched, and
    [`resy_expert_tree()`](https://florian-jansen.github.io/resy/reference/resy_expert_tree.md)
    shows the type hierarchy.

## References

Chytrý M, Tichý L, Hennekens SM et al. (2020) EUNIS Habitat
Classification: expert system, characteristic species combinations and
distribution maps of European habitats. *Applied Vegetation Science* 23,
648-675. [doi:10.1111/avsc.12519](https://doi.org/10.1111/avsc.12519)

## See also

Useful links:

- <https://florian-jansen.github.io/resy/>

- <https://github.com/florian-jansen/resy>

- Report bugs at <https://github.com/florian-jansen/resy/issues>

## Author

**Maintainer**: Florian Jansen <florian.jansen@uni-rostock.de>
([ORCID](https://orcid.org/0000-0002-0331-5185)) \[copyright holder\]

Authors:

- Florian Jansen <florian.jansen@uni-rostock.de>
  ([ORCID](https://orcid.org/0000-0002-0331-5185)) \[copyright holder\]

- Markus Bauer <markus1.bauer@tum.de>
  ([ORCID](https://orcid.org/0000-0001-5372-4174))

- Mariasole Calbi <mariasolecalby@gmail.com>
  ([ORCID](https://orcid.org/0000-0001-6018-4022))

- Gilles Colling <gilles.colling051@gmail.com>
  ([ORCID](https://orcid.org/0000-0003-3070-6066))

## Examples

``` r
resy_available_classifications()[, c("scheme", "version")]
#>          scheme           version
#> 1 Apennine-test        2026-06-27
#> 2 Apennine-test 2026-06-27-EuroSL
#> 3 Apennine-test        2026-11-25
#> 4         EUNIS        2020-06-08
#> 5         EUNIS        2021-06-01
#> 6         EUNIS        2025-10-03
#> 7         EUNIS 2025-10-03-EuroSL

parsed <- resy_load_expert(scheme = "Apennine-test")
parsed$vegtype.formula.names
#>  [1] "F     Forest"                              
#>  [2] "W     Wetland and water"                   
#>  [3] "N     Non-forest"                          
#>  [4] "FB    Beech-fir montane forest"            
#>  [5] "FF    Beech and fir forest"                
#>  [6] "FC    Chestnut forest"                     
#>  [7] "FQ    Thermophilous deciduous forest"      
#>  [8] "FI    Holm oak forest"                     
#>  [9] "FR    Riparian forest"                     
#> [10] "NG    Nardus acidic grassland"             
#> [11] "NS    Sub-Mediterranean scrub and woodland"
#> [12] "NA    Ampelodesmos grassland"              
#> [13] "NB    Dry grassland"                       
#> [14] "NT    Mediterranean annual grassland"      
#> [15] "NH    Heath and maquis"                    
#> [16] "ND    Coastal dunes"                       
#> [17] "WA    Open water"                          
#> [18] "WM    Marsh and tall herb vegetation"      
#> [19] "WS    Saltmarsh"                           
```
