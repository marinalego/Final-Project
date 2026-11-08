# Final Project

# Overview and Objectives
Data cleaning: We first filtered the UNC data to newspapers only, matched each paper to its county FIPS code. Then we pulled county demographics from the Census ACS 5-year estimates through, the Census API and calculated variables like population, income, poverty, race, education, internet access, and CVAP. Then, we cleaned the MEDSL election returns to one row per county per election year, and calculated the vote counts, vote shares, competitiveness, and turnout.
Merging: We merged the three clean datasets into one county-year dataset (`analysis_data.csv`) for the snapshot years 2014, 2016, 2018, and 2020. We used the full list of ACS counties as the base so that counties with no newspaper (news deserts) are kept with zero newspapers. Each snapshot year is matched to the ACS estimate for the same year and to the most recent presidential election (2014→2012, 2016→2016, 2018→2016, 2020→2020). The two outcomes are whether a county has at least one newspaper (`has_paper`) and newspaper circulation per 1,000 residents (`circ_per1k`).

Merging decisions:
- 2004 snapshot dropped: ACS 5-year estimates start in 2009.
- Broadband dropped: ACS internet table (B28002) starts in 2017, so it is missing for 2014 and 2016.
- Alaska and Kalawao County, HI dropped: no county-level presidential returns in MEDSL.
- Kansas City, MO (reported separately by MEDSL) added to Jackson County, MO.
- One duplicate newspaper record (2004) removed.
- Data quality flags added: `circ_incomplete` (some papers in the county lack circulation figures) and `circ_outlier` (more than 1,000 copies per 1,000 residents).

Visualization: We made four descriptive figures: a map of news deserts in 2020, the decline in newspapers and circulation since 2004, how news deserts differ from other counties, and a map of changes in newspaper presence from 2014 to 2020.

# Data sources
- UNC News Deserts database (2004, 2014, 2016, 2018, 2020)
- U.S. Census Bureau, ACS 5-year estimates (2009-2024) through Census API
- MIT Election Data and Science Lab (MEDSL), County Presidential Election Returns (2000-2024)

# File Descriptions: 
- code/cleaning_data.R: cleans the data and creates the three clean datasets
- code/merged_data.R: merges the three clean datasets into analysis_data.csv
- code/data_visualization.R: creates the descriptive figures in output/
- data/raw/: newspaper and election files the code originally pulls from which have been edited by hand (see codebooks)
- data/clean/: news_data.csv. census_data.csv, election_data.csv
- output/: figures (fig1_desert_map.png, fig2_decline.png, fig3_differences.png, fig4_change_map.png)
- codebooks/: one codebook for each clean dataset
- final_project.Rproj: RStudio project file
- .gitignore: files excluded from GitHub

# Replication Instructions: 
1. Download repository and open the Rproj file
2. Install packages: tidyverse, tidycensus, httr, jsonlite, dotenv
3. Create a .env file in the main folder with your Census API Key: census_api_key=YOURKEY
4. Run code/cleaning_data.R
5. Run code/merged_data.R
6. Run code/data_visualization.R

Steps 5–6 only read the clean CSVs, so they can be run without a Census API key.

# URL to Repo
https://github.com/marinalego/Final-Project