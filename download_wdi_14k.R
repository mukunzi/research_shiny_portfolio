user_lib <- Sys.getenv("R_LIBS_USER")
.libPaths(c(user_lib, .libPaths()))

library(WDI)
library(dplyr)
library(purrr)

indicators <- c(
  homicide_total        = "VC.IHR.PSRC.P5",
  homicide_female       = "VC.IHR.PSRC.FE.P5",
  homicide_male         = "VC.IHR.PSRC.MA.P5",
  womens_legal_index    = "SG.LAW.INDX",
  adolescent_fertility  = "SP.ADO.TFRT",
  maternal_mortality    = "SH.STA.MMRT",
  youth_unemp           = "SL.UEM.1524.ZS",
  female_youth_unemp    = "SL.UEM.1524.FE.ZS",
  sec_enrollment        = "SE.SEC.ENRR",
  female_sec_enrollment = "SE.SEC.ENRR.FE",
  gdp_per_capita        = "NY.GDP.PCAP.KD",
  urban_pct             = "SP.URB.TOTL.IN.ZS"
)

fetch_one <- function(code, clean_name) {
  message("Fetching: ", clean_name, " (", code, ") ...")
  tryCatch({
    df_sub <- WDI(country = "all", indicator = code, start = 1960, end = 2024, extra = FALSE)
    names(df_sub)[names(df_sub) == code] <- clean_name
    df_sub %>% select(iso2c, iso3c, country, year, all_of(clean_name))
  }, error = function(e) {
    message("  -> Skipped ", clean_name, " (API temporarily unavailable)")
    NULL
  })
}

# Download all available indicators and merge by country-year
fetched_list <- imap(indicators, fetch_one) %>% compact()
merged_df <- reduce(fetched_list, full_join, by = c("iso2c", "iso3c", "country", "year"))

# Add country metadata (region, income, capital, longitude, latitude)
meta <- WDI::WDI_data$country %>%
  select(iso3c, region, income, capital, longitude, latitude) %>%
  filter(region != "Aggregates", !is.na(region))

intl_df <- merged_df %>%
  inner_join(meta, by = "iso3c") %>%
  arrange(country, year)

saveRDS(intl_df, "intl_violence_safety_14k.rds")
cat("SUCCESS! Saved intl_violence_safety_14k.rds with", nrow(intl_df), "rows and", ncol(intl_df), "variables!\n")
