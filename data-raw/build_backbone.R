# Build inst/extdata/backbone/EuroSL_<version>.csv.xz: the whole of EuroSL in
# the columns RESY reads, so that the bundled expert systems classify without
# a download. resy_download_backbone() fetches newer releases into the user's
# data folder, where they take precedence.
#
# Input: the EuroSL SQLite file (https://eurosl.infinitenature.org/downloads/),
# unpacked, given as the first argument or the environment variable
# RESY_EUROSL.
#
# Run from the package root: Rscript --no-init-file data-raw/build_backbone.R <EuroSL.sqlite>

args <- commandArgs(trailingOnly = TRUE)
eurosl <- if (length(args)) args[1L] else Sys.getenv("RESY_EUROSL")
stopifnot(nzchar(eurosl), file.exists(eurosl))

con <- DBI::dbConnect(RSQLite::SQLite(), eurosl)
full <- DBI::dbReadTable(con, "EuroSL")
release <- DBI::dbReadTable(con, "Version")[[1L]][1L]
DBI::dbDisconnect(con)

cols <- c("TaxonUsageID", "TaxonName", "status", "TaxonConceptID", "TaxonRank",
          "parentTaxonID", "EditStatus")
full <- full[order(full$TaxonUsageID), cols]
version <- unique(sub("^version ", "", full$EditStatus[grepl("^version ", full$EditStatus)]))
stopifnot(length(version) == 1L, identical(version, as.character(release)))

dir <- file.path("inst", "extdata", "backbone")
dir.create(dir, recursive = TRUE, showWarnings = FALSE)
unlink(list.files(dir, pattern = "^EuroSL_.*\\.csv\\.xz$", full.names = TRUE))
out <- file.path(dir, paste0("EuroSL_", version, ".csv.xz"))
con <- xzfile(out, "wb", compression = 9L)
utils::write.csv(full, con, row.names = FALSE, na = "", fileEncoding = "UTF-8")
close(con)
message(out, ": ", nrow(full), " names, ", round(file.size(out) / 1e6, 2), " MB")
