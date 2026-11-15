
# 1. Load packages
library(tidyverse)
library(tidymodels)

# 2. Load data
analysis_data <- read_csv(
  "data/clean/analysis_data.csv",
  col_types = cols(county_fips = col_character())
)

# 3. Check available years
analysis_data |>
  count(year)

# 4. Check newspaper status
analysis_data |>
  count(year, has_paper)


# 5. Identify counties with newspapers in 2014
counties_2014 <- analysis_data |>
  filter(
    year == 2014,
    has_paper == "yes"
  )

# Check number of counties
nrow(counties_2014)


# 6. Get newspaper status in 2020
status_2020 <- analysis_data |>
  filter(year == 2020) |>
  select(
    county_fips,
    has_paper_2020 = has_paper
  )

# 7. Create newspaper loss dataset
transition_data <- counties_2014 |>
  inner_join(status_2020, by = "county_fips") |>
  mutate(
    lost_paper = factor(
      if_else(
        has_paper_2020 == "no",
        "yes",
        "no"
      ),
      levels = c("yes", "no")
    )
  )

# 8. Check newspaper losses
transition_data |>
  count(lost_paper)


# 9. Split training and test data
set.seed(8009)

transition_split <- initial_split(
  transition_data,
  prop = 0.8,
  strata = lost_paper
)

transition_train <- training(transition_split)
transition_test <- testing(transition_split)

# 10. Check class distribution
transition_train |>
  count(lost_paper)

transition_test |>
  count(lost_paper)


# 11. Define Random Forest model
rf_loss_model <- rand_forest(
  trees = 500,
  mtry = tune(),
  min_n = tune()
) |>
  set_engine("ranger") |>
  set_mode("classification")

# 12. Create recipe
loss_recipe <- recipe(
  lost_paper ~ .,
  data = transition_train
) |>
  update_role(
    county_fips,
    year,
    has_paper,
    has_paper_2020,
    new_role = "ID"
  ) |>
  step_zv(all_predictors())

# 13. Create workflow
loss_workflow <- workflow() |>
  add_recipe(loss_recipe) |>
  add_model(rf_loss_model)


# 14. Create cross-validation folds
set.seed(8009)

loss_folds <- vfold_cv(
  transition_train,
  v = 5,
  strata = lost_paper
)

# 15. Define tuning grid
loss_grid <- grid_regular(
  mtry(range = c(2L, 8L)),
  min_n(range = c(5L, 20L)),
  levels = 4
)

# 16. Tune Random Forest
set.seed(8009)

loss_tuned <- tune_grid(
  loss_workflow,
  resamples = loss_folds,
  grid = loss_grid,
  metrics = metric_set(pr_auc),
  control = control_grid(save_pred = TRUE)
)

# 17. Check tuning results
show_best(
  loss_tuned,
  metric = "pr_auc",
  n = 10
)

best_params <- select_best(
  loss_tuned,
  metric = "pr_auc"
)

# 18. Finalize Random Forest model
final_loss_workflow <- finalize_workflow(
  loss_workflow,
  best_params
)

# 19. Fit final model
set.seed(8009)

final_loss_fit <- fit(
  final_loss_workflow,
  data = transition_train
)

##-------------------------------------------------------
# 20. Predict newspaper loss on test data
loss_predictions <- predict(
  final_loss_fit,
  new_data = transition_test,
  type = "prob"
) |>
  bind_cols(
    transition_test |>
      select(county_fips, lost_paper)
  )

# 21. Check predictions
print(
  loss_predictions |>
    arrange(desc(.pred_yes)) |>
    head(10)
)

# 22. Evaluate test PR-AUC
loss_predictions |>
  pr_auc(
    truth = lost_paper,
    .pred_yes,
    event_level = "first"
  )

# 23. Classify predictions using 0.25 threshold
loss_predictions <- loss_predictions |>
  mutate(
    predicted_loss = factor(
      if_else(.pred_yes >= 0.25, "yes", "no"),
      levels = c("yes", "no")
    )
  )

# 24. Confusion matrix
conf_mat(
  loss_predictions,
  truth = lost_paper,
  estimate = predicted_loss
)

# 25. Compare classification thresholds
threshold_results <- tibble(
  threshold = c(0.05, 0.10, 0.15, 0.20, 0.25)
) |>
  mutate(
    recall = map_dbl(threshold, \(t) {
      sum(loss_predictions$.pred_yes >= t &
            loss_predictions$lost_paper == "yes") / sum(loss_predictions$lost_paper == "yes")
    }),
    precision = map_dbl(threshold, \(t) {
      tp <- sum(loss_predictions$.pred_yes >= t &
                  loss_predictions$lost_paper == "yes")
      predicted <- sum(loss_predictions$.pred_yes >= t)
      if (predicted == 0) NA_real_ else tp / predicted
    }),
    predicted_losses = map_int(threshold, \(t) {
      sum(loss_predictions$.pred_yes >= t)
    })
  )

print(threshold_results)
## --------------------------------------------
# fig. Threshold comparison
fig_threshold <- threshold_results |>
  pivot_longer(
    cols = c(recall, precision),
    names_to = "metric",
    values_to = "value"
  ) |>
  ggplot(aes(
    x = threshold,
    y = value,
    color = metric
  )) +
  geom_line(linewidth = 1) +
  geom_point(size = 3) +
  scale_y_continuous(
    labels = scales::percent
  ) +
  labs(
    title = "Model Performance by Classification Threshold",
    x = "Classification Threshold",
    y = "Score",
    color = "Metric"
  ) +
  theme_minimal() +
  theme(
    panel.grid.major.x = element_blank(),
    panel.grid.minor = element_blank(),
    panel.grid.major.y = element_line(
      color = "gray90",
      linewidth = 0.3
    ),
    legend.position = "bottom"
  )

fig_threshold

ggsave(
  "output/fig_threshold_comparison.png",
  plot = fig_threshold,
  width = 10,
  height = 6,
  dpi = 300
)

# fig. Precision-Recall Curve with random baseline
baseline <- mean(
  loss_predictions$lost_paper == "yes"
)

fig_pr_curve <- loss_predictions |>
  pr_curve(
    truth = lost_paper,
    .pred_yes,
    event_level = "first"
  ) |>
  autoplot() +
  geom_hline(
    yintercept = baseline,
    linetype = "dashed",
    color = "red",
    linewidth = 0.8
  ) +
  annotate(
    "text",
    x = 0.65,
    y = baseline + 0.06,
    label = "Random baseline = 0.026",
    color = "red"
  ) +
  labs(
    title = "Precision-Recall Curve",
    subtitle = "Predicting Newspaper Loss, 2014–2020",
    x = "Recall",
    y = "Precision"
  ) +
  theme_minimal()

fig_pr_curve

ggsave(
  "output/fig_pr_curve.png",
  plot = fig_pr_curve,
  width = 7,
  height = 5,
  dpi = 300
)

# fig. ROC Curve
fig_roc <- loss_predictions |>
  roc_curve(
    truth = lost_paper,
    .pred_yes,
    event_level = "first"
  ) |>
  autoplot() +
  labs(
    title = "ROC Curve: Newspaper Loss Prediction"
  ) +
  theme_minimal()

fig_roc

ggsave(
  "output/fig_roc_curve.png",
  plot = fig_roc,
  width = 7,
  height = 5,
  dpi = 300
)

# fig. Cumulative Gains Chart
gains_data <- loss_predictions |>
  arrange(desc(.pred_yes)) |>
  mutate(
    counties_checked = row_number() / n(),
    losses_found = cumsum(
      lost_paper == "yes"
    ) / sum(lost_paper == "yes")
  )

fig_gains <- ggplot(gains_data,
       aes(x = counties_checked, y = losses_found)) +
  geom_line(color = "steelblue", linewidth = 1) +
  geom_abline(
    slope = 1,
    intercept = 0,
    linetype = "dashed",
    color = "gray50"
  ) +
  scale_x_continuous(labels = scales::percent) +
  scale_y_continuous(labels = scales::percent) +
  labs(
    title = "Cumulative Gains: Identifying At-Risk Counties",
    x = "Share of Counties Ranked by Predicted Risk",
    y = "Share of Actual Newspaper Losses Identified"
  ) +
  theme_minimal()

fig_gains

ggsave(
  "output/fig_cumulative_gains.png",
  plot = fig_gains,
  width = 7,
  height = 5,
  dpi = 300
)