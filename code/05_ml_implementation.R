# 2024 county news-desert risk forecast
# Companion to 04_ml_models.R: reuse saved RF hyperparameters from 04.
# No retuning or second 2020 holdout evaluation. Refit on all 2014-2020 snapshots.
# Run from the project root after 01_cleaning_data.R and 02_merging_data.R.

library(tidyverse)
library(tidymodels)
library(scales)
library(sf)
library(tigris)
tidymodels_prefer()
set.seed(8009)
options(tigris_use_cache = TRUE)
out_dir <- 'output/05_prediction_2024'
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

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


save_fig <- function(plot, name, w = 9, h = 5.5) {
  print(plot)
  ggsave(file.path(out_dir, name), plot, width = w, height = h, dpi = 320, bg = 'white')
}

# Same feature list as 04_ml_models.R
predictors <- c(
  'log_pop', 'median_hh_inc', 'poverty_rate',
  'share_under_18', 'share_65_over',
  'share_white', 'share_black', 'share_hispanic', 'share_asian', 'share_foreign_born',
  'share_no_hs', 'share_bach_degree', 'share_grad_degree',
  'dem_share_2party', 'competitiveness', 'turnout_vap'
)

# 02_merging_data.R drops AK, VA and Kalawao (15005); 2024 ACS has changed
# Connecticut county boundaries, so CT is excluded from BOTH periods here.

keep_fips <- function(fips) !str_starts(fips, '^(02|09|51)') & fips != '15005'

history <- read_csv('data/clean/analysis_data.csv',
                    col_types = cols(county_fips = col_character())) |>
  filter(keep_fips(county_fips), year %in% c(2014, 2016, 2018, 2020)) |>
  mutate(desert = factor(if_else(has_paper == 'no', 'desert', 'paper'),
                         levels = c('desert', 'paper')),
         log_pop = if_else(population > 0, log(population), NA_real_)) |>
  select(county_fips, year, desert, all_of(predictors)) |>
  arrange(year, county_fips)


# Assemble 2024 covariates using the same variables and geography.
census <- read_csv('data/clean/census_data.csv',
                   col_types = cols(county_fips = col_character()))

election <- read_csv('data/clean/election_data.csv',
                     col_types = cols(county_fips = col_character()))

census24 <- census |> filter(acs_year == 2024, keep_fips(county_fips))

election24 <- election |> filter(election_year == 2024) |>
  select(-any_of(c('population', 'state', 'county', 'year', 'acs_year')))


new_data <- census24 |>
  left_join(election24, by = 'county_fips') |>
  mutate(year = 2024,
         log_pop = if_else(population > 0, log(population), NA_real_)) |>
  select(county_fips, year, all_of(predictors)) |>
  arrange(county_fips)


missingness <- new_data |>
  summarize(across(all_of(predictors), ~sum(is.na(.x)))) |>
  pivot_longer(everything(), names_to = 'predictor', values_to = 'missing_n') |>
  arrange(desc(missing_n))

write_csv(missingness, file.path(out_dir, 'table_2024_missingness.csv'))

print(missingness)

# Reuse the hyperparameters selected in 04_ml_models.R.
# First run 04_ml_models.R to save output/desert_rf_best_params.csv.

params_path <- 'output/04_ml_models/desert_rf_best_params.csv'
if (!file.exists(params_path)) {
  stop('Missing ', params_path, '. Run 04_ml_models.R first.')
}

best <- read_csv(params_path, show_col_types = FALSE) |>
  select(mtry, min_n)

print(best)

# Threshold selection using 2020 test data
desert_preds <- read_csv(
  'output/04_ml_models/desert_rf_predictions_2020.csv',
  col_types = cols(county_fips = col_character())) |>
  mutate(desert = factor(desert, levels = c('desert', 'paper')))

threshold_results <- map_dfr(
  seq(0.01, 0.99, by = 0.01),
  function(t) {
    
    preds <- desert_preds |>
      mutate(
        predicted = factor(
          if_else(.pred_desert >= t, 'desert', 'paper'),
          levels = c('desert', 'paper')
        )
      )
    
    tibble(
      threshold = t,
      precision = precision_vec(preds$desert, preds$predicted),
      recall = recall_vec(preds$desert, preds$predicted),
      f1 = f_meas_vec(preds$desert, preds$predicted),
      f2 = f_meas_vec(preds$desert, preds$predicted, beta = 2),
      flagged_counties = sum(preds$predicted == 'desert'),
      true_positives = sum(
        preds$predicted == 'desert' & preds$desert == 'desert'
      )
    )
  }
)

print(threshold_results, n = 99)

best_f1 <- threshold_results |>
  slice_max(f1, n = 1)

best_f2 <- threshold_results |>
  slice_max(f2, n = 1)

write_csv(
  threshold_results,
  file.path(out_dir, 'table_threshold_selection.csv')
)

# Fig1: Threshold selection based on 2020 test data.
# Compare precision, recall, F1, and F2 across probability thresholds.
# Vertical lines indicate the thresholds that maximize F1 and F2.

fig1 <- threshold_results |>
  pivot_longer(
    cols = c(precision, recall, f1, f2),
    names_to = 'metric',
    values_to = 'score'
  ) |>
  ggplot(aes(x = threshold, y = score, color = metric)) +
  geom_line(linewidth = 1, na.rm = TRUE) +
  annotate(
    'text', x = 0.02, y = 0.98,
    label = 'Recall', color = '#D55E00',
    hjust = 0, fontface = 'bold', size = 3.5
  ) +
  annotate(
    'text', x = 0.02, y = 0.34,
    label = 'F2-score', color = '#CC79A7',
    hjust = 0, fontface = 'bold', size = 3.5
  ) +
  annotate(
    'text', x = 0.02, y = 0.20,
    label = 'F1-score', color = '#009E73',
    hjust = 0, fontface = 'bold', size = 3.5
  ) +
  annotate(
    'text', x = 0.02, y = 0.04,
    label = 'Precision', color = '#0072B2',
    hjust = 0, fontface = 'bold', size = 3.5
  ) +
  geom_vline(
    xintercept = best_f1$threshold,
    linetype = 'dashed'
  ) +
  geom_vline(
    xintercept = best_f2$threshold,
    linetype = 'dotted'
  ) +
  annotate(
    'text',
    x = best_f1$threshold,
    y = 1.02,
    label = scales::percent(best_f1$threshold, accuracy = 1),
    hjust = -0.2,
    fontface = 'bold',
    size = 3.5
  ) +
  annotate(
    'text',
    x = best_f2$threshold,
    y = 1.02,
    label = scales::percent(best_f2$threshold, accuracy = 1),
    hjust = 1.2,
    fontface = 'bold',
    size = 3.5
  ) +
  scale_x_continuous(
    labels = scales::percent,
    breaks = seq(0, 1, by = 0.1)
  ) +
  scale_y_continuous(labels = scales::percent) +
  scale_color_manual(
    values = c(
      precision = '#0072B2',
      recall = '#D55E00',
      f1 = '#009E73',
      f2 = '#CC79A7'
    ),
    labels = c(
      precision = 'Precision',
      recall = 'Recall',
      f1 = 'F1-score',
      f2 = 'F2-score'
    )
  ) +
  labs(
    title = 'F1 and F2 scores peak at thresholds of 23% and 17%, respectively',
    subtitle = 'Selecting classification thresholds based on the balance between precision and recall using 2020 test data',
    x = 'Probability threshold',
    y = 'Performance score',
    color = NULL,
    caption = 'Dashed: maximum F1; Dotted: maximum F2'
  ) +
  theme_minimal() +
  theme(legend.position = 'none')

save_fig(fig1, 'fig1_threshold_selection.png')

# The predictor set and recipe match 04; refit on all 2014-2020 observations.
# Connecticut is omitted here because its 2024 geographic units are not comparable.
rec <- recipe(desert ~ ., data = history) |>
  update_role(county_fips, year, new_role = 'id') |>
  step_impute_median(all_numeric_predictors())

spec <- rand_forest(mtry = tune(), min_n = tune(), trees = 500) |>
  set_engine('ranger', importance = 'permutation') |>
  set_mode('classification')

wf <- workflow() |>
  add_recipe(rec) |> 
  add_model(spec)

final_wf <- finalize_workflow(wf, best)

set.seed(8009)

final_fit <- fit(final_wf, data = history)

prob24 <- predict(final_fit, new_data = new_data, type = 'prob')

results24 <- bind_cols(new_data |> select(county_fips, year), prob24) |>
  mutate(risk_band = case_when(
    .pred_desert < 0.05 ~ '< 5%',
    .pred_desert < 0.17 ~ '5% to < 17%',
    .pred_desert < 0.23 ~ '17% to < 23%',
    TRUE ~ '23% ≤'),
    risk_band = factor(risk_band, levels = c('< 5%', '5% to < 17%', '17% to < 23%', '23% ≤')))
write_csv(results24, file.path(out_dir, 'table_2024_county_probabilities.csv'))


# Forecast-focused figures (no repeated PR/ROC/2020 evaluation).

# Fig2: Distribution of predicted 2024 news-desert probabilities,
# highlighting counties at or above the F1-based threshold of 23%.
fig2 <- ggplot(results24, aes(.pred_desert, fill = .pred_desert >= 0.23)) +
  geom_histogram(bins = 45, boundary = 0.23, closed = 'left', color = 'white') +
  scale_fill_manual(values = c('FALSE' = col_blue, 'TRUE' = col_red),
                    guide = 'none') +
  geom_vline(xintercept = 0.23, color = col_red, linetype = '22') +
  annotate('text', x = 0.23, y = Inf,
           label = '23%', color = col_red,
           hjust = -0.2, vjust = 1.2,
           fontface = 'bold', size = 3.5) +
  scale_x_continuous(labels = percent_format(accuracy = 1)) +
  labs(title = 'Most counties have low predicted news-desert risk',
       subtitle = 'Red bars highlight counties at or above the 23% screening threshold',
       x = 'Predicted probability of being a news desert',
       y = 'Number of counties',
       caption = source_note) +
  theme_pub()

save_fig(fig2, 'fig2_probability_distribution.png')


# Fig3: Number of counties across four predicted 2024 news-desert risk bands,
# incorporating the F1- and F2-based thresholds of 23% and 17%, respectively.

risk_summary <- results24 |> 
  count(risk_band, name = 'counties') |>
  mutate(share = counties / sum(counties))
  
write_csv(risk_summary, file.path(out_dir, 'table_2024_risk_bands.csv'))

fig3 <- ggplot(risk_summary, aes(risk_band, counties, fill = risk_band)) +
  geom_col(width = 0.7, show.legend = FALSE) +
  geom_text(
    aes(label = paste0(comma(counties), ' (', percent(share, accuracy = 0.1), ')')),
        vjust = -0.4, size = 3.5) +
  scale_fill_manual(values = c('#c9dfed', '#7bb9d9', col_orange, col_red)) +
  scale_y_continuous(expand = expansion(mult = c(0, 0.12))) +
  labs(title = 'Counties grouped by predicted 2024 risk',
       subtitle = 'Risk bands incorporate F1- and F2-based thresholds of 23% and 17%',
       x = 'Predicted risk band', y = 'Number of counties', caption = source_note)+ 
  theme_pub() +
  theme(panel.grid.major.x = element_blank())

save_fig(fig3, 'fig3_risk_bands.png')


# Fig4: Top 20 counties with the highest predicted news-desert risk in 2024,
# labeled by county names and state abbreviations.

county_names <- tigris::counties(cb = TRUE, year = 2024) |>
  sf::st_drop_geometry() |>
  select(
    county_fips = GEOID,
    county_name = NAME,
    state_fips = STATEFP
  )

state_names <- tigris::states(cb = TRUE, year = 2024) |>
  sf::st_drop_geometry() |>
  select(   # Get state abbreviations
    state_fips = STATEFP,
    state_abbr = STUSPS
  )

top20 <- results24 |>
  arrange(desc(.pred_desert)) |>
  slice_head(n = 20) |>
  left_join(county_names, by = "county_fips") |>
  left_join(state_names, by = "state_fips") |>
  mutate(county_label = paste0(county_name, " County, ", state_abbr)) # Add county and state names to top 20

write_csv(top20, file.path(out_dir, "table_2024_top20.csv"))

fig4 <- top20 |>
  mutate(county_label = fct_reorder(county_label, .pred_desert)) |>
  ggplot(aes(.pred_desert, county_label)) +
  geom_col(fill = col_orange, width = 0.75) +
  scale_x_continuous(labels = percent_format(accuracy = 1)) +
  labs(
    title = "20 counties with the highest predicted 2024 risk",
    subtitle = "County-level model estimates, not observed newspaper closures",
    x = "Predicted probability",
    y = NULL,
    caption = source_note
  ) +
  theme_pub()

save_fig(fig4, "fig4_top20_counties.png", w = 10, h = 7)


# Fig5: Comparison of predicted 2024 news-desert probabilities
# by observed 2020 newspaper status, not actual transitions.

status20 <- read_csv('data/clean/analysis_data.csv',
                     col_types = cols(county_fips = col_character())) |>
  filter(year == 2020, keep_fips(county_fips)) |>
  select(county_fips, has_paper_2020 = has_paper)

comparison <- results24 |>
  left_join(status20, by = 'county_fips') |>
  filter(!is.na(has_paper_2020))

write_csv(comparison, file.path(out_dir, 'table_2024_vs_2020_status.csv'))

fig5 <- ggplot(comparison, aes(has_paper_2020, .pred_desert, fill = has_paper_2020)) +
  geom_boxplot(width = 0.5, outlier.alpha = 0.25, show.legend = FALSE) +
  scale_x_discrete(labels = c(no = "NO", yes = "YES")) +
  scale_y_continuous(labels = percent_format(accuracy = 1)) +
  scale_fill_manual(values = c(no = col_red, yes = col_blue)) +
  labs(title = 'Some counties with newspapers in 2020 show high predicted risk in 2024',
       subtitle = '2020 newspaper status is used for comparison only, not as a model predictor',
       x = 'Had a newspaper in 2020?', y = 'Predicted 2024 desert probability',
       caption = source_note) + theme_pub()

save_fig(fig5, 'fig5_risk_by_2020_status.png')


# Fig6: Geographic distribution of predicted 2024 news-desert probabilities
# across U.S. counties in the contiguous United States,
# with unmodeled counties shown in gray.

counties_sf <- tigris::counties(cb = TRUE, year = 2024, class = 'sf') |>
  filter(!STATEFP %in% c('02','15','60','66','69','72','78')) |>
  left_join(results24, by = c('GEOID' = 'county_fips'))

states_sf <- tigris::states(cb = TRUE, year = 2024, class = 'sf') |>
  filter(!STUSPS %in% c('AK','HI','PR','VI','GU','MP','AS'))

fig6 <- ggplot() +
  geom_sf(data = counties_sf, aes(fill = .pred_desert), color = 'white', linewidth = 0.03) +
  geom_sf(data = states_sf, fill = NA, color = ink_3, linewidth = 0.2) +
  scale_fill_gradient(low = '#e3eff6', high = col_red, labels = percent,
                      na.value = '#eeeeee', name = 'Predicted risk',
                      guide = guide_colorbar(
                        barwidth = unit(10, 'cm'), 
                        barheight = unit(0.4, 'cm'))) +
  coord_sf(xlim = c(-125,-66), ylim = c(24,50), expand = FALSE) +
  labs(title = 'Predicted probability of a news desert in 2024',
       subtitle = 'Random forest trained on 2014–2020 snapshots; gray = not modeled',
       caption = paste(source_note, 'Forecasts are not observed newspaper closures.')) +
  theme_pub() + theme(axis.text = element_blank(), axis.title = element_blank(),
                      panel.grid.major = element_blank(), panel.grid.minor = element_blank(),
                      legend.position = 'bottom')

save_fig(fig6, 'fig6_probability_map.png', w = 12, h = 7.5)

# Summary
summary24 <- results24 |>
  summarize(n_counties = n(),
            mean_risk = mean(.pred_desert),
            median_risk = median(.pred_desert),
            flagged_at_17pct = sum(.pred_desert >= 0.17),
            flagged_at_23pct = sum(.pred_desert >= 0.23))
write_csv(summary24, file.path(out_dir, 'table_2024_summary.csv'))
print(summary24)
