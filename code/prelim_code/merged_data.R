library(tidyverse)

# ==============================================================================
# merging the three datasets into one county-year dataset
# unit: county x newspaper snapshot year (2014, 2016, 2018, 2020
# outcomes: has_paper, circ_per1k 

snap_years <- c(2014, 2016, 2018, 2020)   # 2004 dropped: no ACS before 2009
# Counties excluded: Alaska (no county-level election returns; boroughs also
# changed in 2015 and 2020) and Kalawao, HI (15005; no election returns, ~80 residents)
# Virginia droppped becasue of independent cities 
drop_fips <- function(fips) str_starts(fips, "02") | fips == "15005" | str_starts(fips, "51")

# load clean data 
news     <- read_csv("data/clean/news_data.csv",     col_types = cols(county_fips = col_character()))
census   <- read_csv("data/clean/census_data.csv",   col_types = cols(county_fips = col_character()))
election <- read_csv("data/clean/election_data.csv", col_types = cols(county_fips = col_character()))

# newspapers: aggregate from newspaper-year to county-year
news_county <- news |>
  distinct(outlet_id, year, .keep_all = TRUE) |>        # drops 1 duplicate (NP5716, 2004)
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


# elections: fix Kansas City, then recompute shares and turnout

# MEDSL reports Kansas City, MO as its own unit (FIPS 2938000), so its votes are missing from Jackson County (29095)
# Most of Kansas City lies in Jackson County, so its votes are added there.
# (A small share of KC is in Clay, Platte, and Cass counties; those stay as reported.)
election_fixed <- election |>
  mutate(county_fips = if_else(county_fips == "2938000", "29095", county_fips)) |>
  group_by(county_fips, election_year) |>
  summarize(across(c(votes_dem, votes_rep, votes_other), sum), .groups = "drop") |>
  mutate(
    total_votes      = votes_dem + votes_rep + votes_other,
    share_dem        = votes_dem / total_votes,
    share_rep        = votes_rep / total_votes,
    share_other      = votes_other / total_votes,
    dem_share_2party = votes_dem / (votes_dem + votes_rep),
    competitiveness  = abs(dem_share_2party - 0.5)      # NOTE: higher = LESS competitive (it is the 2-party margin)
  ) |>
  # turnout recomputed the same way as cleaning_data.R (ACS year = election year,
  # NA for counties under 4,000 residents)
  left_join(
    census |> select(county_fips, election_year = acs_year, pop_e = population, vap, cvap),
    by = c("county_fips", "election_year")
  ) |>
  mutate(
    turnout_vap  = if_else(pop_e < 4000, NA_real_, total_votes / vap),
    turnout_cvap = if_else(pop_e < 4000, NA_real_, total_votes / cvap)
  ) |>
  select(-pop_e, -vap, -cvap)


# merge: start from All countries in the ACS so news deserts are kept.
# Snapshot year -> most recent presidential election
#   2014 -> 2012 | 2016 -> 2016 | 2018 -> 2016 | 2020 -> 2020
analysis_data <- census |>
  filter(acs_year %in% snap_years, 
         !drop_fips(county_fips)) |>
  select(-internet_total, -broadband, -share_broadband) |>   # broadband only exists from ACS 2017
  rename(year = acs_year) |>
  mutate(election_year = case_when(
    year == 2014 ~ 2012,
    year == 2018 ~ 2016,
    TRUE         ~ year
  )) |>
  left_join(news_county,    by = c("county_fips", "year")) |>
  left_join(election_fixed, by = c("county_fips", "election_year")) |>
  mutate(
    # counties not in the UNC data have no newspaper
    n_papers       = replace_na(n_papers, 0L),
    n_daily        = replace_na(n_daily, 0L),
    n_weekly       = replace_na(n_weekly, 0L),
    n_circ_missing = replace_na(n_circ_missing, 0L),
    total_circ     = if_else(n_papers == 0, 0, total_circ),
    
    # outcome 1: at least one newspaper
    has_paper  = factor(if_else(n_papers > 0, "yes", "no"), levels = c("no", "yes")),
    
    # outcome 2: circulation per 1,000 residents
    # NA when a county has papers but none of them report circulation (88 county-years)
    circ_per1k = total_circ / population * 1000,
    
    # flags for data quality
    circ_incomplete = n_circ_missing > 0,     # some papers missing circulation -> undercount
    circ_outlier    = circ_per1k > 1000       # more copies than residents (regional papers or data error)
  ) |>
  relocate(county_fips, year, election_year, has_paper, n_papers, circ_per1k)

glimpse(analysis_data)


# checks
# one row per county-year
stopifnot(nrow(analysis_data) == nrow(distinct(analysis_data, county_fips, year)))

# every county-year with a newspaper made it into the merged data
stopifnot(nrow(anti_join(news_county, analysis_data, by = c("county_fips", "year"))) == 0)

# every county has election data
stopifnot(sum(is.na(analysis_data$total_votes)) == 0)

# Jackson County turnout is now sensible 
analysis_data |>
  filter(county_fips == "29095") |>
  select(year, election_year, total_votes, turnout_vap)

# rows and news deserts by year
analysis_data |>
  count(year, has_paper) |>
  pivot_wider(names_from = has_paper, values_from = n)

# missing values in outcomes and turnout
analysis_data |>
  summarize(
    circ_per1k_NA   = sum(is.na(circ_per1k)),     
    circ_incomplete = sum(circ_incomplete),       
    circ_outlier    = sum(circ_outlier, na.rm = TRUE), 
    turnout_NA      = sum(is.na(turnout_vap))     
  )

write_csv(analysis_data, "data/clean/analysis_data.csv")


# ==============================================================================
# Notes on decisions
# -----------------------------------------------------------------------------
# - 2004 snapshot dropped: ACS 5-year estimates start in 2009.
# - Broadband dropped: ACS table B28002 starts in 2017, so it is missing for
#   the 2014 and 2016 snapshots.
# - Alaska dropped: no county-level election returns in MEDSL, and Valdez-Cordova
#   (02261) split into 02063/02066 in 2020, which breaks the 2020 FIPS match.
# - Kansas City votes (FIPS 2938000) added to Jackson County, MO (29095).
# - Census FIPS for a given year is the base, so counties with no newspaper
#   (news deserts) are kept with n_papers = 0 and circ_per1k = 0.
# - Connecticut uses its old 8 counties through ACS 2020, so no issue here.
#   ACS 2022+ uses 9 planning regions: matters only if predicting past 2020.

