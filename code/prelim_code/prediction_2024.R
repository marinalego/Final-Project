library(tidyverse)

# 1. Load cleaned data
census <- read_csv("data/clean/census_data.csv",
                   col_types = cols(county_fips = col_character()))

election <- read_csv("data/clean/election_data.csv",
                     col_types = cols(county_fips = col_character()))

# 2. Filter 2024 data
census_2024 <- census |>
  filter(acs_year == 2024)

election_2024 <- election |>
  filter(election_year == 2024)

# 3. Merge using county FIPS
data_2024 <- census_2024 |>
  left_join(election_2024, by = "county_fips") |>
  rename(population = population.x) |>
  select(-population.y)

# 4. Check total observations
nrow(data_2024)

# 5. Check missing election data
data_2024 |>
  summarize(
    missing_election = sum(is.na(dem_share_2party)),
    missing_turnout = sum(is.na(turnout_vap))
  )

# 6. Check Connecticut
data_2024 |>
  filter(str_starts(county_fips, "09")) |>
  select(county_fips, population, dem_share_2party, turnout_vap)

# 7. Exclude Connecticut and Alaska
prediction_2024 <- data_2024 |>
  filter(
    !str_starts(county_fips, "09"),
    !str_starts(county_fips, "02"),
    county_fips != "15005"
  )

# 8. Check missing election data
prediction_2024 |>
  filter(is.na(dem_share_2party)) |>
  select(county_fips, population)

# 9. Check missing turnout by population size
prediction_2024 |>
  filter(is.na(turnout_vap)) |>
  summarize(
    total_missing = n(),
    small_counties = sum(population < 4000, na.rm = TRUE),
    larger_counties = sum(population >= 4000, na.rm = TRUE)
  )

# 10. Prepare predictors for 2024

prediction_2024 <- prediction_2024 |>
  mutate(
    year = 2024,
    log_pop = log(population),
    va_city = as.integer(
      str_starts(county_fips, "51") &
        as.integer(str_sub(county_fips, 3, 5)) >= 510
    )
  )

# Same predictors as analysis.R
predictors <- c(
  "log_pop", "median_hh_inc", "poverty_rate",
  "median_age", "share_under_18", "share_65_over",
  "share_white", "share_black", "share_hispanic",
  "share_asian", "share_aian", "share_foreign_born",
  "share_no_hs", "share_bach_degree", "share_grad_degree",
  "dem_share_2party", "competitiveness", "turnout_vap",
  "va_city"
)

# Select variables for prediction
prediction_2024 <- prediction_2024 |>
  select(county_fips, year, all_of(predictors))

# 11. Load training data
library(tidymodels)
tidymodels_prefer()

train_2024 <- read_csv(
  "data/clean/analysis_data.csv",
  col_types = cols(county_fips = col_character())
) |>
  mutate(
    desert = factor(
      if_else(has_paper == "no", "desert", "paper"),
      levels = c("desert", "paper")
    ),
    log_pop = log(population),
    va_city = as.integer(
      str_starts(county_fips, "51") &
        as.integer(str_sub(county_fips, 3, 5)) >= 510
    )
  ) |>
  select(county_fips, year, desert, all_of(predictors))

# 12. Create recipe
rf_recipe <- recipe(desert ~ ., data = train_2024) |>
  update_role(county_fips, year, new_role = "id") |>
  step_impute_median(all_numeric_predictors()) |>
  step_normalize(all_numeric_predictors())

# 13. Define Random Forest
rf_model <- rand_forest(trees = 500, min_n = 5) |>
  set_engine("ranger", importance = "impurity", seed = 8009) |>
  set_mode("classification")

# 14. Create workflow and fit model
set.seed(8009)

rf_workflow <- workflow() |>
  add_recipe(rf_recipe) |>
  add_model(rf_model)

rf_final <- fit(rf_workflow, data = train_2024)

# 15. Predict 2024 news desert probabilities
pred_probs_2024 <- predict(
  rf_final,
  new_data = prediction_2024,
  type = "prob"
)

# 16. Combine predictions with county data
results_2024 <- prediction_2024 |>
  select(county_fips, year) |>
  bind_cols(pred_probs_2024)

# 17. Check prediction results
glimpse(results_2024)

# 18. Summary of predicted probabilities
results_2024 |>
  summarize(
    mean_prob = mean(.pred_desert),
    median_prob = median(.pred_desert),
    min_prob = min(.pred_desert),
    max_prob = max(.pred_desert)
  )

# 19. Classify predicted news deserts
results_2024 <- results_2024 |>
  mutate(
    predicted_desert = if_else(
      .pred_desert >= 0.25,
      "Predicted desert",
      "Not predicted desert"
    )
  )

# 20. Count predicted news deserts
results_2024 |>
  count(predicted_desert)

# 21. Check highest-risk counties
results_2024 |>
  arrange(desc(.pred_desert)) |>
  slice_head(n = 10)

# Count predicted news deserts
results_2024 |>
  count(predicted_desert)

# Predicted news deserts by state
results_2024 |>
  filter(predicted_desert == "Predicted desert") |>
  mutate(state_fips = str_sub(county_fips, 1, 2)) |>
  count(state_fips, sort = TRUE) |>
  slice_head(n = 10)

# 22. Check Virginia independent cities
results_2024 |>
  left_join(
    prediction_2024 |>
      select(county_fips, va_city),
    by = "county_fips"
  ) |>
  filter(str_starts(county_fips, "51")) |>
  group_by(va_city) |>
  summarize(
    total = n(),
    predicted_deserts = sum(.pred_desert >= 0.25),
    mean_probability = mean(.pred_desert),
    .groups = "drop"
  )


# 23. Create a model without va_city
rf_recipe_no_va <- rf_recipe |>
  step_rm(va_city)

rf_workflow_no_va <- workflow() |>
  add_recipe(rf_recipe_no_va) |>
  add_model(rf_model)

# 24. Fit the model
set.seed(8009)

rf_no_va <- fit(
  rf_workflow_no_va,
  data = train_2024
)

# 25. Predict 2024 probabilities
pred_no_va <- predict(
  rf_no_va,
  new_data = prediction_2024,
  type = "prob"
)

# 26. Compare predictions
comparison_2024 <- results_2024 |>
  select(county_fips, .pred_desert) |>
  rename(prob_with_va = .pred_desert) |>
  mutate(
    prob_without_va = pred_no_va$.pred_desert
  )

# 27. Compare predictions for Virginia
comparison_2024 <- comparison_2024 |>
  left_join(
    prediction_2024 |>
      select(county_fips, va_city),
    by = "county_fips"
  )

comparison_2024 |>
  filter(str_starts(county_fips, "51")) |>
  group_by(va_city) |>
  summarize(
    total = n(),
    mean_with_va = mean(prob_with_va),
    mean_without_va = mean(prob_without_va),
    deserts_with_va = sum(prob_with_va >= 0.25),
    deserts_without_va = sum(prob_without_va >= 0.25),
    .groups = "drop"
  )

# 28. Split training and test data
train_test <- train_2024 |>
  filter(year <= 2018)

test_2020 <- train_2024 |>
  filter(year == 2020)

# Check observations
nrow(train_test)
nrow(test_2020)

# 29. Train both models on 2014–2018 data
set.seed(8009)

rf_with_va_test <- fit(
  rf_workflow,
  data = train_test
)

rf_without_va_test <- fit(
  rf_workflow_no_va,
  data = train_test
)

# 30. Predict 2020 news deserts
pred_with_va_2020 <- predict(
  rf_with_va_test,
  new_data = test_2020,
  type = "prob"
)

pred_without_va_2020 <- predict(
  rf_without_va_test,
  new_data = test_2020,
  type = "prob"
)

# 31. Calculate PR-AUC
pr_with_va <- pr_auc_vec(
  truth = test_2020$desert,
  estimate = pred_with_va_2020$.pred_desert,
  event_level = "first"
)

pr_without_va <- pr_auc_vec(
  truth = test_2020$desert,
  estimate = pred_without_va_2020$.pred_desert,
  event_level = "first"
)

# 32. Compare model performance
tibble(
  model = c("With va_city", "Without va_city"),
  PR_AUC = c(pr_with_va, pr_without_va)
)


# 33. Load county boundaries
library(tigris)
library(sf)

options(tigris_use_cache = TRUE)

counties_map <- counties(
  cb = TRUE,
  year = 2024,
  class = "sf"
) |>
  filter(STATEFP != "02")

# 34. Merge predictions with map
map_2024 <- counties_map |>
  left_join(
    results_2024,
    by = c("GEOID" = "county_fips")
  )

# 35. Create Figure 9
states_map <- tigris::states(
  cb = TRUE,
  year = 2024,
  class = "sf"
) |>
  filter(!STUSPS %in% c("AK", "HI", "PR"))

fig9 <- ggplot() +
  geom_sf(
    data = map_2024,
    aes(fill = predicted_desert),
    color = "white",
    linewidth = 0.05
  ) +
  geom_sf(
    data = states_map,
    fill = NA,
    color = "gray55",
    linewidth = 0.35
  ) +
  scale_fill_manual(
    values = c(
      "Predicted desert" = "#E64B50",
      "Not predicted desert" = "#E0E0E0"
    ),
    na.value = "white"
  ) +
  coord_sf(
    xlim = c(-125, -66),
    ylim = c(24, 50),
    expand = FALSE
  ) +
  labs(
    title = "Predicted News Deserts in 2024",
    subtitle = "Random forest predictions using 2014–2020 data (threshold ≥ 0.25)",
    fill = NULL,
    caption = paste(
      "Sources: UNC News Deserts Database; ACS; MEDSL.",
      "Predictions are not observed newspaper closures."
    )
  ) +
  theme_minimal() +
  theme(
    panel.grid = element_blank(),
    axis.text = element_blank(),
    axis.title = element_blank(),
    legend.position = "bottom",
    plot.title = element_text(face = "bold", size = 16),
    plot.subtitle = element_text(size = 11),
    plot.caption = element_text(size = 9)
  )

fig9
ggsave(
  "output/fig9_predicted_news_deserts_2024.png",
  plot = fig9,
  width = 12,
  height = 8,
  dpi = 300
)
