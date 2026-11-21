library(tidyverse)
library(usmap)
library(scales)
dir.create("output", showWarnings = FALSE)


df   <- read_csv("data/clean/analysis_data.csv", col_types = cols(county_fips = col_character()))
news <- read_csv("data/clean/news_data.csv",     col_types = cols(county_fips = col_character()))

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
  theme_pub() + theme(axis.text = element_blank(), axis.title = element_blank(), panel.grid = element_blank())
}

# white state borders drawn on top of county maps
state_lines <- geom_sf(data = us_map(regions = "states", exclude = "AK"),
                       fill = NA, color = "white", linewidth = 0.45, inherit.aes = FALSE)


# ==============================================================================
# Fig1: News desert map (2020)
map20 <- df |>
  filter(year == 2020) |>
  mutate(fips = county_fips)

n_desert <- sum(map20$has_paper == "no")
n_paper  <- sum(map20$has_paper == "yes")

lab_desert <- str_glue("No local newspaper ({comma(n_desert)})")
lab_paper  <- str_glue("At least one newspaper ({comma(n_paper)})")

map20 <- map20 |>
  mutate(status = factor(if_else(has_paper == "no", lab_desert, lab_paper),
                         levels = c(lab_desert, lab_paper)))

fig1 <- plot_usmap(regions = "counties", data = map20, values = "status",
                   exclude = "AK", color = "white", linewidth = 0.06) +
  state_lines +
  scale_fill_manual(values = setNames(c(col_red, neutral), c(lab_desert, lab_paper)),
                    na.value = "#f6f6f4") +
  labs(title    = "America's News Deserts",
       subtitle = str_glue("{n_desert} of {comma(n_desert + n_paper)} U.S. counties had no local newspaper in 2020"),
       caption  = paste(source_note, "Alaska excluded.")) +
  theme_map()

fig1
ggsave("output/fig1_desert_map.png", fig1, width = 10, height = 7, dpi = 320, bg = "white")



# ==============================================================================
# Fig2: Newspaper decline
trend <- news |>
  distinct(outlet_id, year, .keep_all = TRUE) |>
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
ggsave("output/fig2_decline.png", fig2, width = 8.5, height = 5.2, dpi = 320, bg = "white")


# ==============================================================================
# Fig3: difference in means between countries with no local newspaper and at least one.

var_labels <- c(
  population         = "Population (log)",
  share_no_hs        = "No high school diploma",
  share_bach_degree  = "Bachelor's degree",
  median_hh_inc      = "Median household income",
  poverty_rate       = "Poverty rate",
  median_age         = "Median age",
  share_65_over      = "Aged 65 and over",
  share_white        = "Non-Hispanic white",
  share_black        = "Non-Hispanic Black",
  share_hispanic     = "Hispanic",
  share_aian         = "American Indian / Alaska Native",
  share_foreign_born = "Foreign-born",
  dem_share_2party   = "Democratic two-party vote share",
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
  annotate("text", x =  x_max * 0.98, y = n_var + 0.9, label = "Higher in news deserts \u2192",
           hjust = 1, size = 3.2, color = col_red, fontface = "bold") +
  annotate("text", x = -x_max * 0.98, y = n_var + 0.9, label = "\u2190 Lower in news deserts",
           hjust = 0, size = 3.2, color = col_blue, fontface = "bold") +
  scale_fill_manual(values = c(Higher = col_red, Lower = col_blue), guide = "none") +
  scale_x_continuous(limits = c(-x_max, x_max), breaks = seq(-1, 1, 0.25)) +
  scale_y_discrete(expand = expansion(add = c(0.6, 1.4))) +
  labs(title    = "News Deserts Are Smaller, Less Educated, and More Diverse",
       subtitle = "Standardized difference in means between counties with no local newspaper\nand counties with at least one, 2020 (in standard deviations)",
       x = "Standardized mean difference (SD)", y = NULL,
       caption  = paste(source_note, "MIT Election Data and Science Lab.")) +
  coord_cartesian(clip = "off") +
  theme_pub() +
  theme(panel.grid.major.y = element_blank())

fig3
ggsave("output/fig3_differences.png", fig3, width = 8.5, height = 6.2, dpi = 320, bg = "white")


# ==============================================================================
# Fig4: changes from 2014 to 2020
trans <- df |>
  filter(year %in% c(2014, 2020)) |>
  select(county_fips, year, has_paper) |>
  pivot_wider(names_from = year, values_from = has_paper, names_prefix = "y") |>
  filter(!is.na(y2014), !is.na(y2020)) |>
  mutate(fips   = county_fips,
         change = case_when(
           y2014 == "yes" & y2020 == "no"  ~ "Became a news desert",
           y2014 == "no"  & y2020 == "no"  ~ "News desert in both years",
           y2014 == "no"  & y2020 == "yes" ~ "Gained a newspaper",
           TRUE                            ~ "Newspaper in both years"))

# legend labels with counts, e.g. "Became a news desert (63)"
change_levels <- c("Became a news desert", "News desert in both years",
                   "Gained a newspaper", "Newspaper in both years")
change_n      <- count(trans, change) |> deframe()
change_labels <- str_glue("{change_levels} ({comma(change_n[change_levels])})")

trans <- trans |>
  mutate(change = factor(change, levels = change_levels, labels = change_labels))

fig4 <- plot_usmap(regions = "counties", data = trans, values = "change",
                   exclude = "AK", color = "white", linewidth = 0.06) +
  state_lines +
  scale_fill_manual(values = setNames(c(col_amber, col_red, col_blue, neutral), change_labels),
                    na.value = "#f6f6f4") +
  guides(fill = guide_legend(nrow = 2)) +
  labs(title    = "Where Local Newspapers Disappeared, 2014–2020",
       subtitle = "Newspaper presence by county, 2014 compared with 2020",
       caption  = paste(source_note, "Alaska excluded.\nSome gains likely reflect reporting changes in the UNC data rather than new papers.")) +
  theme_map()

fig4
ggsave("output/fig4_change_map.png", fig4, width = 10, height = 7.4, dpi = 320, bg = "white")


