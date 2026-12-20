# Resources downloaded on demand

Files RESY needs but does not ship, to keep the package small. getaca
downloads each on first use, checks its SHA-256 and caches it. They are
declared in `resources.csv`, from which `data-raw/build_registry.R` adds them
to the getaca registry (`inst/getaca/registry.rds`). The URLs point to this
folder on the `main` branch, so a file must be pushed before the registry
that names it is released.

A published file is never changed: getaca refuses bytes that differ from the
declared SHA-256. A new state of a file is a new row with a new version.

- `europe_resolution_1_epsg25832.rds`: European countries (Eurostat GISCO NUTS
  level 0) at 1:1 million in EPSG:25832, the layer `resy_harmonize_eunis()`
  sets `Country` from. Built by `data-raw/simplify_gis.R` and
  `data-raw/build_geometry.R`.
