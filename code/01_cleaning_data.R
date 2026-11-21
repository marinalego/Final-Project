library(tidyverse)
library(tidycensus)
library(jsonlite)
library(httr)
library(dotenv)


# cleaning and pulling data to prepare for merge
# dataset 1: UNC Newspaper Data, unit of analysis is newspaper by year (cleaned to news_data.csv)
# dataset 2: US Census Data, pulled using API, unit of analysis is county fips by year (pulled to census_data.csv)
# dataset 3: MEDSL election data, unit of analysis is county fips by year (cleaned to election_data.csv)



# stores and prepares census key
load_dot_env()
census_key <- Sys.getenv("census_api_key")


# UNC NEWSPAPER DATA 
# upload the newspaper dataset  
news_data <- read_csv("data/raw/full_UNC_data.csv")
glimpse(news_data)
head(news_data)
nrow(news_data) # 38340


# filter the news dataset to only include newspapers and variables of interest 
news_data <- news_data |>
  filter(database == "Newspaper") |>
  select(
    -database, -source_id, -spa_member, -owner_id, -owner_name, -website,
    -circulation_source, -ep_audit_source, -station_type, -group, -`am/fm`,
    -original_content_station, -outlet_type
  ) |>
  distinct(outlet_id, year, .keep_all = TRUE)
head(news_data)

# count rows before join
nrow(news_data) # 38339, one duplicate dropped

# take table of county FIPS codes from tidycensus
county_fips <- fips_codes |>
  mutate(
    county_clean = str_to_lower(county), # makes names lowercase so capitalization does not interfere 
    county_clean = str_remove(county_clean, " (city and borough|county|parish|borough|census area|municipality)$"), # removes with suffixes
    county_fips = str_c(state_code, county_code) # gets five digit FIPS from state and county codes
  ) |>
  select(state = state_name, county_clean, county_fips)  # keeps these new columns for the join

# cleans UNC county names the same way then joins 
news_data <- news_data |>
  mutate(
    county_clean = str_to_lower(county),
    county_clean = str_remove(county_clean, " (city and borough|county|parish|borough|census area|municipality)$")
  ) |>
  left_join(county_fips, by = c("state", "county_clean")) # join county fips to news dataset
nrow(news_data) # 38339, same as before so no rows were deleted

# finding rows that did not match
news_data |>
  filter(is.na(county_fips)) |>
  count(state, county, county_clean, sort = TRUE) |>
  print(n = Inf) #  returns tibble with zero rows

write_csv(news_data, "data/clean/news_data.csv")


# CENSUS DATA
# grouping variables since API allows at most 50 variables per request
# sex by age (B01001_001E - B01001_049E)
age_vars <- str_c("B01001_", str_pad(1:49, width = 3, pad = "0"), "E")

other_vars <- c(
  "B01003_001E", "B05002_001E", "B05002_013E", "B11001_001E", # population vars
  "B05003_008E", "B05003_012E", "B05003_019E", "B05003_023E", # cvap vars
  "B19013_001E", "B19301_001E", "B17001_001E","B17001_002E", # inc and poverty vars
  "B03002_001E", "B03002_003E", "B03002_004E", # race and ethnicity vars 
  "B03002_005E", "B03002_006E", "B03002_012E", # race and ethnicity vars 
  "B03002_007E", "B03002_008E", "B03002_009E", # race and ethnicity vars 
  "B01002_001E" # median age
)

# education variables (B15002_001E - B15002_035E)
educ_vars <- str_c("B15002_", str_pad(1:35, width = 3, pad = "0"), "E") 

# internet variables 
internet_vars <- c("B28002_001E", "B28002_004E")

# function to get year county data
get_county_acs <- function(year, vars, census_key) {
  
  var_list <- str_c(vars, collapse = ",")
  
  url <- str_glue(
    "https://api.census.gov/data/{year}/acs/acs5",
    "?get={var_list}&for=county:*&key={census_key}"
  )
  
  acs_json <- GET(
    url = url,
    user_agent("Marina Legorreta, PhD Student at Georgetown University (mil36@georgetown.edu).")
  )
  
  stop_for_status(acs_json)
  
  acs_json <- content(acs_json, as = "text")
  
  acs_matrix <- fromJSON(acs_json)
  
  acs_data <- as_tibble(acs_matrix[2:nrow(acs_matrix),], .name_repair = "minimal")
  names(acs_data) <- acs_matrix[1, ]
  
  acs_data <- acs_data |>
    mutate(
      across(starts_with("B"), as.numeric),
      county_fips = str_c(state, county),
      acs_year = year
    ) |>
    select(-state, -county)
  
  Sys.sleep(0.5) # be polite to server 
  
  return(acs_data)

}

# pull the data (uncomment to run API)
census_age <- map_df(2009:2024, .f = get_county_acs, vars = age_vars, census_key = census_key)
census_other <- map_df(2009:2024, .f = get_county_acs, vars = other_vars, census_key = census_key)
census_educ <- map_df(2009:2024, .f = get_county_acs, vars = educ_vars, census_key = census_key)
census_internet <- map_df(2017:2024, .f = get_county_acs, vars = internet_vars, census_key = census_key)

census_raw <- census_age |>
  left_join(census_other, by = c("county_fips", "acs_year")) |>
  left_join(census_educ, by = c("county_fips", "acs_year")) |>
  left_join(census_internet, by = c("county_fips", "acs_year"))
  

# create variables
census_data <- census_raw |>
  filter(!str_starts(county_fips, "72")) |> # drops Puerto Rico
  mutate(
    # set NA for computed variables (median, averages) that are negative because they could not be computed 
    B19013_001E = ifelse(B19013_001E < 0, NA, B19013_001E), # median hh inc
    B19301_001E = ifelse(B19301_001E < 0, NA, B19301_001E), # per capita inc
    B01002_001E = ifelse(B01002_001E < 0, NA, B01002_001E), # median age
    
    # population variables
    population = B01003_001E,
    households = B11001_001E, 
    nativity_total = B05002_001E,
    foreign_born = B05002_013E,
    share_foreign_born = foreign_born / nativity_total,
    
    # income and poverty variables
    median_hh_inc = B19013_001E,
    pc_inc = B19301_001E,
    poverty_total = B17001_001E,
    in_poverty = B17001_002E,
    poverty_rate = in_poverty / poverty_total,
    
    # sex
    sex_total = B01001_001E, 
    male = B01001_002E,
    share_male = male / sex_total,
    female = B01001_026E,
    share_female = female / sex_total,
    
    # age variables
    age_total = B01001_001E,
    age_under_18 = B01001_003E + B01001_004E + B01001_005E + B01001_006E + B01001_027E + B01001_028E + B01001_029E + B01001_030E,
    share_under_18 = age_under_18 / age_total,
    age_18_24 = B01001_007E + B01001_008E + B01001_009E + B01001_010E + B01001_031E + B01001_032E + B01001_033E + B01001_034E,
    share_18_24 = age_18_24 / age_total,
    age_25_34 = B01001_011E + B01001_012E + B01001_035E + B01001_036E,
    share_25_34 = age_25_34 / age_total,
    age_35_44 = B01001_013E + B01001_014E + B01001_037E + B01001_038E,
    share_35_44 = age_35_44 / age_total,
    age_45_54 = B01001_015E + B01001_016E + B01001_039E + B01001_040E,
    share_45_54 = age_45_54 / age_total,
    age_55_64 = B01001_017E + B01001_018E + B01001_019E + B01001_041E + B01001_042E + B01001_043E,
    share_55_64 = age_55_64 / age_total,
    age_65_over = B01001_020E + B01001_021E + B01001_022E + B01001_023E + B01001_024E + B01001_025E + B01001_044E + B01001_045E + B01001_046E + B01001_047E + B01001_048E + B01001_049E,
    share_65_over = age_65_over / age_total,
    median_age = B01002_001E,
    
    # voting age population variables
    vap = age_total - age_under_18,
    male_18_over = B05003_008E,
    male_18_over_noncitizen = B05003_012E,
    female_18_over = B05003_019E,
    female_18_over_noncitizen = B05003_023E,
    cvap = (male_18_over - male_18_over_noncitizen) + (female_18_over - female_18_over_noncitizen),
    
    # race and ethnicity variables
    race_total = B03002_001E,
    white = B03002_003E,
    share_white = white / race_total,
    black = B03002_004E,
    share_black = black / race_total,
    aian = B03002_005E,
    share_aian = aian / race_total,
    asian = B03002_006E,
    share_asian = asian / race_total,
    hispanic = B03002_012E,
    share_hispanic = hispanic / race_total,
    nhpi = B03002_007E,
    share_nhpi = nhpi / race_total,
    race_other = B03002_008E, 
    share_race_other = race_other / race_total,
    race_two_plus = B03002_009E,
    share_race_two_plus = race_two_plus / race_total,
    
    # education variables
    education_total = B15002_001E,
    no_hs = B15002_003E + B15002_004E + B15002_005E + B15002_006E + B15002_007E + B15002_008E + B15002_009E + B15002_010E + B15002_020E + B15002_021E + B15002_022E + B15002_023E + B15002_024E + B15002_025E + B15002_026E + B15002_027E,
    share_no_hs = no_hs / education_total,
    hs_degree = B15002_011E + B15002_028E,
    share_hs_degree = hs_degree / education_total,
    some_college_assoc = B15002_012E + B15002_013E + B15002_014E + B15002_029E + B15002_030E + B15002_031E,
    share_some_college_assoc = some_college_assoc / education_total,
    bach_degree = B15002_015E + B15002_032E,
    share_bach_degree = bach_degree / education_total,
    grad_degree = B15002_016E + B15002_017E + B15002_018E + B15002_033E + B15002_034E + B15002_035E,
    share_grad_degree = grad_degree / education_total,
    
    # internet variables
    internet_total = B28002_001E,
    broadband = B28002_004E,
    share_broadband = broadband / internet_total
  ) |>
  select(-starts_with("B", ignore.case = FALSE))


# check work
glimpse(census_data)

census_data |>
  count(acs_year)

write_csv(census_data, "data/clean/census_data.csv")



# ELECTION DATA
# upload the election dataset  
MEDSL_data <- read_csv("data/raw/MEDSL_county_election_data.csv")
glimpse(MEDSL_data)
head(MEDSL_data)

# creating new dataset that has votes by party, shares, and turnout 
election_data <- MEDSL_data |>
  filter(!is.na(county_fips)) |> # drop rows with no county
  filter(state != "ALASKA") |> # Alaska geography problematic, needs to be droppepd
  mutate(county_fips = str_pad(as.character(county_fips), width = 5, pad = "0")) |> # stored as character
  group_by(year, county_fips) |>
  filter(mode == 'TOTAL' | sum(mode == "TOTAL", na.rm = TRUE ) == 0) |> # keep totals row instead of breakdown by voting methods (early, mail in ect)
  summarize(
      votes_dem = sum(candidatevotes[party == "DEMOCRAT"], na.rm = TRUE),
      votes_rep = sum(candidatevotes[party == "REPUBLICAN"], na.rm = TRUE),
      votes_other = sum(candidatevotes[!party %in% c("DEMOCRAT", "REPUBLICAN")], na.rm = TRUE)
    ) |> # creating vote totals by party 
  ungroup() |>
  mutate(county_fips = if_else(county_fips  == "2938000", "29095", county_fips)) |>
  group_by(county_fips, year) |> # adjusting Kansas City to match Jackson County
  summarize(across(c(votes_dem, votes_rep, votes_other), sum), .groups = "drop") |>
  rename(election_year = year) |>
  mutate(
    total_votes = votes_dem + votes_rep + votes_other, 
    share_dem = votes_dem / total_votes,
    share_rep = votes_rep / total_votes,
    share_other = votes_other / total_votes,
    dem_share_2party = votes_dem / (votes_dem + votes_rep), # standard political science metric
    competitiveness = abs(dem_share_2party - 0.5),
    acs_year = case_when(
      election_year == 2008 ~ 2009,
      election_year >= 2012 ~ election_year
    )
  )

election_data <- election_data |>
  left_join(
    census_data |> select(county_fips, acs_year, population, vap, cvap),
    by = c("county_fips", "acs_year")
  )

# showing problematic counties, under 4000 residents
election_data |>
  filter(total_votes/ cvap > 1) |>
  select(election_year, county_fips, total_votes, population, cvap) |>
  print(n = Inf)

election_data <- election_data |>
  mutate(
    turnout_vap = if_else(population < 4000, NA, total_votes / vap),
    turnout_cvap = if_else(population < 4000, NA, total_votes / cvap)
  ) |> #create turnout variables, dropping counties with less than 4000 residents
  select(-acs_year, -population, -vap, -cvap)


write_csv(election_data, "data/clean/election_data.csv")


