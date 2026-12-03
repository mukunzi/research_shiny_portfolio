# app.R
# Global Violence, Gender Parity & Youth Vulnerability Explorer (14,105 Records)
user_lib <- Sys.getenv("R_LIBS_USER")
.libPaths(c(user_lib, .libPaths()))

library(shiny)
library(bslib)
library(tidyverse)
library(highcharter)
library(gt)
library(viridis)

intl_raw <- readRDS("intl_violence_safety_14k.rds")

# Google Material Theme via bslib
google_theme <- bs_theme(
  version = 5,
  bg = "#F8F9FA",
  fg = "#202124",
  primary = "#1A73E8",
  secondary = "#5F6368",
  success = "#1E8E3E",
  info = "#12B5CB",
  warning = "#F9AB00",
  danger = "#D93025",
  base_font = font_google("Roboto")
)

ui <- page_sidebar(
  title = "Global Violence, Gender Parity & Youth Vulnerability Explorer (14,105 Records)",
  theme = google_theme,
  
  sidebar = sidebar(
    width = 290,
    h5("Global & Regional Filters"),
    selectInput(
      "region_filter",
      "World Region ('In what settings?'):",
      choices = c("All Regions", sort(unique(intl_raw$region))),
      selected = "All Regions"
    ),
    selectInput(
      "income_filter",
      "Income Classification:",
      choices = c("All Income Levels", sort(unique(na.omit(intl_raw$income)))),
      selected = "All Income Levels"
    ),
    sliderInput(
      "year_range",
      "Observation Period:",
      min = 1990, max = 2023,
      value = c(2000, 2022),
      sep = ""
    ),
    checkboxInput(
      "complete_homicide",
      "Restrict to Verified Homicide Records",
      value = TRUE
    ),
    hr(),
    p(class = "small text-muted",
      strong("Data Governance & Privacy:"), br(),
      "14,105 country-year records across 20 variables (World Bank WDI). Subgroups with N < 10 are suppressed.",
      br(), br(),
      strong("Analyst:"), " Olivier Mukunzi", br(),
      strong("ORCID:"), " 0009-0000-1412-8900"
    )
  ),
  
  # Top KPI Value Boxes (Google Palette)
  layout_columns(
    fill = FALSE,
    value_box(
      title = "Mean Female Homicide (/100k)",
      value = textOutput("kpi_fem_hom"),
      theme = "danger"
    ),
    value_box(
      title = "Female Secondary Enrollment (%)",
      value = textOutput("kpi_fem_edu"),
      theme = "primary"
    ),
    value_box(
      title = "Female Youth Unemployment (%)",
      value = textOutput("kpi_fem_unemp"),
      theme = "warning"
    ),
    value_box(
      title = "Screened Records (Valid N)",
      value = textOutput("kpi_n"),
      theme = "success"
    )
  ),
  
  # Main Interactive Tabs
  navset_card_tab(
    nav_panel(
      "Global Trends & Gender Disparities",
      layout_columns(
        col_widths = c(6, 6),
        card(
          card_header("Longitudinal Trend: Female Homicide vs. Education"),
          highchartOutput("trend_hc", height = "400px")
        ),
        card(
          card_header("Regional Comparison: Female vs. Male Homicide Rates"),
          highchartOutput("region_hc", height = "400px")
        )
      )
    ),
    nav_panel(
      "Structural Drivers & Regional Table",
      layout_columns(
        col_widths = c(12),
        card(
          card_header("Structural Drivers: Adolescent Fertility vs. Female Homicide Rate"),
          highchartOutput("scatter_hc", height = "360px")
        ),
        card(
          card_header("Publication-Quality Regional Summary Table (gt)"),
          gt_output("summary_gt")
        )
      )
    ),
    nav_panel(
      "Econometric & Sensitivity Models",
      layout_columns(
        col_widths = c(4, 8),
        card(
          card_header("Model Specification Controls"),
          checkboxGroupInput(
            "reg_controls",
            "Select Macroeconomic & Social Controls:",
            choices = c(
              "Female Secondary Enrollment (%)" = "female_sec_enrollment",
              "Adolescent Fertility Rate" = "adolescent_fertility",
              "Female Youth Unemployment (%)" = "female_youth_unemp",
              "Log GDP per Capita" = "log_gdp",
              "Urban Population (%)" = "urban_pct"
            ),
            selected = c("female_sec_enrollment", "adolescent_fertility", "log_gdp")
          ),
          checkboxInput("include_region_fe", "Include Region Fixed Effects (Sensitivity Check)", value = TRUE),
          hr(),
          p(class = "small text-muted",
            "Dependent Variable: Female Intentional Homicide Rate (per 100,000). Horizontal bars show 95% confidence intervals.")
        ),
        card(
          card_header("Regression Coefficient Plot (with 95% Confidence Intervals)"),
          highchartOutput("coef_hc", height = "380px"),
          verbatimTextOutput("model_fit_stats")
        )
      )
    ),
    nav_panel(
      "Data Quality & Anomaly Audit",
      layout_columns(
        col_widths = c(6, 6),
        card(
          card_header("Variable Completeness Across Filtered Sample (%)"),
          highchartOutput("missing_hc", height = "340px")
        ),
        card(
          card_header("Outlier Detection: Female Homicide Z-Score Screening"),
          highchartOutput("outlier_hc", height = "340px")
        )
      ),
      card(
        card_header("Flagged Statistical Anomalies (|Z-Score| > 3.0)"),
        gt_output("anomaly_gt")
      )
    ),
    nav_panel(
      "Country Deep-Dive & Export",
      layout_columns(
        col_widths = c(4, 8),
        card(
          card_header("Select Country Profile"),
          selectInput(
            "single_country",
            "Choose Country:",
            choices = sort(unique(intl_raw$country)),
            selected = "Rwanda"
          ),
          downloadButton("download_slice", "Download Country CSV", class = "btn-primary btn-sm"),
          hr(),
          p(class = "small text-muted", "Generates reproducible country-level longitudinal series for policy briefs.")
        ),
        card(
          card_header("Country Longitudinal Trajectory"),
          highchartOutput("country_hc", height = "380px")
        )
      )
    )
  )
)

server <- function(input, output, session) {
  
  filtered_df <- reactive({
    d <- intl_raw %>%
      filter(year >= input$year_range[1], year <= input$year_range[2])
    
    if (input$region_filter != "All Regions") d <- d %>% filter(region == input$region_filter)
    if (input$income_filter != "All Income Levels") d <- d %>% filter(income == input$income_filter)
    if (input$complete_homicide) d <- d %>% filter(!is.na(homicide_total))
    d
  })
  
  output$kpi_fem_hom <- renderText({
    x <- na.omit(filtered_df()$homicide_female)
    if (length(x) < 10) "Suppressed (N<10)" else sprintf("%.2f", mean(x))
  })
  
  output$kpi_fem_edu <- renderText({
    x <- na.omit(filtered_df()$female_sec_enrollment)
    if (length(x) < 10) "Suppressed (N<10)" else sprintf("%.1f%%", mean(x))
  })
  
  output$kpi_fem_unemp <- renderText({
    x <- na.omit(filtered_df()$female_youth_unemp)
    if (length(x) < 10) "Suppressed (N<10)" else sprintf("%.1f%%", mean(x))
  })
  
  output$kpi_n <- renderText({
    format(nrow(filtered_df()), big.mark = ",")
  })
  
  output$trend_hc <- renderHighchart({
    trend_d <- filtered_df() %>%
      group_by(year) %>%
      summarise(
        n = n(),
        fem_hom = round(mean(homicide_female, na.rm = TRUE), 2),
        fem_edu = round(mean(female_sec_enrollment, na.rm = TRUE), 1),
        .groups = "drop"
      ) %>%
      filter(n >= 5)
    
    highchart() %>%
      hc_xAxis(categories = trend_d$year, title = list(text = "Year")) %>%
      hc_yAxis_multiples(
        list(title = list(text = "Female Homicide Rate (per 100k)"), opposite = FALSE),
        list(title = list(text = "Female Secondary Enrollment (%)"), opposite = TRUE)
      ) %>%
      hc_add_series(data = trend_d$fem_hom, name = "Female Homicide Rate", type = "line", yAxis = 0, color = "#D93025") %>%
      hc_add_series(data = trend_d$fem_edu, name = "Female Secondary Enrollment (%)", type = "line", yAxis = 1, color = "#1A73E8") %>%
      hc_tooltip(shared = TRUE) %>%
      hc_exporting(enabled = TRUE) %>%
      hc_add_theme(hc_theme_google())
  })
  
  output$region_hc <- renderHighchart({
    reg_d <- filtered_df() %>%
      group_by(region) %>%
      summarise(
        n = n(),
        Female = round(mean(homicide_female, na.rm = TRUE), 2),
        Male = round(mean(homicide_male, na.rm = TRUE), 2),
        .groups = "drop"
      ) %>%
      filter(n >= 10) %>%
      pivot_longer(cols = c(Female, Male), names_to = "Sex", values_to = "Rate")
    
    hchart(reg_d, "column", hcaes(x = region, y = Rate, group = Sex)) %>%
      hc_colors(c("#D93025", "#5F6368")) %>%
      hc_xAxis(title = list(text = "")) %>%
      hc_yAxis(title = list(text = "Homicides per 100,000 Population")) %>%
      hc_tooltip(valueSuffix = " per 100k") %>%
      hc_exporting(enabled = TRUE) %>%
      hc_add_theme(hc_theme_google())
  })
  
  output$scatter_hc <- renderHighchart({
    scat_d <- filtered_df() %>%
      filter(!is.na(adolescent_fertility), !is.na(homicide_female)) %>%
      group_by(country, region) %>%
      summarise(
        mean_fert = round(mean(adolescent_fertility), 1),
        mean_hom = round(mean(homicide_female), 2),
        .groups = "drop"
      )
    
    hchart(scat_d, "scatter", hcaes(x = mean_fert, y = mean_hom, group = region)) %>%
      hc_xAxis(title = list(text = "Adolescent Fertility Rate (births per 1,000 women ages 15–19)")) %>%
      hc_yAxis(title = list(text = "Mean Female Homicide Rate (per 100k)")) %>%
      hc_tooltip(
        pointFormat = "<b>Country:</b> {point.country}<br><b>Region:</b> {point.region}<br><b>Adolescent Fertility:</b> {point.x}<br><b>Female Homicide:</b> {point.y} / 100k"
      ) %>%
      hc_exporting(enabled = TRUE) %>%
      hc_add_theme(hc_theme_google())
  })
  
  output$summary_gt <- render_gt({
    filtered_df() %>%
      group_by(Region = region) %>%
      summarise(
        `Country-Years (N)` = n(),
        `Countries` = n_distinct(iso3c),
        `Female Homicide (/100k)` = mean(homicide_female, na.rm = TRUE),
        `Female Enrollment (%)` = mean(female_sec_enrollment, na.rm = TRUE),
        `Adolescent Fertility` = mean(adolescent_fertility, na.rm = TRUE),
        `Female Youth Unemp (%)` = mean(female_youth_unemp, na.rm = TRUE),
        .groups = "drop"
      ) %>%
      filter(`Country-Years (N)` >= 10) %>%
      gt() %>%
      tab_header(
        title = md("**International Violence, Education & Youth Vulnerability by Region**"),
        subtitle = "Source: World Bank World Development Indicators (N = 14,105 country-year observations, 20 variables)"
      ) %>%
      fmt_number(columns = c(`Female Homicide (/100k)`, `Female Enrollment (%)`, `Adolescent Fertility`, `Female Youth Unemp (%)`), decimals = 1) %>%
      fmt_integer(columns = c(`Country-Years (N)`, Countries)) %>%
      data_color(
        columns = `Female Homicide (/100k)`,
        palette = viridis::viridis(10, option = "C")
      )
  })
    # --- TAB 3: ECONOMETRIC & SENSITIVITY ANALYSIS ---
  reg_model <- reactive({
    d <- filtered_df() %>%
      mutate(log_gdp = ifelse(!is.na(gdp_per_capita) & gdp_per_capita > 0, log(gdp_per_capita), NA))
    
    req(length(input$reg_controls) > 0)
    rhs <- paste(input$reg_controls, collapse = " + ")
    if (input$include_region_fe && dplyr::n_distinct(d$region) > 1) {
      rhs <- paste(rhs, "+ factor(region)")
    }
    fml <- as.formula(paste("homicide_female ~", rhs))
    lm(fml, data = d)
  })
  
  output$coef_hc <- renderHighchart({
    mod <- reg_model()
    sm <- as.data.frame(summary(mod)$coefficients)
    sm$term <- rownames(sm)
    
    # Keep substantive predictors (exclude Intercept and Region FE dummies from plot)
    sm_clean <- sm %>%
      filter(term != "(Intercept)", !grepl("^factor\\(region\\)", term)) %>%
      mutate(
        est = round(Estimate, 3),
        low = round(Estimate - 1.96 * `Std. Error`, 3),
        high = round(Estimate + 1.96 * `Std. Error`, 3),
        label = recode(term,
          "female_sec_enrollment" = "Female Secondary Enrollment (%)",
          "adolescent_fertility"  = "Adolescent Fertility Rate",
          "female_youth_unemp"    = "Female Youth Unemployment (%)",
          "log_gdp"               = "Log GDP per Capita",
          "urban_pct"             = "Urban Population (%)"
        )
      )
    
    highchart() %>%
      hc_chart(inverted = TRUE) %>%
      hc_xAxis(categories = sm_clean$label) %>%
      hc_yAxis(
        title = list(text = "Effect on Female Homicide Rate (per 100k)"),
        plotLines = list(list(value = 0, color = "#D93025", width = 2, dashStyle = "Dash"))
      ) %>%
      hc_add_series(
        data = sm_clean$est, name = "Point Estimate", type = "scatter", color = "#1A73E8",
        marker = list(radius = 6)
      ) %>%
      hc_add_series(
        data = purrr::map2(sm_clean$low, sm_clean$high, ~ c(.x, .y)),
        name = "95% Confidence Interval", type = "errorbar", color = "#1A73E8"
      ) %>%
      hc_tooltip(shared = TRUE) %>%
      hc_add_theme(hc_theme_google())
  })
  
  output$model_fit_stats <- renderText({
    mod <- reg_model()
    s <- summary(mod)
    sprintf("Model Diagnostics -> Complete N: %d | R-squared: %.3f | Adj. R-squared: %.3f | Region FE: %s",
            nobs(mod), s$r.squared, s$adj.r.squared, ifelse(input$include_region_fe, "Yes", "No"))
  })
  
  # --- TAB 4: DATA QUALITY & ANOMALY AUDIT ---
  output$missing_hc <- renderHighchart({
    d <- filtered_df()
    vars <- c("homicide_female", "female_sec_enrollment", "adolescent_fertility",
              "maternal_mortality", "female_youth_unemp", "gdp_per_capita")
    comp_df <- tibble(
      Variable = c("Female Homicide", "Female Education", "Adolescent Fertility",
                   "Maternal Mortality", "Female Youth Unemp", "GDP per Capita"),
      Completeness = sapply(vars, function(v) round(mean(!is.na(d[[v]])) * 100, 1))
    )
    hchart(comp_df, "bar", hcaes(x = Variable, y = Completeness)) %>%
      hc_colors("#1E8E3E") %>%
      hc_yAxis(title = list(text = "Non-Missing Rate (%)"), max = 100) %>%
      hc_xAxis(title = list(text = "")) %>%
      hc_add_theme(hc_theme_google())
  })
  
  output$outlier_hc <- renderHighchart({
    d <- filtered_df() %>%
      filter(!is.na(homicide_female)) %>%
      mutate(
        z_score = round((homicide_female - mean(homicide_female)) / sd(homicide_female), 2),
        flag = ifelse(abs(z_score) > 3, "Outlier (|Z| > 3)", "Normal Range")
      )
    hchart(d, "scatter", hcaes(x = year, y = z_score, group = flag)) %>%
      hc_colors(c("#1A73E8", "#D93025")) %>%
      hc_yAxis(title = list(text = "Standardized Z-Score"),
               plotLines = list(list(value = 3, color = "#D93025", dashStyle = "Dash", width = 2))) %>%
      hc_tooltip(pointFormat = "<b>{point.country} ({point.x}):</b> Z = {point.y}") %>%
      hc_add_theme(hc_theme_google())
  })
  
  output$anomaly_gt <- render_gt({
    filtered_df() %>%
      filter(!is.na(homicide_female)) %>%
      mutate(z_score = (homicide_female - mean(homicide_female)) / sd(homicide_female)) %>%
      filter(abs(z_score) > 3) %>%
      arrange(desc(abs(z_score))) %>%
      select(Country = country, Region = region, Year = year,
             `Female Homicide (/100k)` = homicide_female, `Z-Score` = z_score) %>%
      head(10) %>%
      gt() %>%
      fmt_number(columns = c(`Female Homicide (/100k)`, `Z-Score`), decimals = 2)
  })
  
  # --- TAB 5: COUNTRY DEEP-DIVE ---
  output$country_hc <- renderHighchart({
    cd <- intl_raw %>%
      filter(country == input$single_country, year >= 1990) %>%
      arrange(year)
    highchart() %>%
      hc_xAxis(categories = cd$year) %>%
      hc_yAxis_multiples(
        list(title = list(text = "Female Homicide Rate (/100k)"), opposite = FALSE),
        list(title = list(text = "Female Secondary Enrollment (%)"), opposite = TRUE)
      ) %>%
      hc_add_series(data = round(cd$homicide_female, 2), name = "Female Homicide Rate", type = "line", yAxis = 0, color = "#D93025") %>%
      hc_add_series(data = round(cd$female_sec_enrollment, 1), name = "Female Secondary Enrollment (%)", type = "line", yAxis = 1, color = "#1A73E8") %>%
      hc_title(text = paste("Longitudinal Profile:", input$single_country)) %>%
      hc_tooltip(shared = TRUE) %>%
      hc_add_theme(hc_theme_google())
  })
  
  output$download_slice <- downloadHandler(
    filename = function() { paste0(gsub(" ", "_", input$single_country), "_WDI_Extract.csv") },
    content = function(file) {
      write.csv(intl_raw %>% filter(country == input$single_country), file, row.names = FALSE)
    }
  )

}
shinyApp(ui, server)
