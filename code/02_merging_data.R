library(tidyverse)


# merging the three datasets into one county-year dataset
# unit: county x newspaper snapshot year (2014, 2016, 2018, 2020)

# dropping years and counties 
# years: 2004 dropped since there is no ACS before 2009
# counties: Alaska (not reliable) and Virigina (independent cities) and small county in HI
snap_years <- c(2014, 2016, 2018, 2020) 
drop_fips <- function(fips) str_starts(fips, "02") |  str_starts(fips, "51") | fips == "15005" 

# load clean data 
news     <- read_csv("data/clean/news_data.csv",     col_types = cols(county_fips = col_character())) |>
  mutate(total_circulation = na_if(total_circulation, 0)) 
census   <- read_csv("data/clean/census_data.csv",   col_types = cols(county_fips = col_character()))
election <- read_csv("data/clean/election_data.csv", col_types = cols(county_fips = col_character()))


# aggregating newspaper data to county per year
# new variables that capture total number of newspapers (and by type), total circulation across papers
news_county <- news |>
  filter(year %in% snap_years, !drop_fips(county_fips)) |>
  group_by(county_fips, year) |>
  summarize(
    n_papers       = n(),
    n_daily        = sum(frequency == "D", na.rm = TRUE),
    n_weekly       = sum(frequency == "W", na.rm = TRUE),
    n_circ_missing = sum(is.na(total_circulation)),     # papers with no circulation figure
    total_circ     = if (all(is.na(total_circulation))) NA_real_
    else sum(total_circulation, na.rm = TRUE),
    .groups = "drop"
  )


# merge the three datasets to build the analysis dataset
# one row per county per snapshot year -> most recent presidential election
# 2014 -> 2012 | 2016 -> 2016 | 2018 -> 2016 | 2020 -> 2020
analysis_data <- census |>
  filter(acs_year %in% snap_years, 
         !drop_fips(county_fips)) |>
  select(-internet_total, -broadband, -share_broadband) |>   # dropping broadband
  rename(year = acs_year) |>
  mutate(election_year = case_when(
    year == 2014 ~ 2012,
    year == 2018 ~ 2016,
    TRUE         ~ year
  )) |>
  left_join(news_county,    by = c("county_fips", "year")) |>
  left_join(election, by = c("county_fips", "election_year")) |>
  mutate(
    # counties not in the UNC data have no newspaper
    n_papers       = replace_na(n_papers, 0L),
    n_daily        = replace_na(n_daily, 0L),
    n_weekly       = replace_na(n_weekly, 0L),
    n_circ_missing = replace_na(n_circ_missing, 0L),
    total_circ     = if_else(n_papers == 0, 0, total_circ),
    
    # outcome 1: at least one newspaper
    has_paper  = factor(if_else(n_papers > 0, "yes", "no"), levels = c("no", "yes")),
    
    # outcome 2: circulation per 100 households
    # NA when a county has papers but none of them report circulation 
    circ_per_100hh = total_circ / households * 100,
    
    # flags for data quality
    circ_incomplete = n_circ_missing > 0,     # some papers missing circulation -> undercount
    circ_outlier    = circ_per_100hh > 250       # more copies than residents (regional papers or data error)
  ) |>
  relocate(county_fips, year, election_year, has_paper, n_papers, circ_per_100hh)

glimpse(analysis_data)


# checks
# one row per county-year
stopifnot(nrow(analysis_data) == nrow(distinct(analysis_data, county_fips, year)))

# every county-year with a newspaper made it into the merged data
stopifnot(nrow(anti_join(news_county, analysis_data, by = c("county_fips", "year"))) == 0)

# every county has election data
stopifnot(sum(is.na(analysis_data$total_votes)) == 0)

# rows and news deserts by year
analysis_data |>
  count(year, has_paper) |>
  pivot_wider(names_from = has_paper, values_from = n)

# missing values in outcomes and turnout
analysis_data |>
  summarize(
    circ_per_100hh   = sum(is.na(circ_per_100hh)),     
    circ_incomplete = sum(circ_incomplete),       
    circ_outlier    = sum(circ_outlier, na.rm = TRUE), 
    turnout_NA      = sum(is.na(turnout_vap))     
  )

write_csv(analysis_data, "data/clean/analysis_data.csv")



# Notes on decisions
# - 2004 snapshot dropped: ACS 5-year estimates start in 2009.
# - Broadband dropped: ACS table B28002 starts in 2017, so it is missing for
#   the 2014 and 2016 snapshots.
# - Alaska dropped: no county-level election returns in MEDSL, and Valdez-Cordova
#   (02261) split into 02063/02066 in 2020, which breaks the 2020 FIPS match.
# - Census FIPS for a given year is the base, so counties with no newspaper
#   (news deserts) are kept with n_papers = 0 and circ_per_100hh = 0.
# - Connecticut uses its old 8 counties through ACS 2020, so no issue here.
#   ACS 2022+ uses 9 planning regions: matters only if predicting past 2020.


