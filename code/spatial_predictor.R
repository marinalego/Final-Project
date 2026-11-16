# 1. Load packages
library(tidyverse)
library(tigris)
library(sf)

# 2. Load county boundaries
options(tigris_use_cache = TRUE)

counties_sf <- counties(
  cb = TRUE,
  year = 2024,
  class = "sf"
) |>
  filter(!STATEFP %in% c("02", "15"))

# 3. Check county boundaries
nrow(counties_sf)

# 4. Identify neighboring counties
neighbors <- st_touches(counties_sf)

# 5. Count neighboring counties
counties_sf <- counties_sf |>
  mutate(
    n_neighbors = lengths(neighbors)
  )

# 6. Check results
counties_sf |>
  st_drop_geometry() |>
  select(GEOID, NAME, n_neighbors) |>
  head(10)


# 7. Prepare news desert status
desert_status <- analysis_data |>
  mutate(
    is_desert = if_else(
      has_paper == "no", 1L, 0L,
      missing = NA_integer_
    )
  ) |>
  select(county_fips, year, is_desert)

# 8. Check results
desert_status |>
  count(year, is_desert)

# 9. Create county-neighbor pairs
neighbor_pairs <- tibble(
  county_fips = counties_sf$GEOID,
  neighbor_index = neighbors
) |>
  tidyr::unnest_longer(
    neighbor_index,
    values_to = "neighbor_id"
  ) |>
  mutate(
    neighbor_fips = counties_sf$GEOID[neighbor_id]
  ) |>
  select(county_fips, neighbor_fips)

# 10. Check neighbor pairs
neighbor_pairs |>
  head(10)

# 11. Calculate spatial lag by year
spatial_lag <- neighbor_pairs |>
  left_join(
    desert_status |>
      rename(
        neighbor_fips = county_fips
      ),
    by = "neighbor_fips",
    relationship = "many-to-many"
  ) |>
  group_by(county_fips, year) |>
  summarize(
    neighbor_desert_share = if (
      all(is.na(is_desert))
    ) NA_real_ else mean(is_desert, na.rm = TRUE),
    n_valid_neighbors = sum(!is.na(is_desert)),
    .groups = "drop"
  )

# 12. Check results
spatial_lag |>
  head(10)

# 13. Create lagged spatial predictor
spatial_lag_predictor <- spatial_lag |>
  mutate(
    year = case_when(
      year == 2014 ~ 2016,
      year == 2016 ~ 2018,
      year == 2018 ~ 2020,
      year == 2020 ~ 2024,
      TRUE ~ NA_real_
    )
  ) |>
  filter(!is.na(year)) |>
  select(
    county_fips,
    year,
    neighbor_desert_share,
    n_valid_neighbors
  )

# 14. Check results
spatial_lag_predictor |>
  count(year)

spatial_lag_predictor |>
  head(10)

# 15. Add spatial predictor to analysis data
analysis_spatial <- analysis_data |>
  left_join(
    spatial_lag_predictor |>
      select(county_fips, year, neighbor_desert_share),
    by = c("county_fips", "year")
  )

# 16. Check spatial predictor coverage
analysis_spatial |>
  group_by(year) |>
  summarize(
    total = n(),
    available = sum(!is.na(neighbor_desert_share)),
    missing = sum(is.na(neighbor_desert_share)),
    mean_spatial_lag = mean(
      neighbor_desert_share,
      na.rm = TRUE
    ),
    .groups = "drop"
  )

# 17. Prepare spatial modeling data
spatial_model_data <- analysis_spatial |>
  filter(
    year >= 2016,
    !is.na(neighbor_desert_share)
  )

# 18. Check observations
spatial_model_data |>
  count(year)

# 19. Check spatial predictor
summary(
  spatial_model_data$neighbor_desert_share
)

# 20. Check existing predictors
predictors

# 21. Check modeling data columns
names(spatial_model_data)

# 22. Check target variable
spatial_model_data |>
  count(year, has_paper)

# 23. Prepare predictor lists
baseline_predictors <- setdiff(
  predictors,
  "neighbor_desert_share"
)

spatial_predictors <- union(
  baseline_predictors,
  "neighbor_desert_share"
)

# 24. Check predictor lists
length(baseline_predictors)
length(spatial_predictors)

setdiff(
  spatial_predictors,
  baseline_predictors
)

# 25. Prepare modeling dataset
model_data <- spatial_model_data |>
  mutate(
    desert = factor(
      if_else(has_paper == "no", "yes", "no"),
      levels = c("yes", "no")
    )
  )

# 26. Create missing predictors
model_data <- model_data |>
  mutate(
    log_pop = log(population),
    va_city = as.integer(
      str_starts(county_fips, "51") &
        as.integer(str_sub(county_fips, 3, 5)) >= 510
    )
  )

# 27. Split training and test datasets
spatial_train <- model_data |>
  filter(year %in% c(2016, 2018))

spatial_test <- model_data |>
  filter(year == 2020)

# 28. Create baseline recipe
baseline_recipe <- recipe(
  desert ~ .,
  data = spatial_train |>
    select(desert, all_of(baseline_predictors))
) |>
  step_impute_median(all_numeric_predictors()) |>
  step_normalize(all_numeric_predictors())

# 29. Create spatial recipe
spatial_recipe <- recipe(
  desert ~ .,
  data = spatial_train |>
    select(desert, all_of(spatial_predictors))
) |>
  step_impute_median(all_numeric_predictors()) |>
  step_normalize(all_numeric_predictors())

# 30. Create baseline workflow
baseline_workflow <- workflow() |>
  add_recipe(baseline_recipe) |>
  add_model(rf_model)

# 31. Create spatial workflow
spatial_workflow <- workflow() |>
  add_recipe(spatial_recipe) |>
  add_model(rf_model)

# 32. Fit baseline model
set.seed(8009)

baseline_fit <- fit(
  baseline_workflow,
  data = spatial_train
)

# 33. Fit spatial model
set.seed(8009)

spatial_fit <- fit(
  spatial_workflow,
  data = spatial_train
)

# 34. Predict using baseline model
baseline_pred <- predict(
  baseline_fit,
  new_data = spatial_test,
  type = "prob"
)

# 35. Predict using spatial model
spatial_pred <- predict(
  spatial_fit,
  new_data = spatial_test,
  type = "prob"
)

# 36. Calculate PR-AUC
baseline_pr <- pr_auc_vec(
  truth = spatial_test$desert,
  estimate = baseline_pred$.pred_yes,
  event_level = "first"
)

spatial_pr <- pr_auc_vec(
  truth = spatial_test$desert,
  estimate = spatial_pred$.pred_yes,
  event_level = "first"
)

# 37. Prepare model predictions
baseline_results <- spatial_test |>
  select(desert) |>
  bind_cols(baseline_pred) |>
  mutate(model = "Baseline Model")

spatial_results <- spatial_test |>
  select(desert) |>
  bind_cols(spatial_pred) |>
  mutate(model = "Spatial Model")

# 38. Combine predictions
comparison_results <- bind_rows(
  baseline_results,
  spatial_results
)

# 39. Create PR curves
fig_spatial_pr <- comparison_results |>
  group_by(model) |>
  pr_curve(
    truth = desert,
    .pred_yes,
    event_level = "first"
  ) |>
  autoplot() +
  labs(
    title = "Precision-Recall Curves: Baseline vs. Spatial Model",
    subtitle = "Predicting News Deserts in 2020",
    x = "Recall",
    y = "Precision",
    color = "Model"
  ) +
  theme_minimal(base_size = 12) +
  theme(
    panel.grid = element_blank(),
    plot.title = element_text(face = "bold")
  )

fig_spatial_pr

ggsave(
  "output/spatial_prediction/fig_spatial_pr_comparison.png",
  plot = fig_spatial_pr,
  width = 7,
  height = 5,
  dpi = 300
)

# 40. Add spatial predictor to 2024 data
prediction_2024_spatial <- prediction_2024 |>
  left_join(
    spatial_lag_predictor |>
      filter(year == 2024) |>
      select(county_fips, neighbor_desert_share),
    by = "county_fips"
  )

# 41. Train spatial model using 2016-2020 data
set.seed(8009)

spatial_fit_2024 <- fit(
  spatial_workflow,
  data = model_data
)

# 42. Add predictors to 2024 data
prediction_2024_spatial <- prediction_2024_spatial |>
  mutate(
    log_pop = log(population),
    va_city = as.integer(
      str_starts(county_fips, "51") &
        as.integer(str_sub(county_fips, 3, 5)) >= 510
    )
  )

# 43. Predict 2024 news desert probabilities
spatial_pred_2024 <- predict(
  spatial_fit_2024,
  new_data = prediction_2024_spatial,
  type = "prob"
)

# 44. Combine predictions with county data
spatial_results_2024 <- prediction_2024_spatial |>
  select(county_fips) |>
  bind_cols(spatial_pred_2024) |>
  mutate(
    predicted_desert = if_else(
      .pred_yes >= 0.25,
      "Predicted desert",
      "Not predicted desert"
    )
  )

# 45. Train baseline model using 2016-2020 data
set.seed(8009)

baseline_fit_2024 <- fit(
  baseline_workflow,
  data = model_data
)

# 46. Predict 2024 using baseline model
baseline_pred_2024 <- predict(
  baseline_fit_2024,
  new_data = prediction_2024_spatial,
  type = "prob"
)

# 47. Compare 2024 predictions
comparison_spatial_2024 <- prediction_2024_spatial |>
  select(county_fips) |>
  mutate(
    prob_baseline = baseline_pred_2024$.pred_yes,
    prob_spatial = spatial_pred_2024$.pred_yes
  ) |>
  mutate(
    baseline_desert = prob_baseline >= 0.25,
    spatial_desert = prob_spatial >= 0.25,
    changed = baseline_desert != spatial_desert,
    probability_change = prob_spatial - prob_baseline
  )

# 48. Summarize prediction differences
comparison_spatial_2024 |>
  summarize(
    total = n(),
    baseline_deserts = sum(baseline_desert),
    spatial_deserts = sum(spatial_desert),
    changed_counties = sum(changed),
    mean_probability_change = mean(probability_change)
  )

# fig. spatial comparision
fig_spatial_comparison <- ggplot(
  comparison_spatial_2024,
  aes(
    x = prob_baseline,
    y = prob_spatial
  )
) +
  geom_point(
    alpha = 0.35,
    color = "steelblue",
    size = 1.5
  ) +
  geom_abline(
    slope = 1,
    intercept = 0,
    linetype = "dashed",
    color = "gray50"
  ) +
  coord_equal(
    xlim = c(0, 1),
    ylim = c(0, 1)
  ) +
  labs(
    title = "2024 News Desert Predictions",
    subtitle = "Baseline vs. Spatial Random Forest Model",
    x = "Baseline Predicted Probability",
    y = "Spatial Predicted Probability"
  ) +
  theme_minimal(base_size = 12) +
  theme(
    panel.grid = element_blank(),
    plot.title = element_text(face = "bold")
  )

fig_spatial_comparison

ggsave(
  "output/spatial_prediction/fig_spatial_comparison.png",
  plot = fig_spatial_comparison,
  width = 7,
  height = 5,
  dpi = 300
)

# fig. importance plot
spatial_importance <- spatial_fit_2024 |>
  extract_fit_engine() |>
  (\(x) x$variable.importance)()

# Prepare importance data
importance_data <- tibble(
  variable = names(spatial_importance),
  importance = as.numeric(spatial_importance)
) |>
  arrange(desc(importance))

# Create variable importance plot
fig_importance <- importance_data |>
  slice_max(importance, n = 15) |>
  ggplot(aes(
    x = reorder(variable, importance),
    y = importance,
    fill = variable == "neighbor_desert_share"
  )) +
  geom_col() +
  coord_flip() +
  scale_fill_manual(
    values = c("gray65", "steelblue"),
    guide = "none"
  ) +
  labs(
    title = "Random Forest Variable Importance",
    subtitle = "Spatial Model for 2024 News Desert Prediction",
    x = NULL,
    y = "Variable Importance (Impurity)"
  ) +
  theme_minimal(base_size = 12) +
  theme(
    panel.grid = element_blank(),
    plot.title = element_text(face = "bold")
  )

fig_importance

ggsave(
  "output/spatial_prediction/fig_spatial_importance.png",
  plot = fig_importance,
  width = 8,
  height = 6,
  dpi = 300
)

# fig. spatial changes
map_changes <- counties_sf |>
  left_join(
    comparison_spatial_2024 |>
      mutate(
        change_type = case_when(
          !baseline_desert & spatial_desert ~ "Newly predicted desert",
          baseline_desert & !spatial_desert ~ "No longer predicted desert",
          TRUE ~ "No change"
        )
      ) |>
      select(county_fips, change_type),
    by = c("GEOID" = "county_fips")
  )

# Create classification change map
fig_spatial_changes <- ggplot(map_changes) +
  geom_sf(
    aes(fill = change_type),
    color = "white",
    linewidth = 0.03
  ) +
  scale_fill_manual(
    values = c(
      "Newly predicted desert" = "#E64B50",
      "No longer predicted desert" = "#4C78A8",
      "No change" = "#E0E0E0"
    ),
    na.value = "white"
  ) +
  coord_sf(
    xlim = c(-125, -66),
    ylim = c(24, 50),
    expand = FALSE
  ) +
  labs(
    title = "Changes in 2024 News Desert Predictions",
    subtitle = "Effect of Adding a Spatial Predictor",
    fill = NULL,
    caption = "Classification threshold: 0.25"
  ) +
  theme_minimal(base_size = 12) +
  theme(
    panel.grid = element_blank(),
    axis.text = element_blank(),
    axis.title = element_blank(),
    legend.position = "bottom",
    plot.title = element_text(face = "bold")
  )

fig_spatial_changes

ggsave(
  "output/spatial_prediction/fig_spatial_changes.png",
  plot = fig_spatial_changes,
  width = 12,
  height = 8,
  dpi = 300
)