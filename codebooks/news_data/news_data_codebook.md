Newspaper Dataset Codebook
================
Marina Legorreta
2026-11-07

**Source:** Center for Innovation and Sustainability in Local Media,
University of North Carolina at Chapel Hill, U.S. News Deserts Database
(Abernathy 2020)

**Unit of Observation:** newspaper \* snapshot year

**Years:** 2004, 2014, 2016, 2018, 2020 (no data for 2005 - 2013, 2015,
2017, 2019)

**Rows:** 38,340 newspaper years; 9,652 unique newspapers, with 6,085
appearing in all five years

**File:** news_data.csv

## Identifier Variables

- `outlet_id`: unique newspaper ID, stable across years which allows
  tracking the paper over time
- `year`: snapshot year (2004, 2014, 2016, 2018, 2020)
- `title`: newspaper name

## Location Variables:

- `state`: state full name
- `city`: city of newspaper’s headquarters/mailing address.
- `county`: county name as listed by UNC
- `county_clean`: county name standardized for matching, lowercases and
  suffixes handled to match Census
- `county_fips`: 5-digit FIPS code 5-digit county FIPS code (2 digit
  state and 3 digit county), stored as text to keep leading zeros (taken
  from tidycensus)

## Newspaper Characteristics:

- `frequency`: publicaiton frequency, D = daily, W = weekly (fewer than
  4 issues per week)
- `days_published`: issues per week
- `ethnic_media`: whether the paper is ethnic media, Yes or No
- `owner_type`: ownership type, Private, Investment, Public,
  Independent.

## Circulation Variables:

- `total_circulation`: total circulation or copies distributed, often
  self-reported or lagged
- `average_paid_circulation`: paid circulation
- `average_free_circulation`: free circulation

## Notes:

1.  Important: UNC reports a 20-30% error rate in circulation
    information for 2014 and 2016 specifically, since the data was draw
    from commercial/industry databases or self reported.
2.  Filtered from the full UNC filed to newspapers only (database ==
    “Newspaper”) so tht digital, radio, and TV outlets were dropped.
3.  Columns renamed to snake_case and unused columns were dropped
    (source_id, spa_member, owner_id, owner_name, website,
    circulation_source, ep_audit_source, station_type, group, am;fm,
    original_content_station).
4.  Newspapers are located by headquarters or mailing address which
    might not overlapp exactly with circulation area.
5.  County names were standardized and matched to Census county FIPS
    codes. A handfull of county names were corrected by head due to
    typos or inconsistent suffixes (Virginia independent cities, Alaska
    renamed areas ect) a new papers were listed under the wrong county
    or state and fixed so that all rows match a FIPS code.
6.  Counties with no newspaper do not appear in the data (they are
    absent, not coded as zero).
7.  Papers that are present in one snapshit year and absent in the next
    either closed or merged in between, though those dates are not
    observed.
