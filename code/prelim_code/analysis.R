# =============================================================================
# analysis.R

library(tidyverse)
library(tidymodels)
library(vip)
library(usmap)
library(scales)
library(ranger)
tidymodels_prefer()

set.seed(8009)
dir.create("output", showWarnings = FALSE)


# =============================================================================
# 1. Data

df <- read_csv("data/clean/analysis_data.csv", col_types = cols(county_fips = col_character())) |>
  mutate(
    desert  = factor(if_else(has_paper == "no", "desert", "paper"), levels = c("desert", "paper")),
    log_pop = log(population) #,
    #va_city = as.integer(str_starts(county_fips, "51") & as.integer(str_sub(county_fips, 3, 5)) >= 510)
  )

predictors <- c(
  "log_pop", "median_hh_inc", "poverty_rate",
  "median_age", "share_under_18", "share_65_over",
  "share_white", "share_black", "share_hispanic", "share_asian", "share_aian", "share_foreign_born",
  "share_no_hs", "share_bach_degree", "share_grad_degree",
  "dem_share_2party", "competitiveness", "turnout_vap" #,
  #"va_city"
)

# readable names for tables and figures
var_labels <- c(
  log_pop = "Population (log)", median_hh_inc = "Median household income",
  poverty_rate = "Poverty rate", median_age = "Median age",
  share_under_18 = "Under 18", share_65_over = "Aged 65 and over",
  share_white = "Non-Hispanic white", share_black = "Non-Hispanic Black",
  share_hispanic = "Hispanic", share_asian = "Non-Hispanic Asian",
  share_aian = "American Indian / Alaska Native", share_foreign_born = "Foreign-born",
  share_no_hs = "No high school diploma", share_bach_degree = "Bachelor's degree",
  share_grad_degree = "Graduate degree", dem_share_2party = "Democratic two-party vote share",
  competitiveness = "Two-party margin", turnout_vap = "Voter turnout (VAP)" #,
  #va_city = "Virginia independent city"
)

# check: desert share by year 
df |> count(year, desert) |> group_by(year) |> mutate(share = n / sum(n))



# =============================================================================
# 2. Classification: predicting news deserts

clf_data <- df |> select(county_fips, year, desert, all_of(predictors))
train_clf <- clf_data |> filter(year < 2020)
test_clf  <- clf_data |> filter(year == 2020)

# CV folds grouped by county: the same county never appears in both the training and validation part of a fold
folds_clf <- group_vfold_cv(train_clf, group = county_fips, v = 5)

clf_rec <- recipe(desert ~ ., data = train_clf) |>
  update_role(county_fips, year, new_role = "id") |>
  step_impute_median(all_numeric_predictors()) |>   # turnout is NA for counties < 4,000
  step_normalize(all_numeric_predictors())

logit_spec <- logistic_reg() |>
  set_engine("glm")

rf_spec <- rand_forest(trees = 500, min_n = 5) |>
  set_engine("ranger", importance = "impurity", seed = 8009) |>
  set_mode("classification")

clf_wfs <- list(
  logit = workflow(clf_rec, logit_spec),
  rf    = workflow(clf_rec, rf_spec)
)


clf_metrics <- metric_set(roc_auc, pr_auc, accuracy, precision, recall, f_meas)

cv_clf <- map(clf_wfs, \(wf) fit_resamples(wf, folds_clf, metrics = clf_metrics,
                                           control = control_resamples(save_pred = TRUE)))

cv_clf_summary <- map_dfr(cv_clf, collect_metrics, .id = "model") |>
  select(model, .metric, mean, std_err)
cv_clf_summary


# Choose a classification threshold on the CV predictions 
pick_threshold <- function(cv_result) {
  preds <- collect_predictions(cv_result)
  tibble(threshold = seq(0.05, 0.60, by = 0.01)) |>
    mutate(f1 = map_dbl(threshold, \(t) {
      est <- factor(if_else(preds$.pred_desert >= t, "desert", "paper"), levels = c("desert", "paper"))
      f_meas_vec(preds$desert, est)
    })) |>
    slice_max(f1, n = 1, with_ties = FALSE)
}

thresholds <- map_dfr(cv_clf, pick_threshold, .id = "model")
thresholds


# Final fit on 2014-2018, evaluate once on 2020 
clf_fits <- map(clf_wfs, \(wf) fit(wf, train_clf))

test_preds <- map_dfr(names(clf_fits), \(m) {
  thr <- thresholds$threshold[thresholds$model == m]
  augment(clf_fits[[m]], test_clf) |>
    mutate(
      model    = m,
      pred_05  = factor(if_else(.pred_desert >= 0.5, "desert", "paper"), levels = c("desert", "paper")),
      pred_thr = factor(if_else(.pred_desert >= thr, "desert", "paper"), levels = c("desert", "paper"))
    )
})

class_metrics <- metric_set(accuracy, precision, recall, f_meas)

clf_test_results <- bind_rows(
  test_preds |> group_by(model) |> class_metrics(truth = desert, estimate = pred_05)  |> mutate(cutoff = "0.50"),
  test_preds |> group_by(model) |> class_metrics(truth = desert, estimate = pred_thr) |> mutate(cutoff = "CV-tuned"),
  test_preds |> group_by(model) |> roc_auc(desert, .pred_desert) |> mutate(cutoff = "any"),
  test_preds |> group_by(model) |> pr_auc(desert, .pred_desert)  |> mutate(cutoff = "any")
) |>
  select(model, cutoff, .metric, .estimate) |>
  mutate(.estimate = round(.estimate, 3)) |>
  pivot_wider(names_from = .metric, values_from = .estimate)

clf_test_results
write_csv(clf_test_results, "output/table_classification_2020.csv")

# confusion matrix, random forest, CV-tuned cutoff
test_preds |>
  filter(model == "rf") |>
  conf_mat(truth = desert, estimate = pred_thr)



# =============================================================================
# 3. Regression: circulation per 1,000 residents (counties with a paper)

reg_data <- df |>
  filter(has_paper == "yes", !is.na(circ_per1k), !circ_outlier) |>
  mutate(log_circ = log1p(circ_per1k)) |>
  select(county_fips, year, log_circ, all_of(predictors))

train_reg <- reg_data |> filter(year < 2020)
test_reg  <- reg_data |> filter(year == 2020)
folds_reg <- group_vfold_cv(train_reg, group = county_fips, v = 5)

reg_rec <- recipe(log_circ ~ ., data = train_reg) |>
  update_role(county_fips, year, new_role = "id") |>
  step_impute_median(all_numeric_predictors()) |>
  step_normalize(all_numeric_predictors())

reg_wfs <- list(
  ols = workflow(reg_rec, linear_reg() |> set_engine("lm")),
  rf  = workflow(reg_rec, rand_forest(trees = 500, min_n = 5) |>
                   set_engine("ranger", importance = "impurity", seed = 8009) |>
                   set_mode("regression"))
)

reg_metrics <- metric_set(rmse, mae, rsq)

cv_reg_summary <- map_dfr(reg_wfs, \(wf) fit_resamples(wf, folds_reg, metrics = reg_metrics) |>
                            collect_metrics(), .id = "model") |>
  select(model, .metric, mean, std_err)
cv_reg_summary

reg_fits <- map(reg_wfs, \(wf) fit(wf, train_reg))

reg_preds <- map_dfr(names(reg_fits), \(m) augment(reg_fits[[m]], test_reg) |> mutate(model = m))

# baseline: predict the training median for every county
baseline <- test_reg |> mutate(model = "baseline (median)", .pred = median(train_reg$log_circ))

reg_test_results <- bind_rows(reg_preds, baseline) |>
  group_by(model) |>
  summarize(
    rmse_log  = rmse_vec(log_circ, .pred),
    mae_log   = mae_vec(log_circ, .pred),
    rsq       = if (sd(.pred) > 0) rsq_vec(log_circ, .pred) else NA_real_,
    mae_per1k = mae_vec(expm1(log_circ), expm1(.pred)),   # MAE in copies per 1,000 residents
    .groups = "drop"
  ) |>
  mutate(across(where(is.numeric), \(x) round(x, 3)))

reg_test_results
write_csv(reg_test_results, "output/table_regression_2020.csv")



# =============================================================================
# 4. Figures

ink <- "#0b0b0b"; ink_2 <- "#52514e"; ink_3 <- "#7a7974"; grid_col <- "#e9e8e4"; neutral <- "#e4e3df"
col_blue <- "#2a78d6"; col_orange <- "#eb6834"; col_red <- "#e34948"; col_amber <- "#eda100"

theme_pub <- function(base_size = 11) {
  theme_minimal(base_size = base_size) +
    theme(
      plot.title.position = "plot", plot.caption.position = "plot",
      plot.title    = element_text(face = "bold", size = rel(1.35), color = ink, margin = margin(b = 4)),
      plot.subtitle = element_text(color = ink_2, size = rel(0.95), lineheight = 1.15, margin = margin(b = 14)),
      plot.caption  = element_text(color = ink_3, size = rel(0.72), hjust = 0, lineheight = 1.15, margin = margin(t = 14)),
      axis.title = element_text(color = ink_2, size = rel(0.85)),
      axis.text  = element_text(color = ink_2, size = rel(0.85)),
      panel.grid.minor = element_blank(),
      panel.grid.major = element_line(color = grid_col, linewidth = 0.3),
      legend.position = "top", legend.justification = "left",
      legend.title = element_blank(), legend.text = element_text(color = ink_2, size = rel(0.85)),
      plot.background = element_rect(fill = "white", color = NA),
      plot.margin = margin(18, 22, 12, 18)
    )
}

model_names <- c(logit = "Logistic regression", rf = "Random forest")
model_cols  <- c("Logistic regression" = col_blue, "Random forest" = col_orange)


# Fig5: Precision-recall curves on the 2020 test set 
prevalence <- mean(test_clf$desert == "desert")

pr_auc_labels <- clf_test_results |>
  filter(cutoff == "any") |>
  mutate(name = str_glue("{model_names[model]} (PR-AUC {sprintf('%.2f', pr_auc)})"))

fig5 <- test_preds |>
  group_by(model) |>
  pr_curve(desert, .pred_desert) |>
  ungroup() |>
  mutate(model = factor(model_names[model], levels = model_names)) |>
  ggplot(aes(recall, precision, color = model)) +
  geom_hline(yintercept = prevalence, linetype = "22", color = ink_3, linewidth = 0.4) +
  annotate("text", x = 1, y = prevalence + 0.03, hjust = 1, size = 3, color = ink_3,
           label = str_glue("Random guessing ({percent(prevalence, 0.1)} of counties are deserts)")) +
  geom_path(linewidth = 0.9) +
  scale_color_manual(values = model_cols,
                     labels = setNames(pr_auc_labels$name, model_names[pr_auc_labels$model])) +
  scale_x_continuous(labels = percent, limits = c(0, 1)) +
  scale_y_continuous(labels = percent, limits = c(0, 1)) +
  labs(
    title    = "Random Forest Identifies News Deserts Far Better Than Chance",
    subtitle = "Precision-recall trade-off for predicting 2020 news deserts, models trained on 2014–2018",
    x = "Recall (share of actual news deserts identified)",
    y = "Precision (share of flagged counties that are deserts)",
    caption = "Source: UNC News Deserts Database; ACS 5-year estimates; MEDSL. Out-of-time test set: 3,112 counties in 2020."
  ) +
  coord_equal() +
  theme_pub()

fig5
ggsave("output/fig5_pr_curve.png", fig5, width = 7.5, height = 7.5, dpi = 320, bg = "white")


# Fig6: Variable importance (random forest) 
importance <- extract_fit_parsnip(clf_fits$rf) |>
  vip::vi() |>
  mutate(label = fct_reorder(var_labels[Variable], Importance),
         share = Importance / sum(Importance))

fig6 <- ggplot(importance, aes(share, label)) +
  geom_segment(aes(x = 0, xend = share, yend = label), color = "#c9c8c2", linewidth = 0.7) +
  geom_point(shape = 21, size = 3.2, fill = col_blue, color = "white", stroke = 0.9) +
  geom_text(aes(label = percent(share, 0.1)), hjust = -0.4, size = 3, color = ink_2) +
  scale_x_continuous(labels = percent, expand = expansion(mult = c(0, 0.15))) +
  labs(
    title    = "Population Size Is the Strongest Predictor of a News Desert",
    subtitle = "Random forest variable importance (share of total impurity reduction)",
    x = "Share of total importance", y = NULL,
    caption = "Source: UNC News Deserts Database; ACS 5-year estimates; MEDSL. Model trained on 2014–2018 snapshots."
  ) +
  theme_pub() +
  theme(panel.grid.major.y = element_blank())

fig6
ggsave("output/fig6_importance.png", fig6, width = 8, height = 6.5, dpi = 320, bg = "white")


# Fig7: Counties at risk of becoming news deserts
rf_thr <- thresholds$threshold[thresholds$model == "rf"]

risk <- test_preds |>
  filter(model == "rf") |>
  mutate(
    fips   = county_fips,
    status = case_when(
      desert == "desert"                         ~ "News desert",
      desert == "paper" & .pred_desert >= rf_thr ~ "At risk: has a paper, predicted desert",
      TRUE                                       ~ "Has a paper, low predicted risk"
    )
  )

risk_levels <- c("News desert", "At risk: has a paper, predicted desert", "Has a paper, low predicted risk")
risk_n      <- count(risk, status) |> deframe()
risk_labels <- str_glue("{risk_levels} ({comma(risk_n[risk_levels])})")
risk <- risk |> mutate(status = factor(status, levels = risk_levels, labels = risk_labels))

fig7 <- plot_usmap(regions = "counties", data = risk, values = "status",
                   exclude = "AK", color = "white", linewidth = 0.06) +
  geom_sf(data = us_map(regions = "states", exclude = "AK"),
          fill = NA, color = "white", linewidth = 0.45, inherit.aes = FALSE) +
  scale_fill_manual(values = setNames(c(col_red, col_amber, neutral), risk_labels),
                    na.value = "#f6f6f4") +
  labs(
    title    = "Counties at Risk of Becoming News Deserts",
    subtitle = str_glue("Counties that still had a newspaper in 2020 but whose demographics resemble news deserts\n(random forest predicted probability \u2265 {rf_thr})"),
    caption  = "Source: UNC News Deserts Database; ACS 5-year estimates; MEDSL. Alaska excluded."
  ) +
  theme_pub() +
  theme(axis.text = element_blank(), axis.title = element_blank(), panel.grid = element_blank())

fig7
ggsave("output/fig7_at_risk_map.png", fig7, width = 10, height = 7, dpi = 320, bg = "white")

# list of at-risk counties with names
at_risk <- risk |>
  filter(str_starts(status, "At risk")) |>
  select(county_fips, prob_desert = .pred_desert)

at_risk <- at_risk |>
  left_join(fips_info(at_risk$county_fips) |> select(fips, abbr, county),
            by = c("county_fips" = "fips")) |>
  arrange(desc(prob_desert))

at_risk
write_csv(at_risk, "output/at_risk_counties_2020.csv")



# Fig8: Predicted vs. actual circulation (random forest)
fig8 <- reg_preds |>
  filter(model == "rf") |>
  ggplot(aes(expm1(.pred), expm1(log_circ))) +
  geom_abline(slope = 1, intercept = 0, linetype = "22", color = ink_3) +
  geom_point(shape = 21, size = 1.8, fill = col_blue, color = "white", stroke = 0.3, alpha = 0.7) +
  scale_x_log10(labels = comma) +
  scale_y_log10(labels = comma) +
  labs(
    title    = "Demographics Explain Only Part of Newspaper Readership",
    subtitle = "Predicted vs. actual circulation per 1,000 residents, 2020 (random forest; log scale)",
    x = "Predicted circulation per 1,000 residents", y = "Actual circulation per 1,000 residents",
    caption = "Counties with at least one newspaper; excludes counties with missing circulation or > 1,000 copies per 1,000 residents."
  ) +
  theme_pub()

fig8
ggsave("output/fig8_circulation_fit.png", fig8, width = 7.5, height = 7, dpi = 320, bg = "white")
