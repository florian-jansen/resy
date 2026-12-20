utils::globalVariables(c(
  # data.table columns used inside the solver and resy_candidates()
  ".SD", "Cover_Perc", "TaxonName", "PlotObservationID",
  "priority_rank", "plot_id", "type",
  ".N", "k", "row", "plot", "t", "q", "v",
  # data.table columns of a backbone read in either layout
  "SYNONYM", "status", "taxonRank", "TaxonRank", "parentTaxonConceptID",
  "parentTaxonID"
))
