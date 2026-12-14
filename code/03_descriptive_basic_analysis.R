library(tidyverse)
library(tidymodels)
library(scales)
library(sf)
library(tigris)
options(tigris_use_cache = TRUE)
tidymodels_prefer()

set.seed(8009)
dir.create("output/03_descriptive", recursive = TRUE, showWarnings = FALSE)

# loading data
df <- read_csv("data/clean/analysis_data.csv", col_types = cols(county_fips = col_character())) |>
  mutate(
    desert  = factor(if_else(has_paper == "no", "desert", "paper"), levels = c("desert", "paper")),
    log_pop = log(population)
  )






#figure settings
# colors
ink       <- "#0b0b0b"   # titles
ink_2     <- "#52514e"   # subtitles, axis text
ink_3     <- "#7a7974"   # captions, annotations
grid_col  <- "#e9e8e4"
neutral   <- "#e4e3df"   # neutral fill on maps
col_blue   <- "#2a78d6"
col_orange <- "#eb6834"
col_aqua   <- "#1baf7a"
col_red    <- "#e34948"
col_amber  <- "#eda100"

source_note <- "Source: UNC News Deserts Database (Abernathy 2020); U.S. Census Bureau, ACS 5-year estimates."

theme_pub <- function(base_size = 11) {
  theme_minimal(base_size = base_size) +
    theme(
      plot.title.position   = "plot",
      plot.caption.position = "plot",
      plot.title    = element_text(face = "bold", size = rel(1.35), color = ink, margin = margin(b = 4)),
      plot.subtitle = element_text(color = ink_2, size = rel(0.95), lineheight = 1.15, margin = margin(b = 14)),
      plot.caption  = element_text(color = ink_3, size = rel(0.72), hjust = 0, lineheight = 1.15, margin = margin(t = 14)),
      axis.title    = element_text(color = ink_2, size = rel(0.85)),
      axis.text     = element_text(color = ink_2, size = rel(0.85)),
      panel.grid.minor = element_blank(),
      panel.grid.major = element_line(color = grid_col, linewidth = 0.3),
      legend.position      = "top",
      legend.justification = "left",
      legend.title    = element_blank(),
      legend.text     = element_text(color = ink_2, size = rel(0.85)),
      legend.key.size = unit(0.9, "lines"),
      plot.background = element_rect(fill = "white", color = NA),
      plot.margin     = margin(18, 22, 12, 18)
    )
}

theme_map <- function() {
  theme_pub() + 
    theme(axis.text = element_blank(), axis.title = element_blank(), 
          panel.grid = element_blank(), panel.grid.major = element_blank())
}




# describing the problem 

# scope of the problem 
scope_table <- df |>
  group_by(year) |>
  summarize(
    counties              = n(),
    news_deserts          = sum(has_paper == "no"),
    share_deserts         = mean(has_paper == "no"),
    total_papers          = sum(n_papers),
    mean_papers           = mean(n_papers),
    median_papers         = median(n_papers),
    share_one_or_none     = mean(n_papers <= 1), 
    median_circ_per_100hh = median(circ_per_100hh[has_paper == "yes"], na.rm = TRUE)
  )


scope_table
write_csv(scope_table, "output/03_descriptive/table_scope_by_year.csv")









# Fig1: News desert map (2020)
map20 <- df |>
  filter(year == 2020) |>
  mutate(fips = county_fips)

n_desert <- sum(map20$has_paper == "no")
n_paper  <- sum(map20$has_paper == "yes")

paper_cap <- 10

counties_map <- counties(cb = TRUE, year = 2020, progress_bar = FALSE) |>
  filter(!STATEFP %in% c("02", "60", "66", "69", "72", "78")) |>
  shift_geometry() |>
  left_join(map20 |> select(county_fips, n_papers), by = c("GEOID"= "county_fips"))
  
states_map <- states(cb = TRUE, year = 2020, progress_bar = FALSE) |>
  filter(!STATEFP %in% c("02", "60", "66", "69", "72", "78")) |>
  shift_geometry()
  
fig1 <- ggplot() +
  geom_sf(data = counties_map, fill = "#f6f6f4", color = "white", linewidth = 0.06) +
  geom_sf(data = filter(counties_map, n_papers > 0),
          mapping = aes(fill = n_papers),
          color = "white", linewidth = 0.06) +
  geom_sf(data = filter(counties_map, n_papers == 0),
          fill = col_red, color = "white", linewidth = 0.06) +
  geom_sf(data = states_map, fill = NA, color = "white", linewidth = 0.45) +
  scale_fill_gradient(
    low    = "#cfe8f3", 
    high   = "#062635",
    limits = c(1, paper_cap),
    breaks = c(1, 5, paper_cap),
    labels = c("1", "5", str_glue("{paper_cap}+")),
    oob    = scales::squish
    ) +
  labs(title    = "America's News Deserts",
       subtitle = str_glue("Red: {n_desert} counties with no local newspapers in 2020.
                           Blue: the other {comma(n_paper)} counties, with darker indicating more local newsapers."),
       fill = "Local newspapers",
       caption  = paste(source_note, "Alaska and Virginia excluded (gray).")) +
  theme_map() +
  theme(legend.title = element_text(color = ink_2, size = rel(0.85)))

fig1
ggsave("output/03_descriptive/fig1_desert_map.png", fig1, width = 10, height = 7, dpi = 320, bg = "white")




# Fig2: Newspaper decline
trend <- news |>
  filter(!str_starts(county_fips, "51"), !str_starts(county_fips, "02"))|>
  group_by(year) |>
  summarize(`Total circulation` = sum(total_circulation, na.rm = TRUE),
            `Weekly newspapers` = sum(frequency == "W", na.rm = TRUE),
            `Daily newspapers`  = sum(frequency == "D", na.rm = TRUE),
            .groups = "drop") |>
  pivot_longer(-year, names_to = "series", values_to = "value") |>
  group_by(series) |>
  mutate(index = value / value[year == 2004] * 100) |>
  ungroup() |>
  mutate(series = factor(series, levels = c("Total circulation", "Weekly newspapers", "Daily newspapers")))

trend_cols <- c("Total circulation" = col_blue,
                "Weekly newspapers" = col_orange,
                "Daily newspapers"  = col_aqua)

end_labels <- trend |>
  filter(year == 2020) |>
  mutate(label = sprintf("%+d%%", round(index - 100)))

fig2 <- ggplot(trend, aes(year, index, color = series)) +
  geom_hline(yintercept = 100, color = ink_3, linewidth = 0.4) +
  geom_line(data = filter(trend, year <= 2014), linewidth = 0.9, linetype = "22") +  # gap years: dashed
  geom_line(data = filter(trend, year >= 2014), linewidth = 0.9) +
  geom_point(aes(fill = series), shape = 21, size = 2.8, color = "white", stroke = 0.9) +
  geom_text(data = end_labels, aes(label = label), hjust = 0, nudge_x = 0.4,
            size = 3.4, fontface = "bold", show.legend = FALSE) +
  scale_color_manual(values = trend_cols) +
  scale_fill_manual(values = trend_cols) +
  scale_x_continuous(breaks = c(2004, 2014, 2016, 2018, 2020),
                     expand = expansion(mult = c(0.02, 0.08))) +
  scale_y_continuous(limits = c(50, 105), breaks = seq(50, 100, 10)) +
  labs(title    = "Local Newspapers Are Shrinking Faster Than They Are Closing",
       subtitle = "Change since 2004. Readership has fallen far more steeply than the number of papers.",
       x = NULL, y = "Index (2004 = 100)",
       caption  = "Source: UNC News Deserts Database (Abernathy 2020). Snapshot years 2004, 2014, 2016, 2018, 2020.") +
  coord_cartesian(clip = "off") +
  theme_pub() +
  theme(panel.grid.major.x = element_blank())

fig2
ggsave("output/03_descriptive/fig2_decline.png", fig2, width = 8.5, height = 5.2, dpi = 320, bg = "white")




# Fig3: difference in means between countries with no local newspaper and at least one.
var_labels <- c(
  population         = "Population (log)",
  share_no_hs        = "No high school diploma",
  share_bach_degree  = "Bachelor's degree",
  share_grad_degree  = "Graduate degree",
  median_hh_inc      = "Median household income",
  poverty_rate       = "Poverty rate",
  share_65_over      = "Aged 65 and over",
  share_under_18     = "Under 18",
  median_age         = "Median age",
  share_white        = "White",
  share_black        = "Black",
  share_hispanic     = "Hispanic",
  share_asian        = "Asian",
  share_aian         = "Native American",
  share_foreign_born = "Foreign-born",
  dem_share_2party   = "Democratic party vote share",
  competitiveness    = "Electoral margin",
  turnout_vap        = "Voter turnout (VAP)"
)

smd <- df |>
  filter(year == 2020) |>
  mutate(population = log(population)) |>
  pivot_longer(all_of(names(var_labels)), names_to = "var", values_to = "value") |>
  group_by(var) |>
  summarize(diff = (mean(value[has_paper == "no"],  na.rm = TRUE) -
                      mean(value[has_paper == "yes"], na.rm = TRUE)) / sd(value, na.rm = TRUE),
            .groups = "drop") |>
  mutate(label     = fct_reorder(var_labels[var], diff),
         direction = if_else(diff > 0, "Higher", "Lower"))

x_max <- max(abs(smd$diff)) * 1.25
n_var <- nrow(smd)

fig3 <- ggplot(smd, aes(diff, label)) +
  geom_vline(xintercept = 0, color = ink_3, linewidth = 0.4) +
  geom_segment(aes(x = 0, xend = diff, yend = label), color = "#c9c8c2", linewidth = 0.7) +
  geom_point(aes(fill = direction), shape = 21, size = 3.4, color = "white", stroke = 0.9) +
  geom_text(aes(label = sprintf("%+.2f", diff), hjust = if_else(diff > 0, -0.45, 1.45)),
            size = 3, color = ink_2) +
  annotate("text", x =  x_max * 0.98, y = n_var + 0.9, label = "News deserts have more \u2192",
           hjust = 1, size = 3.2, color = col_red, fontface = "bold") +
  annotate("text", x = -x_max * 0.98, y = n_var + 0.9, label = "\u2190 News deserts have less",
           hjust = 0, size = 3.2, color = col_blue, fontface = "bold") +
  scale_fill_manual(values = c(Higher = col_red, Lower = col_blue), guide = "none") +
  scale_x_continuous(limits = c(-x_max, x_max), breaks = seq(-1, 1, 0.25)) +
  scale_y_discrete(expand = expansion(add = c(0.6, 1.4))) +
  labs(title    = "News Deserts Are Smaller, Poorer, and Less Educated",
       subtitle = str_glue("Differences in averages between counties with no local newspaper(n = {comma(n_desert)})\nand counties with at least one (n = {comma(n_paper)}), 2020"),
       x = "Differences in averages (standard deviations)", y = NULL,
       caption  = paste(
         "Each dot shots how far the average news desert county is from the average county with a newspaper,",
         "measured in standard deviations of the variable across all counties.",
         "\nAlaska and Virginia excluded, and turnout varaible only includes counties above 4,000 residents.",
         "\nSource: UNC News Deserts Database (Abernathy 2020); U.S. Census Bureau, ACS 5-year estimates; MIT Election Data and Science Lab."
       )) +
  coord_cartesian(clip = "off") +
  theme_pub() +
  theme(panel.grid.major.y = element_blank())

fig3
ggsave("output/03_descriptive/fig3_differences.png", fig3, width = 8.5, height = 6.2, dpi = 320, bg = "white")






# logistic regression for news deserts

# identifying the predictors
predictors <- c(
  "log_pop", "median_hh_inc", "poverty_rate",
  "share_under_18", "share_65_over",
  "share_white", "share_black", "share_hispanic", "share_asian", "share_foreign_born",
  "share_no_hs", "share_bach_degree", "share_grad_degree",
  "dem_share_2party", "competitiveness", "turnout_vap"
  )

logit_data <- df |>
  filter(year == 2020) |>
  mutate(
    desert = fct_relevel(desert, "paper"),
    across(all_of(predictors), \(x) (x - mean(x, na.rm = TRUE)) / sd(x, na.rm = TRUE))
  ) |>
  select(desert, all_of(predictors), -share_white)

logit_fit <- logistic_reg() |>
  set_engine(engine = "glm") |>
  fit(formula = desert ~ ., data = logit_data)

logit_summary <- summary(extract_fit_engine(logit_fit))

logit_summary
capture.output(logit_summary, file = "output/03_descriptive/logit_summary.txt")


logit_coefs <- tidy(logit_fit, conf.int = TRUE, exponentiate = TRUE)


# Fig4: logistic regression odds ration with 95% confidence intervals
coef_plot_data <- logit_coefs |>
  filter(term !="(Intercept)") |>
  mutate(
    term    = if_else(term == "log_pop", "population", term),
    label   = fct_reorder(var_labels[term], estimate),
    result  = case_when(
      p.value >= 0.05 ~ "Not significant",
      estimate > 1 ~ "More likely",
      TRUE ~ "Less likely"
    )
  )

n_coef <- nrow(coef_plot_data)

result_col <- c("More likely" = col_red, "Less likely" = col_blue, "Not significant" = "#b5b4ae")

fig4 <- ggplot(coef_plot_data, aes(y = label)) +
  geom_vline(xintercept = 1, color = ink_3, linewidth = 0.4) +
  geom_linerange(aes(xmin = conf.low, xmax = conf.high, color = result), linewidth = 0.8) +
  geom_point(aes(x = estimate, fill = result), shape = 21, size = 3.4, color = "white", stroke = 0.9) +
  annotate("text", x =  16, y = n_coef + 0.9, label = "More likely to be a news desert \u2192",
           hjust = 1, size = 3.2, color = col_red, fontface = "bold") +
  annotate("text", x =  0.15, y = n_coef + 0.9, label = " \u2190 Less likely to be a news desert",
           hjust = 0, size = 3.2, color = col_blue, fontface = "bold") +
  scale_x_log10(breaks = c(0.25, 0.5, 1, 2, 4, 8, 16),
                labels = c("0.25", "0.5", "1", "2", "4", "8", "16")) +
  scale_y_discrete(expand = expansion(add = c(0.6, 1.4))) +
  scale_color_manual(values = result_col, guide = "none") +
  scale_fill_manual(values = result_col, guide = "none") +
  labs(
    title    = "Which Types of Counties are More Likley to be News Deserts? ",
    subtitle = "Odds ratio from logistic regression, holding all other characteristics constant, 2020",
    x        = "Odds ratio (log scale, where 1 indicates no relationship)",
    y        = NULL, 
    caption  = paste(
      "Dots are odds ratios for a 1 SD increase in each characteristic. Lines are 95% confidence intervals.", 
      "\nGray indicates coefficents are not statistically significant, Below 1 means that counties are less likely to be a news desert, above 1 is more likely."
  )) +
  coord_cartesian(xlim = c(0.15, 17), clip = "off") +
  theme_pub() +
  theme(panel.grid.major.y = element_blank())

fig4
ggsave("output/03_descriptive/fig4_logit_odds.png", fig4, width = 8.5, height = 6.2, dpi = 320, bg = "white")




# OLS 
ols_data <- df |> 
  filter(year == 2020, has_paper == "yes", !is.na(circ_per_100hh), !circ_outlier) |>
  mutate(
    log_circ = log1p(circ_per_100hh), # taking log because circulation is right skewed
    across(all_of(predictors), \(x) (x - mean(x, na.rm = TRUE)) / sd (x, na.rm = TRUE))
  ) |>
  select(log_circ, all_of(predictors), -share_white)

ols_summary <- linear_reg() |>
  set_engine(engine = "lm") |>
  fit(formula = log_circ ~ ., data = ols_data) |>
  extract_fit_engine() |>
  summary()


ols_summary
capture.output(ols_summary, file = "output/03_descriptive/ols_summary.txt")

