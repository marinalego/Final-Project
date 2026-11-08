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

Analysis: We estimated two prediction models using 19 county characteristics (population, income, poverty, age, race and ethnicity, education, two-party vote share, competitiveness, turnout, and an indicator for Virginia independent cities, whose newspapers are often recorded under the surrounding county).
- Classification: whether a county is a news desert, using logistic regression and a random forest.
- Regression: log(1 + circulation per 1,000 residents) among counties with at least one newspaper, using OLS and a random forest, compared with a median baseline.

Models were trained on the 2014–2018 snapshots and evaluated once on 2020 (out-of-time test). Cross-validation was grouped by county so the same county never appears in both training and validation folds. Because only about 7% of counties are news deserts, we report precision, recall, F1, and PR-AUC alongside accuracy, and we chose the classification cutoff by maximizing F1 on the cross-validation predictions.

Main results:
- The random forest predicted 2020 news deserts best (PR-AUC 0.61 vs. [0.07] for random guessing; ROC-AUC 0.90). At the cutoff chosen by cross-validation, it identified 61% of 2020 news deserts, and 55% of the counties it flagged were news deserts. Logistic regression performed worse (PR-AUC 0.38; ROC-AUC 0.82).
- Population size was by far the strongest predictor, followed by education and racial composition; partisanship contributed little.
- Circulation was harder to predict (random forest R² [0.34]; MAE [96] vs. [143] copies per 1,000 residents for the median baseline).
- [55] counties still had a newspaper in 2020 but were predicted to be news deserts; we flag these as at risk.


# Data sources
- UNC News Deserts database (2004, 2014, 2016, 2018, 2020)
- U.S. Census Bureau, ACS 5-year estimates (2009-2024) through Census API
- MIT Election Data and Science Lab (MEDSL), County Presidential Election Returns (2000-2024)

# File Descriptions: 
- code/cleaning_data.R: cleans the data and creates the three clean datasets
- code/merged_data.R: merges the three clean datasets into analysis_data.csv
- code/data_visualization.R: creates the descriptive figures in output/
- code/analysis.R: estimates the prediction models and creates the results tables and figures 5–8
- data/raw/: newspaper and election files the code originally pulls from which have been edited by hand (see codebooks)
- data/clean/: news_data.csv. census_data.csv, election_data.csv
- output/:
  - Descriptive figures: fig1_desert_map.png, fig2_decline.png, fig3_differences.png, fig4_change_map.png
  - Model figures: fig5_pr_curve.png, fig6_importance.png, fig7_at_risk_map.png, fig8_circulation_fit.png
  - Tables: table_classification_2020.csv, table_regression_2020.csv
  - at_risk_counties_2020.csv: counties with a newspaper in 2020 that the model predicts to be news deserts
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
7. Run code/analysis.R

Steps 5–7 only read the clean CSVs, so they can be run without a Census API key.

# URL to Repo
https://github.com/marinalego/Final-Project