library(tidyverse)
library(tidymodels)
library(probably)
library(vip)
library(scales)
tidymodels_prefer()


set.seed(8009)
dir.create("output/04_ml_models", recursive = TRUE, showWarnings = FALSE)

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




# identifying the predictors and creating labels
predictors <- c(
  "log_pop", "median_hh_inc", "poverty_rate",
  "share_under_18", "share_65_over",
  "share_white", "share_black", "share_hispanic", "share_asian", "share_foreign_born",
  "share_no_hs", "share_bach_degree", "share_grad_degree",
  "dem_share_2party", "competitiveness", "turnout_vap"
)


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

circ_labels <- c(var_labels, log_pop = "Population (log)")



# random forest for news deserts, testing whether county demographics and politics can predict which counties are news deserts
# trained on 2014-2018 and tested on 2020

# data and split
desert_data <- df |>
  select(county_fips, year, desert, all_of(predictors)) |>
  arrange(year)

count(desert_data, year) # check that they are all 2979

desert_split <- initial_time_split(data = desert_data, prop = 0.75)
desert_train <- training(desert_split)

# cross validation folds
desert_folds <- group_vfold_cv(data = desert_train, group = county_fips, v = 5)

# recipe
desert_rec <- recipe(formula = desert ~ ., data = desert_train) |>
  update_role(county_fips, year, new_role = "id") |>
  step_impute_median(all_numeric_predictors())

# model and workflow
desert_spec <- rand_forest(mtry = tune(), min_n = tune(), trees = 500) |>
  set_engine(engine = "ranger", importance = "permutation") |>
  set_mode(mode = "classification")

desert_wf <- workflow() |>
  add_recipe(recipe = desert_rec) |>
  add_model(spec = desert_spec)

# tuning
desert_tune <- tune_grid(desert_wf, resamples = desert_folds, grid = 10, metrics = metric_set(pr_auc))

show_best(desert_tune, metric = "pr_auc")

desert_final <- desert_wf |>
  finalize_workflow(select_best(desert_tune, metric = "pr_auc")) |>
  last_fit(split = desert_split, metrics = metric_set(pr_auc))

collect_metrics(desert_final)

# Save the selected hyperparameters
write_csv(
  select_best(desert_tune, metric = "pr_auc"),
  "output/04_ml_models/desert_rf_best_params.csv"
)

# testing it against the baseline
desert_preds <- augment(desert_final) |>
  left_join(df |> filter(year == 2018) |> transmute(county_fips, persistence = as.numeric(desert == "desert")),
            by = "county_fips")

count(desert_preds, desert, persistence)
pr_auc(desert_preds, truth = desert, persistence)

write_csv(
  desert_preds |>
    select(county_fips, year, desert, .pred_desert),
  "output/04_ml_models/desert_rf_predictions_2020.csv"
)

# Fig5: precision recall curve
prevalence <- mean(desert_preds$desert == "desert")

persist_pt <- desert_preds |>
  summarize(
    precision = mean(desert[persistence == 1] == "desert"),
    recall    = mean(persistence[desert == "desert"] == 1)
  )


fig5 <- desert_preds |>
  pr_curve(truth = desert, .pred_desert) |>
  ggplot(aes(x = recall, y = precision)) +
  geom_hline(yintercept = prevalence, linetype = "22", color = ink_3, linewidth = 0.4) +
  geom_path(color = col_orange, linewidth = 0.9) +
  geom_point(data = persist_pt, shape = 21, size = 3.8, fill = ink, color = "white", stroke = 0.9) +
  annotate("text", x = 0, y = prevalence + 0.03, hjust = 0, size = 3, color = ink_3,
           label = "Random guessing") +
  annotate("text", x = 0.50, y = 0.62, hjust = 0, size = 3.4, color = col_orange, fontface = "bold",
           label = "Random forest") +
  annotate("text", x = persist_pt$recall - 0.03, y = persist_pt$precision, hjust = 1, size = 3.4,
           color = ink, fontface = "bold", label = "Copying 2018") +
  scale_x_continuous(labels = percent, limits = c(0, 1)) +
  scale_y_continuous(labels = percent, limits = c(0, 1)) +
  labs(
    title    = "A county's past predicts news deserts better than its demographics",
    subtitle = "Predicting 2020 news deserts: random forest, trained on 2014-2018 data",
    x        = "Recall (share of actual news deserts identified)",
    y        = "Precision (share of flagged counties that are deserts)",
    caption  = str_glue("{source_note}\nTest set: {comma(nrow(desert_preds))} counties in 2020, Alaska and Virginia are excluded.")
  ) +
  coord_equal() +
  theme_pub()
  

fig5
ggsave("output/04_ml_models/fig5_pr_curve.png", fig5, width = 8.5, height = 6.2, dpi = 320, bg = "white")


desert_results <- tibble(
  model  = c("Random guessing",
             "Random forest, cross-validation",
             "Random forest, 2020 test",
             "Copying 2018 status"),
  pr_auc = c (prevalence,
              show_best(desert_tune, metric = "pr_auc", n = 1)$mean,
              collect_metrics(desert_final)$.estimate,
              pr_auc(desert_preds, truth = desert, persistence)$.estimate)
)

desert_results
write_csv(desert_results, "output/04_ml_models/table_desert_prediction.csv")

capture.output(
  show_best(desert_tune, metric = "pr_auc"),
  collect_metrics(desert_final),
  count(desert_preds, desert, persistence),
  persist_pt,
  vip::vi(extract_fit_parsnip(desert_final)),
  file = "output/04_ml_models/desert_rf_output.txt"
)


# random forest for circulation
# how many copies circulate per 100 households, among counties with at least one newspaper
# same design as the desert model: trained on 2014-2018, tested on 2020, CV folds grouped by county

# rsq_trad = 1 - SSE/SST, comparable across all models (rsq is NA for a constant prediction)
circ_metrics <- metric_set(rsq_trad, rmse, mae)


# data: same sample as the OLS in 03 
circ_data_all <- df |>
  filter(has_paper == "yes", !is.na(circ_per_100hh), !circ_outlier) |>
  mutate(log_circ = log1p(circ_per_100hh)) 

circ_data <- circ_data_all |>
  select(county_fips, year, log_circ, all_of(predictors)) |>
  arrange(year)

count(circ_data, year) 

circ_split <- make_splits(
  x = filter(circ_data, year <= 2018),
  assessment = filter(circ_data, year ==2020) # split by year
)
circ_train <- training(circ_split)
circ_test <- testing(circ_split) 

# cross validation folds
circ_folds <- group_vfold_cv(data = circ_train, group = county_fips, v = 5)

# recipe
circ_rec <- recipe (formula = log_circ ~., data = circ_train) |>
  update_role(county_fips, year, new_role = "id") |>
  step_impute_median(all_numeric_predictors())

# model and workflow
circ_spec <- rand_forest(mtry = tune(), min_n = tune(), trees = 500) |>
  set_engine(engine = "ranger", importance = "permutation") |>
  set_mode(mode = "regression")

circ_wf <- workflow() |>
  add_recipe(recipe = circ_rec) |>
  add_model(spec = circ_spec)

circ_lm_wf <- workflow() |>
  add_recipe(recipe = circ_rec) |>
  add_model(spec = linear_reg() |> set_engine(engine = "lm"))

# tuning
circ_tune <- tune_grid(circ_wf, resamples = circ_folds, grid = 10, metrics = circ_metrics)
show_best(circ_tune, metric = "rmse")

circ_lm_cv <- fit_resamples(circ_lm_wf, resamples = circ_folds, metrics = circ_metrics)
collect_metrics(circ_lm_cv)


# final fits on 2014-2018, evaluated on 2020
circ_final_wf <- finalize_workflow(circ_wf, select_best(circ_tune, metric = "rmse"))

circ_final    <- last_fit(circ_final_wf, split = circ_split, metrics = circ_metrics)
circ_lm_final <- last_fit(circ_lm_wf,    split = circ_split, metrics = circ_metrics)

collect_metrics(circ_final)
collect_metrics(circ_lm_final)

# testing it against the baselines
circ_preds <- augment(circ_final) |>
  select(county_fips, log_circ, rf = .pred) |>
  left_join(augment(circ_lm_final) |> select(county_fips, lm = .pred), by = "county_fips") |>
  mutate(mean_only = mean(circ_train$log_circ)) |>
  left_join(circ_train |> filter(year == 2018) |> select(county_fips, persist = log_circ),
            by = "county_fips") |>
  mutate(has_2018 = !is.na(persist)) # copying 2018 only works for counties in the 2018 sample

count(circ_preds, has_2018)


# scoring every model on two samples: all 2020 counties, and counties also in 2018 (fair comparison with copying)
circ_long <- circ_preds |>
  pivot_longer(c(rf, lm, mean_only, persist), names_to = "model", values_to = ".pred")

circ_long <- bind_rows(
  circ_long |> filter(model != "persist") |> mutate(sample = "All 2020 counties"),
  circ_long |> filter(has_2018)           |> mutate(sample = "Counties also in 2018 sample")
) |>
  group_by(sample, model)

circ_results <- circ_long |>
  circ_metrics(truth = log_circ, estimate = .pred) |>
  select(sample, model, .metric, .estimate) |>
  pivot_wider(names_from = .metric, values_from = .estimate) |>
  left_join(
    circ_long |> summarize(n = n(),
                           rmse_per_100hh = rmse_vec(expm1(log_circ), expm1(.pred)), # original scale
                           .groups = "drop"),
    by = c("sample", "model")
  ) |>
  mutate(model = recode(model,
                        rf        = "Random forest",
                        lm        = "Linear regression",
                        mean_only = "Predicting the mean",
                        persist   = "Copying 2018 circulation")) |>
  relocate(sample, model, n) |>
  arrange(sample, rmse)

circ_results
write_csv(circ_results, "output/04_ml_models/table_circ_prediction.csv")


# Fig6: model comparison on the 2020 test set (counties also in 2018, so all four models are comparable)
fig6_data <- circ_results |>
  filter(sample == "Counties also in 2018 sample") |>
  mutate(model = fct_reorder(model, rsq_trad))

fig6 <- ggplot(fig6_data, aes(rsq_trad, model)) +
  geom_vline(xintercept = 0, color = ink_3, linewidth = 0.4) +
  geom_segment(aes(x = 0, xend = rsq_trad, yend = model), color = "#c9c8c2", linewidth = 0.7) +
  geom_point(aes(fill = model == "Random forest"), shape = 21, size = 3.8, color = "white", stroke = 0.9) +
  geom_text(aes(label = sprintf("%.2f", rsq_trad)), hjust = -0.6, size = 3.2, color = ink_2) +
  scale_fill_manual(values = c(`TRUE` = col_orange, `FALSE` = ink_2), guide = "none") +
  scale_x_continuous(limits = c(min(0, min(fig6_data$rsq_trad)), 1.05), breaks = seq(0, 1, 0.25)) +
  labs(
    title    = "Past circulation predicts 2020 better than demographics",
    subtitle = "Share of variation in log circulation per 100 households explained in 2020 (R²)",
    x        = "R² on 2020 test set",
    y        = NULL,
    caption  = str_glue("Models trained on 2014-2018. Test set: {comma(sum(circ_preds$has_2018))} counties with a newspaper in both 2018 and 2020.\n",
                        "Counties with no circulation data or more than 250 copies per 100 households excluded. Alaska and Virginia are excluded.\n{source_note}")
  ) +
  theme_pub() +
  theme(panel.grid.major.y = element_blank())

fig6 # 
ggsave("output/04_ml_models/fig6_circ_model_comparison.png", fig6, width = 8.5, height = 4.6, dpi = 320, bg = "white")


# Fig7: predicted vs actual circulation, random forest, 2020
circ_breaks <- c(1, 5, 10, 25, 50, 100, 250)

fig7 <- ggplot(circ_preds, aes(log_circ, rf)) +
  geom_abline(slope = 1, intercept = 0, color = ink_3, linetype = "22", linewidth = 0.4) +
  geom_point(color = col_orange, alpha = 0.35, size = 1.3) +
  scale_x_continuous(breaks = log1p(circ_breaks), labels = circ_breaks) +
  scale_y_continuous(breaks = log1p(circ_breaks), labels = circ_breaks) +
  coord_equal(xlim = log1p(c(1, 260)), ylim = log1p(c(1, 260))) +
  labs(
    title    = "The model pulls predictions toward the middle",
    subtitle = "Random forest, 2020, copies per 100 households (log scale)",
    x        = "Actual circulation",
    y        = "Predicted circulation",
    caption  = str_glue("Dashed line: perfect prediction. Points above the line are over-predicted, points below are under-predicted.\n",
                        "{comma(nrow(circ_preds))} counties with a newspaper in 2020.\n{source_note}")
  ) +
  theme_pub()


fig7 # 
ggsave("output/04_ml_models/fig7_circ_pred_vs_actual.png", fig7, width = 7, height = 7, dpi = 320, bg = "white")





