# Final Project

# Overview and Objectives
Data cleaning: We first filtered the UNC data to newspapers only, matched each papter to its county FIPS code. Then we pulled county demographics from the Census ACS 5-year estimates throught the Census API and calculated variables like population, income, poverty, race, education, internet access, and CVAP. Then, we cleaned the MEDSL election returns to one row per county per election year, and calculated the vote counts, vote shares, competitiveness, and turnout.

# Data sources
- UNC News Deserts database (2004, 2014, 2016, 2018, 2020)
- U.S. Census Bureau, ACS 5-year estimates (2009-2024) through Census API
- MIT Election Data and Science Lab (MEDSL), County Presidential Election Returns (2000-2024)

# File Descriptions: 
- code/cleaning_data.R: cleans the data and creates the three clean datasets
- data/raw/: newspaper and election files the code originally pulls from which have been edited by hand (see codebooks)
- data/clean/: news_data.csv. census_data.csv, election_data.csv
- codebooks/: one codebook for each clean dataset
- final_project.Rproj: RStudio project file
- .gitignore: files excluded from GitHub

# Replication Instructions: 
1. Download repository and open the Rproj file
2. Install packages: tidyverse, tidycensus, httr, jsonlite, dotenv
3. Create a .env file in the main folder with your Census API Key: census_api_key=YOURKEY
4. Run code/cleaning_data.R

# URL to Repo
https://github.com/marinalego/Final-Project