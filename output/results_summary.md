# Results Summary

## 1. The scope of the problem

| Year | News deserts | Share of counties | One paper or none | Total newspapers | Average papers per county | Median papers per county | Median circulation per 100 households\* |
|---------|---------|---------|---------|---------|---------|---------|---------|
| 2014 | 156 | 5.2% | 48.1% | 7,720 | 2.59 | 2 | 71.4 |
| 2016 | 158 | 5.3% | 48.4% | 7,640 | 2.56 | 2 | 72.9 |
| 2018 | 172 | 5.8% | 52.1% | 6,944 | 2.33 | 1 | 66.6 |
| 2020 | 167 | 5.6% | 54.3% | 6,571 | 2.21 | 1 | 64.1 |

\*Among counties with at least one newspaper. Averages and medians include news deserts as 0.

- From 2014 to 2020 the number of newspapers fell 15%, (from an average of 2.6 to 2.2 per county) and typical circulation fell 10%.

- By 2020, 54% of counties had one newspaper or none, an increase from 48% 2in 2014. More than half of counties are one closure away from becoming a news desert.

- The number of news deserts grew more slowly, from 156 to 167. Most counties are losing papers and readers without losing their last paper.

**Figure 1.** In 2020, 167 counties had no local newspaper. They are concentrated in the Great Plains, Rocky Mountains, Texas, New Mexico and Georgia. Counties with many papers are mostly large metro areas.

![News desert map](../output/fig1_desert_map.png)

**Figure 2.** Since 2004, total circulation has fall 44%, while the number of weekly papers fell 26% and daily papers 14%. Newspapers are losing readers much faster than they are closing.

![Newspaper decline](../output/fig2_decline.png)

## 2. Who lives in news deserts?

**Figure 3.** Comparison of the average news desert with the average county that has at least one paper (2020), one variable at a time, in standard deviations.

![Differences between news deserts and other counties](../output/fig3_differences.png)

News deserts are:

- Much smaller: -1.02 SD in log population, by far the largest difference

- Less educated: more adults without a high school diploma (0.60), and fewer with bachelor's (-0.54) and graduate (-0.45) degrees.

- Poorer: lower median income (-0.50) and higher poverty (0.31).

- Older: more residents 65 and over (0.35).

- More diverse: larger share of Hispanic residents (0.40) and smaller share white (-0.41).

- Less politically engaged and competitive: lower turnout (-0.35), less Democratic (-0.21), and larger electoral margins (0.29).

## 3. Which variables matter, holding all others constant?

Below is the logistic regression of news deserts on all variables together (n = 2,747 counties). Predictors are standardized so each result is the effect of a 1 SD increase, holding everything else constant. Race and ethnicity are compared with the white share. Median age was left out because it overlaps with the shares under 18 and over 65.

**Figure 4.** Odds ratios with 95% confidence intervals, with below 1 indicating less likely to be a news desert and above 1 more likely. Gray lines and dots indicate not statistically significant, while blue and red show statistical significance.

![](../output/fig4_logit_odds.png)

**Key results.** Five variables are statistically significant at the 5% level:

1.  Population (log) with an odds ratio of 0.31, so the odds of being a news desert are 69% lower as population increases by 1 SD.

2.  Bachelor's degree with an odds ratio of 0.37, so the odds of being a news desert are 63% lower as the share of adults with a bachelor's degree increases by 1 SD.

3.  Poverty rate with an odds ratio of 0.66, so the odds of being a news desert are 34% lower as the poverty rate increases by 1 SD.

4.  No high school diploma with an odds ratio of 1.46, so the odds of being a news desert are 46% higher as the share of adults without a high school diploma increases by 1 SD.

5.  Democratic vote share with an odds ratio of 1.66, so the odds of being a news desert are 66% higher as the Democratic two party vote share increases by 1 SD.

Share Asian is marginally significant (p = 0.09), while income, age, Black and Hispanic shares, foriegn born, electoral margin and turnout are not significant.

Interpretation:

- County size and education are the strongest and most consistent patterns: Small, less educated counties are much more likely to be deserts, even compared with counties that would be otherwise similar.
- Race and ethnicity drop down: racial differences in Figure 3 are largely explained by news deserts being small and less educated (racial categories compared against white share).
- Two results flip direction with Figure 3: On average, news deserts are poorer and less Democratic, but among counties that would otherwise be similar, higher poverty predicts fewer deserts and higher Democratic share predicts more. Poverty, income, and education heavily overlap so they should not be read on their own.

Notes:

- Logistic regression shows associations not causes.
- The 232 counties with missing turnout (under 4,000 residents) are excluded from the analysis, 59 of the 167 news deserts are these counties. As a result, the model describes larger news deserts.

Full model summary:

```         
Call:
stats::glm(formula = desert ~ ., family = stats::binomial, data = data)

Coefficients:
                    Estimate Std. Error z value Pr(>|z|)    
(Intercept)        -3.725127   0.148718 -25.048  < 2e-16 ***
log_pop            -1.183414   0.206257  -5.738 9.60e-09 ***
median_hh_inc      -0.071399   0.274379  -0.260   0.7947    
poverty_rate       -0.410820   0.192113  -2.138   0.0325 *  
share_under_18     -0.016439   0.136908  -0.120   0.9044    
share_65_over      -0.124779   0.209563  -0.595   0.5516    
share_black        -0.121863   0.122027  -0.999   0.3180    
share_hispanic     -0.002975   0.124571  -0.024   0.9809    
share_asian         0.247147   0.144450   1.711   0.0871 .  
share_foreign_born -0.074600   0.171283  -0.436   0.6632    
share_no_hs         0.377286   0.172762   2.184   0.0290 *  
share_bach_degree  -0.987543   0.244660  -4.036 5.43e-05 ***
share_grad_degree   0.232840   0.209106   1.114   0.2655    
dem_share_2party    0.506250   0.196676   2.574   0.0101 *  
competitiveness    -0.237517   0.151640  -1.566   0.1173    
turnout_vap        -0.023796   0.158121  -0.150   0.8804    
---
Signif. codes:  0 ‘***’ 0.001 ‘**’ 0.01 ‘*’ 0.05 ‘.’ 0.1 ‘ ’ 1

(Dispersion parameter for binomial family taken to be 1)

    Null deviance: 910.70  on 2746  degrees of freedom
Residual deviance: 785.08  on 2731  degrees of freedom
  (232 observations deleted due to missingness)
AIC: 817.08

Number of Fisher Scoring iterations: 7
```

## 4. Which variables are associated with higher circulation?

Below is the OLS regression of log circulation per 100 households on all variables for 2020 counties with at least one newspaper (n = [n]). Predictors are standardized, so each result is the effect of a 1 SD increase, holding everything else constant. Circulation is logged because it is right skewed since a few counties have very high circulation, so the log keeps them from driving the results.

**Key results.** Six variables are statistically significant at the 5% level:

1.  Population (log), with a coefficient of -0.31, so as log population increases by 1 SD, circulation per 100 households is 27% lower.

2.  Democratic vote share, with a coefficient of 0.19, so as the Democratic two party vote share increases by 1 SD, circulation per 100 households is 19% higher.

3.  Share of Black residents, with a coefficient of -0.10, so as the share of Black residents increases by 1 SD, circulation per 100 households is 10% lower.

4.  Share of Hispanic residents, with a coefficient of -0.09, so as the share of Hispanic residents increases by 1 SD, circulation per 100 households is 9% lower.

5.  Electoral margin, with a coefficient of 0.08, so as the electoral margin increases increases by 1 SD (becomes less competitive), circulation per 100 households is 8% higher.

6.  Median household income, with a coefficient of -0.07, so as the median household income increases increases by 1 SD, circulation per 100 households is 7% lower.

Education, poverty, age, share of Asian residents, foreign born, and turnout variables were not significant. R-squared = 0.16

Interpretation:

- Demographics explain little of circulation: the model accounts for only 16% of the differences between counties. Most of the variation comes from factors not in the model.
- Smaller counties are more likely to have no paper at all, but where a paper exists , it reaches more households.\
- Education predicts whether a county has a paper, but not how widely it is read.
- Counties with more Black and Hispanic residents have lower circulation, even though race does not predict news deserts, which suggests it might be a gap in reach rather than presence.
- More Democratic and less competitive counties have somewhat higher circulation.

Notes: - OLS regression shows associations not causes. - The 158 counties with missing turnout (under 4,000 residents) are excluded from the analysis, 59 of the 167 news deserts are these counties. As a result, the model describes larger news deserts. - Counties with missing circulation figures or more than 250 copies per 100 households are excluded.

Full model summary:

```         
Call:
stats::lm(formula = log_circ ~ ., data = data)

Residuals:
    Min      1Q  Median      3Q     Max 
-4.5806 -0.2970  0.0397  0.3628  1.8713 

Coefficients:
                    Estimate Std. Error t value Pr(>|t|)    
(Intercept)         4.087781   0.013761 297.052  < 2e-16 ***
log_pop            -0.309030   0.022202 -13.919  < 2e-16 ***
median_hh_inc      -0.069627   0.032644  -2.133 0.033030 *  
poverty_rate       -0.044907   0.029604  -1.517 0.129405    
share_under_18      0.012308   0.021578   0.570 0.568476    
share_65_over       0.027586   0.025296   1.091 0.275584    
share_black        -0.101702   0.019082  -5.330 1.07e-07 ***
share_hispanic     -0.090554   0.024404  -3.711 0.000211 ***
share_asian         0.015030   0.021362   0.704 0.481737    
share_foreign_born  0.023411   0.030050   0.779 0.436009    
share_no_hs         0.027034   0.028985   0.933 0.351074    
share_bach_degree  -0.012571   0.030119  -0.417 0.676437    
share_grad_degree  -0.001465   0.027914  -0.052 0.958140    
dem_share_2party    0.186386   0.028998   6.428 1.54e-10 ***
competitiveness     0.080837   0.020449   3.953 7.92e-05 ***
turnout_vap        -0.010313   0.023436  -0.440 0.659919    
---
Signif. codes:  0 ‘***’ 0.001 ‘**’ 0.01 ‘*’ 0.05 ‘.’ 0.1 ‘ ’ 1

Residual standard error: 0.6835 on 2533 degrees of freedom
  (158 observations deleted due to missingness)
Multiple R-squared:  0.1587,    Adjusted R-squared:  0.1537 
F-statistic: 31.85 on 15 and 2533 DF,  p-value: < 2.2e-16
```

## 5. Prediction: can we forcast news deserts? 

Below s a random forest trained on 2014, 2016, 2018 snapshot and rest once on 2020. Model settings were tuned with 5-fold cross validation grouped by county, so the same county 


## 6. Model Implementation: Which counties are at high risk of being news deserts in 2024?

We extended the random forest classification model by refitting it on all four historical snapshots (2014, 2016, 2018, and 2020), using the hyperparameters selected in the previous analysis. The model was then applied to county-level demographic and electoral characteristics derived from the 2024 ACS 5-year estimates and presidential election returns. Predicted news desert probabilities were generated for 2,971 counties.

### Classification threshold selection

**Figure 1.** Precision, recall, F1-score, and F2-score at different classification thresholds using the 2020 test predictions. F1 balances precision and recall equally, while F2 places greater weight on recall.

![](prediction_2024/fig1_threshold_selection.png)

| Metric | F1-based threshold | F2-based threshold |
|---|---:|---:|
| Threshold | 23% | 17% |
| Precision | 46.0% | 36.8% |
| Recall | 55.7% | 62.9% |
| F1-score | 0.504 | 0.465 |
| F2-score | 0.534 | 0.551 |
| Counties flagged | 202 | 285 |
| True positives | 93 | 105 |
| False positives | 109 | 180 |

**Key results:**

- The F1-score is maximized at a threshold of 23%, which provides the best balance between precision and recall among the thresholds evaluated.
- The F2-score is maximized at a lower threshold of 17%, identifying more actual news deserts at the expense of lower precision.
- Lowering the threshold from 23% to 17% identifies 12 additional actual news deserts but also flags 71 additional counties that have newspapers.
- The 23% threshold is used as the primary screening criterion, while the 17% threshold provides a broader screening criterion when avoiding missed news deserts is a greater priority.

### Distribution of predicted news desert risk in 2024

**Figure 2.** Distribution of predicted news desert probabilities across 2,971 counties in 2024, highlighting counties at or above the 23% screening threshold.

![](prediction_2024/fig2_probability_distribution.png)

- The mean predicted probability is 6.8%, while the median is 3.2%.
- The distribution is strongly right-skewed: most counties have low predicted probabilities, while a relatively small number have substantially higher probabilities.
- At the 23% threshold, 203 counties (6.8%) are flagged as high-risk counties.
- At the 17% threshold, 297 counties (10.0%) are flagged.

**Figure 3.** Counties grouped into four risk bands based on their predicted probabilities of being news deserts in 2024.

![](prediction_2024/fig3_risk_bands.png)

| Predicted probability | Number of counties | Share of counties |
|---|---:|---:|
| Below 5% | 1,958 | 65.9% |
| 5% to below 17% | 716 | 24.1% |
| 17% to below 23% | 94 | 3.2% |
| 23% or above | 203 | 6.8% |
| Total | 2,971 | 100.0% |

Nearly two-thirds of counties have predicted probabilities below 5%. The two screening thresholds distinguish the 203 highest-priority counties from an additional 94 counties that could be considered for further investigation under a broader screening approach.

### Which counties have the highest predicted risk?

**Figure 4.** The 20 counties with the highest predicted probabilities of being news deserts in 2024.

![](prediction_2024/fig4_top20_counties.png)

The five counties with the highest predicted probabilities are:

| County | Predicted probability |
|---|---:|
| Clark County, ID | 87.9% |
| Daggett County, UT | 78.3% |
| Loup County, NE | 75.8% |
| Terrell County, TX | 75.8% |
| King County, TX | 75.1% |

- All 20 counties have predicted probabilities above 60%.
- Nine of the 20 highest-risk counties are located in Texas.
- Many of the highest-risk counties are located in the Great Plains and Mountain West, consistent with the geographic patterns observed in the historical data.

### How does predicted risk differ by previous newspaper status?

**Figure 5.** Comparison of predicted 2024 news desert probabilities between counties with and without newspapers in 2020.

![](prediction_2024/fig5_risk_by_2020_status.png)

| 2020 newspaper status | Had a newspaper | No newspaper |
|---|---:|---:|
| Number of counties | 2,805 | 166 |
| Mean predicted probability | 5.5% | 29.4% |
| Median predicted probability | 2.9% | 24.2% |
| Counties flagged at 17% | 192 | 105 |
| Counties flagged at 23% | 116 | 87 |
| Share flagged at 23% | 4.1% | 52.4% |

**Key results:**

- Counties that were already news deserts in 2020 have substantially higher predicted probabilities in 2024 than counties that had newspapers.
- Of the 203 counties flagged at the 23% threshold, 87 were already news deserts in 2020, while 116 had at least one newspaper.
- These 116 counties are particularly relevant for further investigation because they had newspapers in 2020 but exhibit characteristics associated with a high probability of being news deserts in 2024.
- Historical newspaper status is used only for comparison and is not included as a predictor in the model.
- Only 52.4% of counties that were already news deserts in 2020 are flagged at the 23% threshold. 
- Given the likely persistence of news desert status, this highlights a limitation of relying solely on demographic and electoral predictors. 
- A complementary screening strategy could retain all 166 previously observed news deserts and add the 116 high-risk counties that had newspapers in 2020, resulting in 282 counties prioritized for further monitoring.

### Geographic distribution of predicted news desert risk

**Figure 6.** Geographic distribution of predicted news desert probabilities across counties in 2024.

![](prediction_2024/fig6_probability_map.png)

Higher predicted probabilities are concentrated in parts of the Great Plains, Mountain West, Texas, and the Southeast.

Among the 203 counties flagged at the 23% threshold, Texas has the largest number (51), followed by Georgia (30) and Nebraska (16). Together, these three states account for approximately 48% of all flagged counties.

The geographic distribution suggests that targeted regional monitoring could complement county-level screening.

**Interpretation:**

- Demographic and electoral characteristics can be used to identify counties for further investigation even when updated newspaper data are unavailable.
- Different classification thresholds can serve different policy objectives. The 23% threshold provides a more focused screening approach, while the 17% threshold identifies a broader group of potentially vulnerable counties.
- The model identifies both previously observed news deserts and counties that had newspapers in 2020. The latter group may be particularly useful for monitoring potential newspaper losses.
- The predicted probabilities and geographic patterns can help policymakers and organizations prioritize further data collection, monitoring, and potential interventions.

**Notes:**

- Actual newspaper status in 2024 is unavailable in our dataset, so the 2024 predictions cannot be directly validated.
- The model predicts news desert status rather than the probability of a newspaper closure or a transition into a news desert.
- The classification thresholds are selected using the 2020 test predictions. Their performance may differ when applied to the refitted model and the 2024 data.
- The model uses contemporaneous 2024 demographic and electoral characteristics rather than information available only before 2024.
- Missing predictor values are handled using median imputation. Turnout is missing for 244 counties (8.2%), while median household income, Democratic vote share, and electoral margin each have one missing observation.
- Connecticut is excluded because of changes in county-level geographic boundaries. Alaska, Virginia, and Kalawao County, HI, are also excluded, consistent with the earlier geographic exclusions.
- The predicted probabilities should be interpreted as model-based risk estimates rather than confirmed news desert status or calibrated probabilities.