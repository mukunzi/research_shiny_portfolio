# Global Violence, Gender Parity & Youth Vulnerability Explorer

**Author:** Olivier Mukunzi  
**ORCID:** [0009-0000-1412-8900](https://orcid.org)  
**Related Publication:** [Mukunzi, O. (2026). *Entrepreneurial Attitudes, Fear of Failure, and Youth TEA*. Zenodo](https://doi.org)  
**Tech Stack:** R (v4.6.2), Shiny, `bslib` (Google Material Design), `highcharter`, `gt`, `tidyverse`, `WDI`

---

## 1. Purpose & Design Philosophy
This interactive R Shiny application translates longitudinal international data (**14,105 country-year observations across 20 variables**) into accessible, decision-ready visualizations for researchers, program staff, partners, and funders. 

Built to align with rigorous violence-prevention evaluation standards (*"Does it work? How, for whom, and in what settings?"*), the dashboard balances exploratory flexibility with statistical safeguards:
* **Designed for Non-Technical Audiences:** Uses sensible global defaults, plain-language labels, and Google Material Design (`Roboto` typography and `hc_theme_google()` styling) to prevent visual clutter.
* **Honest Presentation of Uncertainty & Scope:** Displays 95% confidence intervals around regression estimates and explicitly separates exploratory associations from causal claims.
* **Statistical Disclosure & Privacy Protection:** Automatically suppresses subgroup aggregations where sample size **N < 10** to prevent unstable estimates and protect data integrity.

---

## 2. Repository Structure & Reproducible Pipeline

```text
research_shiny_portfolio/
├── README.md                        # System documentation, codebook, and update SOP
├── setup_and_data.R                 # Environment configuration and CRAN package installation
├── download_wdi_14k.R               # Automated API ingestion, cleaning, and validation pipeline
├── intl_violence_safety_14k.rds     # Analysis-ready, validated longitudinal dataset (14,105 rows × 20 cols)
└── app.R                            # Main Shiny application (UI + centralized reactive server)
```

---

## 3. Data Sources & Variable Codebook
All indicators are programmatically retrieved from the **World Bank World Development Indicators (WDI)** API (`1960–2024`), restricted to sovereign economies (excluding regional aggregates) and enriched with geographic and income metadata.

| Variable Name | WDI Indicator Code | Operational Definition & Measurement |
| :--- | :--- | :--- |
| `homicide_total` | `VC.IHR.PSRC.P5` | Intentional homicides (per 100,000 population) |
| `homicide_female` | `VC.IHR.PSRC.FE.P5` | Intentional homicides, female (per 100,000 female population) |
| `homicide_male` | `VC.IHR.PSRC.MA.P5` | Intentional homicides, male (per 100,000 male population) |
| `adolescent_fertility` | `SP.ADO.TFRT` | Adolescent fertility rate (births per 1,000 women ages 15–19) |
| `maternal_mortality` | `SH.STA.MMRT` | Maternal mortality ratio (modeled estimate, per 100,000 live births) |
| `youth_unemp` | `SL.UEM.1524.ZS` | Unemployment, youth total (% of total labor force ages 15–24) |
| `female_youth_unemp` | `SL.UEM.1524.FE.ZS` | Unemployment, youth female (% of female labor force ages 15–24) |
| `sec_enrollment` | `SE.SEC.ENRR` | School enrollment, secondary (% gross) |
| `female_sec_enrollment` | `SE.SEC.ENRR.FE` | School enrollment, secondary, female (% gross) |
| `gdp_per_capita` | `NY.GDP.PCAP.KD` | GDP per capita (constant 2015 US$) |
| `urban_pct` | `SP.URB.TOTL.IN.ZS` | Urban population (% of total population) |
| `region` / `income` | WDI Metadata | World Bank geographic region and income group classification |

---

## 4. Analytical Modules (Dashboard Architecture)
To maintain responsiveness across 14,105+ rows, `app.R` uses a **single centralized reactive dataset (`filtered_df()`)** that feeds five analytical tabs without redundant data filtering:

1. **Global Trends & Gender Disparities:** Dual-axis longitudinal tracking of female homicide rates against female secondary education, paired with regional male-vs.-female homicide comparisons.
2. **Structural Drivers & Regional Table:** Cross-national scatter analysis of adolescent fertility and female homicide rates, accompanied by a publication-quality `gt` summary table with `viridis` color scaling.
3. **Econometric & Sensitivity Models:** Live OLS and Region Fixed-Effects regression modeling (`lm()`) allowing users to toggle socio-economic covariates (`Log GDP`, `Urbanization`, `Education`, `Youth Unemployment`) and inspect point estimates alongside **95% confidence intervals** and model fit diagnostics ($R^2$, Adjusted $R^2$, complete $N$).
4. **Data Quality & Anomaly Audit:** Automated data screening displaying variable completeness rates across the active filter slice and standardized Z-score outlier detection ($\vert Z \vert > 3.0$) to flag reporting anomalies for team review.
5. **Country Deep-Dive & Export:** Single-country longitudinal trajectory viewer with a one-click CSV download handler for reproducible policy briefs.

---

## 5. Setup & Standard Operating Procedure (SOP) for Updates

### Initial Installation & Launch
1. **Install Dependencies:** Run `setup_and_data.R` to configure a writable user library and install `shiny`, `bslib`, `tidyverse`, `highcharter`, `gt`, `viridis`, and `WDI`.
2. **Generate Dataset:** Run `download_wdi_14k.R` to fetch fresh World Bank API series with fault-tolerant `tryCatch()` error handling and save `intl_violence_safety_14k.rds`.
3. **Launch Locally:**
   ```r
   shiny::runApp("app.R", launch.browser = TRUE)
   ```

### Routine Maintenance & Update Procedure (For Team Handover)
* **Refreshing Underlying Data:** Re-run `download_wdi_14k.R` quarterly or upon annual World Bank WDI releases. Verify row/column counts printed to the console before overwriting `intl_violence_safety_14k.rds`.
* **Testing Before Release:** Inspect **Tab 4 (Data Quality & Anomaly Audit)** after any data refresh to ensure no new API schema changes introduced 100% missingness or unflagged structural breaks.
* **Access & Deployment Governance:** When deploying to Posit Connect or `shinyapps.io` for restricted internal use, enable authentication and restrict raw microdata downloads in Tab 5 to authorized staff roles.
