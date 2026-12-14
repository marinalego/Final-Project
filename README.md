# Final Project

# Overview and Objectives

**Data cleaning:** (`01_cleaning_data.R`) We first filtered the UNC data to newspapers only, matched each paper to its county FIPS code. Then we pulled county demographics from the Census ACS 5-year estimates through the Census API and calculated variables like population, households, income, poverty, race, education, age, internet access, and CVAP. Then, we cleaned the MEDSL election returns to one row per county per election year, and calculated the vote counts, vote shares, competitiveness, and turnout.

Cleaning decisions:

- Alaska is removed from election data because MEDSL reports Alaska results by state House district not by county. Many of those districts are under 4000, and therefore also unreliable.

- Kansas City is reported as its own FIPS by MEDSL, which does not match the Census fips, so it is added to Jackson county, MO.

- Turnout is set to NA for counties under 4000 residents, where ACS estimates are noisy and unreliable.

- One duplicate newspaper was removed from the news data.

**Merging:** (`02_merging_data.R`) We merged the three clean datasets into one county-year dataset (`analysis_data.csv`) for the snapshot years 2014, 2016, 2018, and 2020. We used the full list of ACS counties as the base so that counties with no newspaper (news deserts) are kept with zero newspapers. Each snapshot year is matched to the ACS estimate for the same year and to the most recent presidential election (2014→2012, 2016→2016, 2018→2016, 2020→2020). The two outcomes are whether a county has at least one newspaper (`has_paper`) and newspaper circulation per 100 households (`circ_per_100hh`).

Merging decisions:

- 2004 snapshot dropped: ACS 5-year estimates start in 2009.

- Broadband dropped: ACS internet table (B28002) starts in 2017, so it is missing for 2014 and 2016.

- Alaska dropped since many boroughs and census areas are too small to be reliable and dont merge easily. Virginia dropped since UNC assigns papers to their headquarters only so many independent cities appear as news deserts even if they have a paper. Kalawao County, HI dropped: no county-level presidential returns in MEDSL (most likely because it's very small).

- Data quality flags added: `circ_incomplete` (some papers in the county lack circulation figures) and `circ_outlier` (more than 250 copies per 100 residents, since average household is 2.5).

**Descriptive and Basic Analysis:** (`03_descriptive_basic_analysis.R`) In this analysis we find that in 2020 167 counties (5.6%) had no local newspaper and 54% had one newspaper or none, up from 48% in 2014. Since 2004, total circulation has fallen 44%, much faster than the number of papers. Holding other variables constant, smaller and less educated counties are much more likely to be news deserts. Racial difference largely disappear once size and education are accounted for. County demographics explain little of circulation (R-squared = 0.16). Small counties are more likely to have no paper but where a paper exists it reaches more households.

This section includes the following:

1.  A table of the scope of the problem by year (news deserts, counties with one paper or none, total papers, circulation).

2.  Figure 1: map of news deserts and number of newspapers by county in 2020.

3.  Figure 2: decline in circulation and in the number of daily and weekly papers since 2004.

4.  Figure 3: how news deserts differ from other counties, standardized differences in averages, 2020.

5.  Logistic regression of news deserts on county variables, and figure 4 showing the odds ratio intervals.

6.  OLS regression of log circulation per 100 households, for counties with at least one paper (2020).

**Model Implementation and 2024 Prediction:** (`05_ml_implementation.R`) 
In this analysis we extended the random forest classification model developed in 04_ml_models.R to identify counties at high risk of being news deserts in 2024. We reused the selected hyperparameters and refitted the model using all four historical snapshots (2014, 2016, 2018, and 2020). The model was then applied to county-level demographic and electoral characteristics derived from the 2024 ACS 5-year estimates and presidential election returns. Using the 2020 test predictions, we identified screening thresholds of 23% and 17% based on the F1-score and F2-score, respectively. These thresholds were used to group counties into different risk bands and identify high-risk counties. Since actual newspaper status in 2024 is unavailable in our dataset, the results represent predicted probabilities rather than observed outcomes.

This section includes the following:

1. Figure 1: selection of classification thresholds based on precision, recall, F1-score, and F2-score using the 2020 test data.

2. Figure 2: distribution of predicted news desert probabilities in 2024, highlighting counties at or above the 23% screening threshold.

3. Figure 3: number of counties by predicted 2024 risk band, incorporating the F1- and F2-based thresholds.

4. Figure 4: 20 counties with the highest predicted probabilities of being news deserts in 2024.

5. Figure 5: comparison of predicted 2024 news desert probabilities between counties with and without newspapers in 2020.

6. Figure 6: map of predicted news desert probabilities by county in 2024.

All figures and tables are stored in output/05_prediction_2024/.

# Data sources

- UNC News Deserts database (2004, 2014, 2016, 2018, 2020)
- U.S. Census Bureau, ACS 5-year estimates (2009-2024) through Census API
- MIT Election Data and Science Lab (MEDSL), County Presidential Election Returns (2000-2024)

# File Descriptions:

- code/01_cleaning_data.R: cleans the data and creates the three clean datasets
- code/02_merging_data.R: merges the three clean datasets into analysis_data.csv
- code/03_descriptive_basic_analysis.R: descriptive tables, figures, and logit/OLS models
- code/04_ml_models.R: random forest model predicting news deserts
- code/05_ml_implementation.R: classification threshold selection, model refitting, and 2024 news desert risk prediction and visualization
- data/clean/: news_data.csv, census_data.csv, election_data.csv, analysis_data.csv
- output/:
  - 03_descriptive/ (from 03_descriptive_basic_analysis.R): figs 1-4, table_scope_by_year.csv, logit_summary.txt, ols_summary.txt
  - 04_ml_models/ (from 04_ml_models.R): figs 5-7, table_desert_prediction.csv, table_circ_prediction.csv, desert_rf_output.txt, desert_rf_best_params.csv, desert_rf_predictions_2020.csv
  - 05_prediction_2024/ (from 05_ml_implementation.R): figs 1-6, table_threshold_selection.csv, table_2024_county_probabilities.csv, table_2024_risk_bands.csv
- codebooks/: one codebook for each clean dataset
- docs/: rendered website files published on GitHub pages, and assignment files
- final_project.Rproj: RStudio project file
- index.qmd: final paper, rendered as a GitHub pages website
-_quarto.yml: website settings
- .gitignore: files excluded from GitHub

# Replication Instructions:

1.  Download repository and open the Rproj file
2.  Install packages: tidyverse, tidycensus, httr, jsonlite, dotenv, scales, tigris, sf, tidymodels, probably, vip, ranger
3.  Create a .env file in the main folder with your Census API Key: census_api_key=YOURKEY
4.  Run code/01_cleaning_data.R
5.  Run code/02_merging_data.R
6.  Run code/03_descriptive_basic_analysis.R
7.  Run code/04_ml_models.R
8.  Run code/05_ml_implementation.R

Steps 5–8 only read the clean CSVs, so they can be run without a Census API key.

# URL to Repo

<https://github.com/marinalego/Final-Project>


# URL to the GitHub Pages Website

<https://marinalego.github.io/Final-Project/>


