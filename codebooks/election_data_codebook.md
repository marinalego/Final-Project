County Election Dataset Codebook
================
Marina Legorreta
2026-11-07

**Data Source:** MIT Election Data Science Lab (MEDSL), County
Presidential Election Returns 2000 - 2024, Harvard Dataverse, with
turnout denominators from U.S. Census Bureau’s ACS 5-year estimates.

**Unit of observation:** county X presidential election year

**Years included:** 2000, 2004, 2008, 2012, 2016, 2020, 2024

**Rows:** 21,795 total, 3,113-4 counties per election year

**Columns:** 13, with county_fips and election_year as identifiers, vote
counts variables (4); vote share variabels (3); two-party vote variables
(2); turnout variables (2)

## Identifier Variables:

- `county_fips` (character): 5-digit county FIPS code, 2 digit state + 3
  digit county codes, with leading zeros kept
- `election_year` (numeric): year of the presidential general election

## Vote Count Variables

- `votes_dem` (numeric): votes for the Democratic presidential candidate
- `votes_rep` (numeric): votes for the Republican presidential candidate
- `votes_other` (numeric): votes all other candidates, including third
  party candidates and write in candidates
- `total_votes` (numeric): votes cast for any presidential candidate,
  computed by votes_dem + votes_rep + votes_other

## Vote Share Variables:

- `share_dem` (numeric): share of votes for the Democratic presidential
  candidate, computed by votes_dem / total_votes
- `share_rep` (numeric): share of votes for the Republican presidential
  candidate, computed by votes_rep / total_votes
- `share_other` (numeric): share of votes for any other presidential
  candidate, computed by votes_other / total_votes

## Two Party Vote Variables:

- `dem_share_2party` (numeric): share of the Democratic candidate’s two
  party vote (only considers Democratic and Republican candidate votes
  excluding other candidates), computed by votes_dem / (votes_dem +
  votes_rep)
- `competitiveness` (numeric): how close the two-party vote was,
  computed by abs(dem_share_2party - 0.5), values range from 0 (even
  50-50 split) to 0.5 (one candidate dominating), where higher values
  mean less competition

## Turnout Variables:

- `turnout_vap` (numeric): share of the voting-age population (over 18)
  that voted for a presidential candidate, computed by total_votes /
  vap. Voting age population was taken from ACS 5-year estiamtes in
  census_data.csv.
- `turnout_cvap` (numeric): share of the citizen voting-age population
  (U.S. Citizens over 18) that voted for a presidential candidate,
  computed by total_votes / cvap. Citizen voting age population was
  taken from ACS 5-year estiamtes in census_data.csv.

## Notes:

1.  Original dataset included rows with (under candidate column)
    SPOILED, UNDERVOTES, OVERVOTES, or TOTAL VOTES CAST, in addition to
    the candidate vote breakdowns. Those rows were deleted from the raw
    MEDSL file because they are not votes for a candidate. Had they been
    included, they would have double counted votes or thrown off turnout
    rates.
2.  Turnout rates count presidential votes, not ballots, since spoiled
    or blank ballots were not included.
3.  Some counties reported votes separtley by mode (early, eletion day,
    absentee) in addition to the TOTAL row, so when a county has a TOTAL
    row, only the TOTAL row is used, if not votes would be double
    counted.
4.  Alaska was excluded entirely since MEDSL records Alaska results by
    state House district instead of by borough (or county), therefore
    the geography does not match the Census county estimates.
5.  VAP and CVAP come from ACS 5-year estiamtes (refer to
    census_data_codebook or census_data.csv for more info). THe 2008
    election is matched to the 2005-2009 ACS. The 2012 to 2024
    electiosna re matched to the 5 year estimate ending in that election
    year (for example 2020 uses 2016-2020). Since ACS estiamtes begin in
    2005-2009, turnout is missing for 2000 and 2004.
6.  CVAP is caluclated by (B05003_008 - B05003_012) + (B05003_019 -
    B05003_023). Refer to census_data_codebook or census_data.csv for
    more info.
7.  Counties with population estimates under 4000 do not have turnout
    calcualtions. ACS estiamtes in these counties have large sampling
    error, so 23 counties had turnout rates above 100% (for example
    Loving County TV in 2024 had 97 votes cast while the CVAP estimate
    of 33). Every case above 100% was in a county under 4,000 people.
8.  Consecutive 5-year estiamtes share survey years, so changes in
    turnout between elections party reflect “smoothed” denominators,
    rather than true year to year population change.
