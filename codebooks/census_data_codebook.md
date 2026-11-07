Census API Dataset Codebook
================
Marina Legorreta
2026-11-07

**Data Source:** U.S. Census Bureau, American Community Survey (ACS)
5-year estimates

**Unit of observation: county** ACS year

**Years:** 2009 - 2024 (ACS 5-year end years)

**Rows:** 3,144 counties per year (50 U.S. States and D.C., excluding
Puerto Rico)

**Columns:** 69 variables, identifiers (county_fips, acs_year);
population and nativity variables (4); income and poverty variables (5);
sex variables (5); age variables (16); VAP and CVAP variables (6); race
and ethnicity variables (17); education variables (11); internet
variables (3)

**File:** census_data.csv

## Identifier Variables:

- `county_fips`: 5-digit county FIPS code (2 digit state and 3 digit
  county), stored as text to keep leading zeros
- `acs_year`: end year of the ACS 5-year estimate

## Population Variables:

- `population`: B01003_001E (TOTAL POPULATION)
- `nativity_total`: B05002_001E (TOTAL POPULATION WHOSE NATIVITY COULD
  BE DETERMINED)
- `foreign_born`: B05002_013E (TOTAL FOREIGN BORN)
- `share_foreign_born`: `foreign_born` / `nativity_total`

## Income and Poverty Variables:

- `median_hh_inc`: B19013_001E (MEDIAN HOUSEHOLD INCOME IN THE PAST 12
  MONTHS, IN THAT YEAR’S INFLATION-ADJUSTED DOLLARS)
- `pc_inc`: B19301_001E (PER CAPITA INCOME IN THE PAST 12 MONTHS, IN
  THAT YEAR’S INFLATION-ADJUSTED DOLLARS)
- `poverty_total`: B17001_001E (TOTAL: POPULATION WHOSE POVERTY STATUS
  COULD BE DETERMINED)
- `in_poverty`: B17001_002E (OF THOSE, PEOPLE BELOW POVERTY LINE)
- `poverty_rate`: `in_poverty` / `poverty_total`

## Sex Variables:

- `sex_total`: B01001_001E (TOTAL: POPULATION WHOSE SEX COULD BE
  DETERMINED)
- `male`: B01001_002E (TOTAL MALE)
- `share_male`: male / sex_total
- `female`: B01001_026E (TOTAL FEMALE)
- `share_female`: `female` / `sex_total`

## Age Variables:

- `age_total`: B01001_001E (TOTAL: POPULATION WHOSE AGE COULD BE
  DETERMINED)
- `age_under_18`: B01001_003E + B01001_004E + B01001_005E +
  B01001_006E + B01001_027E + B01001_028E + B01001_029E + B01001_030E
  (SUMMED TOTALS FOR MALE AND FEMALE AGE GROUPS UNDER 18)
- `share_under_18`: `age_under_18` / `age_total`
- `age_18_24`: B01001_007E + B01001_008E + B01001_009E + B01001_010E +
  B01001_031E + B01001_032E + B01001_033E + B01001_034E (SUMMED TOTALS
  FOR MALE AND FEMALE AGE GROUPS 18 - 24)
- `share_18_24`: `age_18_24` / `age_total`
- `age_25_34`: B01001_011E + B01001_012E + B01001_035E + B01001_036E
  (SUMMED TOTALS FOR MALE AND FEMALE AGE GROUPS 25 - 34)
- `share_25_34`: `age_25_34` / `age_total`
- `age_35_44`: B01001_013E + B01001_014E + B01001_037E + B01001_038E
  (SUMMED TOTALS FOR MALE AND FEMALE AGE GROUPS 35 - 44)
- `share_35_44`: `age_35_44` / `age_total`
- `age_45_54`: B01001_015E + B01001_016E + B01001_039E + B01001_040E
  (SUMMED TOTALS FOR MALE AND FEMALE AGE GROUPS 45 - 54)
- `share_45_54`: `age_45_54` / `age_total`
- `age_55_64`: B01001_017E + B01001_018E + B01001_019E + B01001_041E +
  B01001_042E + B01001_043E (SUMMED TOTALS FOR MALE AND FEMALE AGE
  GROUPS 55 - 64)
- `share_55_64`: `age_55_64` / `age_total`
- age_65_over: B01001_020E + B01001_021E + B01001_022E + B01001_023E +
  B01001_024E + B01001_025E + B01001_044E + B01001_045E + B01001_046E +
  B01001_047E + B01001_048E + B01001_049E (SUMMED TOTALS FOR MALE AND
  FEMALE AGE GROUPS 65 AND OVER)
- `share_65_over`: `age_65_over` / `age_total`
- median_age: B01002_001E (MEDIAN AGE TOTAL)

## Citizen Voting Age Population Variables:

- `vap`: `age_total` - `age_under_18` (VOTING AGE POPULATION)
- `male_18_over`: B05003_008E (MEN 18 YEARS AND OVER)
- `male_18_over_noncitizen`: B05003_012E (MEN 18 YEARS AND OLDER,
  FOREIGN BORN NOT A CITIZEN)
- `female_18_over` = B05003_019E (WOMEN 18 YEARS AND OLDER)
- `female_18_over_noncitizen` = B05003_023E (WOMEN 18 YEARS AND OLDER,
  FOREIGN BORN NOT A CITIZEN)
- `cvap` = (`male_18_over` - `male_18_over_noncitizen`) +
  (`female_18_over` - `female_18_over_noncitizen`) (CITIZEN VOTING AGE
  POPULATION)

## Race and Ethnicity Variables:

- `race_total`: B03002_001E (TOTAL: POPULATION WHOSE RACE COULD BE
  DETERMINED)
- `white`: B03002_003E (TOTAL WHITE ALONE, NON-HISPANIC)
- `share_white`: `white` / `race_total`
- `black`: B03002_004E (TOTAL BLACK ALONE, NON-HISPANIC)
- `share_black`: `black` / `race_total`
- `aian`: B03002_005E (TOTAL AMERICAN INDIAN ALASKA NATIVE ALONE,
  NON-HISPANIC)
- `share_aian`: `aian` / `race_total`
- `asian`: B03002_006E (TOTAL ASIAN ALONE, NON-HISPANIC)
- `share_asian`: `asian` / `race_total`
- `hispanic`: B03002_012E (TOTAL HISPANIC OR LATINO ALONE)
- `share_hispanic`: `hispanic` / `race_total`
- `nhpi`: B03002_007E (TOTAL NATIVE HAWAIIAN PACIFIC ISLANDER ALONE,
  NON-HISPANIC)
- `share_nhpi`: `nhpi` / `race_total`
- `race_other`: B03002_008E, (TOTAL SOME OTHER RACE ALONE ALONE,
  NON-HISPANIC)
- `share_race_other`: `race_other` / `race_total`
- `race_two_plus`: B03002_009E (TOTAL TWO OR MORE RACES ALONE)
- `share_race_two_plus`: `race_two_plus` / `race_total`

## Education Variables:

- `education_total`: B15002_001E (TOTAL: POPULATION WHOSE EDUCATION
  COULD BE DETERMINED, 25 OVER)
- `no_hs`: B15002_003E + B15002_004E + B15002_005E + B15002_006E +
  B15002_007E + B15002_008E + B15002_009E + B15002_010E + B15002_020E +
  B15002_021E + B15002_022E + B15002_023E + B15002_024E + B15002_025E +
  B15002_026E + B15002_027E (SUMMED TOTALS FOR MALE AND FEMALES WITH NO
  HIGH SCHOOL DEGREE)
- `share_no_hs`: `no_hs` / `education_total`
- `hs_degree`: B15002_011E + B15002_028E (SUMMED TOTALS FOR MALE AND
  FEMALES WITH A HIGH SCHOOL DEGREE)
- `share_hs_degree`: `hs_degree` / `education_total`
- `some_college_assoc`: B15002_012E + B15002_013E + B15002_014E +
  B15002_029E + B15002_030E + B15002_031E (SUMMED TOTALS FOR MALE AND
  FEMALES WITH A ASSOCIATES DEGREE OR SOME COLLEGE, NO DEGREE)
- `share_some_college_assoc`: `some_college_assoc` / `education_total`
- `bach_degree`: B15002_015E + B15002_032E (SUMMED TOTALS FOR MALE AND
  FEMALES WITH A BACHELOR’S DEGREE)
- `share_bach_degree`: `bach_degree` / `education_total`
- `grad_degree`: B15002_016E + B15002_017E + B15002_018E + B15002_033E +
  B15002_034E + B15002_035E (SUMMED TOTALS FOR MALE AND FEMALES WITH A
  MASTERS, PROFESSIONAL, OR DOCTORAL DEGREE)
- `share_grad_degree`: `grad_degree` / `education_total`

## Internet Variables:

- `internet_total`: B28002_001E (TOTAL: HOUSEHOLDS WHOSE INTERNET COULD
  BE DETERMINED)
- `broadband`: B28002_004E (BROADBAND OF ANY TYPE)
- `share_broadband`: `broadband` / `internet_total`

## Notes:

1.  ACS 5-year estimates average five years of survey data. Estimates
    whose periods overlap share survey years, so differences between
    them understate the change.

2.  Dataset includes variable estimates only, margins of error were are
    not included.

3.  Dollar values are in each year’s own inflation adjusted dollars (not
    comparable across years without adjustment).

4.  Medians and averages (median_hh_inc, pc_inc, median_age) the Census
    could not computed are reported as large negative codes, and were
    set as NA.

5.  A few county boundaries change over time: Bedford city, VA merged
    into Bedford County in 2013, Valdez-Cordova AK split into two areas
    in 2019; Connecticut counties were replaced by 9 regions in 2022.

6.  Shares within sex, age, race and eduction should sum to 1. One
    category should be chosen as reference category for models.
