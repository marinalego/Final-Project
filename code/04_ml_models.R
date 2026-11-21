library(tidyverse)
library(tidymodels)
library(probably)
library(vip)
library(scales)
tidymodels_prefer()


set.seed(8009)
dir.create("output", showWarnings = FALSE)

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

# testing it against the baseline
desert_preds <- augment(desert_final) |>
  left_join(df |> filter(year == 2018) |> transmute(county_fips, persistence = as.numeric(desert == "desert")),
            by = "county_fips")

count(desert_preds, desert, persistence)
pr_auc(desert_preds, truth = desert, persistence)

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
           color = ink, frontface = "bold", label = "Copying 2018") +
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
ggsave("output/fig5_pr_curve.png", fig5, width = 8.5, height = 6.2, dpi = 320, bg = "white")


desert_results <- tibble(
  model  = c("Random guessing",
             "Random forest, cross-validation (new counties)",
             "Random forest, 2020 test (same counties)",
             "Copying 2018 status"),
  pr_auc = c (prevalence,
              show_best(desert_tune, metric = "pr_auc", n = 1)$mean,
              collect_metrics(desert_final)$.estimate,
              pr_auc(desert_preds, truth = desert, persistence)$.estimate)
)

desert_results
write_csv(desert_results, "output/table_desert_prediction.csv")

capture.output(
  show_best(desert_tune, metric = "pr_auc"),
  collect_metrics(desert_final),
  count(desert_preds, desert, persistence),
  persist_pt,
  vip::vi(extract_fit_parsnip(desert_final)),
  file = "output/desert_rf_output.txt"
)



