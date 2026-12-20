# Without the country borders at 1:1 million (during R CMD check getaca does
# not download them), the tests set countries from the shipped borders at
# 1:60 million, chosen explicitly, so that resy_harmonize_eunis() does not warn
# about the fallback. Tests that need the 1:1 million borders skip
# (skip_without_country_borders_1m()).
if (!country_borders_1m()) {
  withr::local_options(resy.country_borders = "60M", .local_envir = teardown_env())
}
