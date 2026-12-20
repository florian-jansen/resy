# The current EuroSL from https://eurosl.infinitenature.org/downloads/, kept in
# the user cache under its version (the date of the build). Returns the path to
# the SQLite file. Sourced by the build scripts in data-raw.
eurosl_latest <- function(url = "https://eurosl.infinitenature.org/EuroSL/latest/EuroSL.sqlite.gz") {
  dir <- tools::R_user_dir("RESY", "cache")
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  gz <- tempfile(fileext = ".sqlite.gz")
  utils::download.file(url, gz, mode = "wb", quiet = TRUE)
  tmp <- tempfile(fileext = ".sqlite")
  writeBin(memDecompress(readBin(gz, "raw", file.size(gz)), "gzip"), tmp)
  con <- DBI::dbConnect(RSQLite::SQLite(), tmp)
  version <- DBI::dbGetQuery(con, "SELECT * FROM Version")[[1L]][1L]
  DBI::dbDisconnect(con)
  path <- file.path(dir, paste0("EuroSL-", version, ".sqlite"))
  file.copy(tmp, path, overwrite = TRUE)
  message("EuroSL ", version, " from ", url, " -> ", path)
  path
}
