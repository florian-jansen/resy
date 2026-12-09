utils::globalVariables(c(
  # data.table columns used inside the solver and resy_candidates()
  ".SD", "Cover_Perc", "TaxonName", "PlotObservationID",
  "priority_rank", "plot_id", "type",
  ".N", "k", "row", "plot", "t", "q", "v",
  # data.table columns of a backbone read in either layout
  "SYNONYM", "status", "taxonRank", "TaxonRank", "parentTaxonConceptID",
  "parentTaxonID",
  # data.table columns of the fuzzy taxon matching
  "epi", "prev", "next_epi", "hyb", "rank", "id", "d_genus", "d_phon", "f", "i.f",
  "concept", "i.concept", "s", "ns", "co", "i.co", "f_c", "f_s", "L", "i.cooc",
  "cooc_own", "outside", "u", "p", "exact_phon"
))
