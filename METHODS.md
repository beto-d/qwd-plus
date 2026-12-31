# QWD+, QWO+ and QWT+ methods and testing notes

By beto-d. Tests cover the 2010-2025 regular seasons, 512 team-seasons, using nflverse play-by-play.

## Definitions

- **QWD+**: the formula in the README, worked out separately for each season.
- **Raw EPA**: EPA per play allowed on scrimmage plays with a win probability from 5% to 95%. No kneels or spikes. It uses nflverse's pass and rush flags, so it includes called passes and runs that were wiped out by a penalty. Flipped so higher is better.
- **One-score game**: decided by 8 points or fewer. Ties count as half a win.
- **Gap**: QWD+ minus raw EPA, both in standard deviations for that season. A positive gap means a team rates higher in QWD+ than in raw EPA.

Everything is compared within its own season, so changes in league scoring don't affect the results.

## 1. Does QWD+ add anything beyond raw EPA?

Two regressions for each outcome:

- Model A: outcome ~ raw EPA
- Model B: outcome ~ raw EPA + QWD+

The R² here is ordinary least squares R², not adjusted. The outcome and both ratings are centered on their season average, then divided by their standard deviation across all seasons in the test. "QWD+ effect" is how many standard deviations the outcome moves when QWD+ is one standard deviation higher and raw EPA stays the same.

| Outcome | Team-seasons | R², raw EPA | R², + QWD+ | Gain (95% CI) | QWD+ effect (95% CI) |
|---|---|---|---|---|---|
| Win percentage | 512 | 0.337 | 0.355 | 0.018 (0.005 to 0.042) | +0.42 (+0.21 to +0.64) |
| One-score win percentage | 512 | 0.111 | 0.216 | 0.104 (0.067 to 0.152) | +1.01 (+0.81 to +1.23) |
| Playoff wins (playoff teams only) | 204 | 0.012 | 0.022 | 0.010 (0.000 to 0.046) | -0.26 (-0.55 to +0.05) |
| Fewer playoff points allowed (playoff teams only) | 204 | 0.016 | 0.069 | 0.053 (0.006 to 0.114) | -0.60 (-0.87 to -0.22) |
| Next season's raw EPA | 480 | 0.080 | 0.080 | 0.000 (0.000 to 0.009) | +0.02 (-0.23 to +0.27) |

**Making the playoffs** is a yes or no outcome, so it uses logistic regression and McFadden's pseudo-R². That number can't be compared to the R² values above.

| Outcome | Team-seasons | Pseudo-R², raw EPA | Pseudo-R², + QWD+ | Gain (95% CI) | Odds ratio per 1 SD of QWD+ (95% CI) |
|---|---|---|---|---|---|
| Made the playoffs | 512 | 0.157 | 0.178 | 0.021 (0.006 to 0.054) | 3.5 (1.9 to 8.0) |

A gain in R² can't go below zero, so for that column a low end near 0.000 means no clear gain. The effect column is the better guide.

## 2. Does the gap carry over?

| Comparison | Team-seasons | Correlation (95% CI) |
|---|---|---|
| Weeks 1-9 to the rest of the same season | 512 | 0.013 (-0.047 to 0.075) |
| One season to the next | 480 | -0.065 (-0.177 to 0.040) |

The gap showed no meaningful carryover in this sample. That doesn't prove closing skill doesn't exist. It means this measure didn't pick up a lasting one, and a different measure or more data could.

### Do the ranges hold up another way?

Teams in the same season share opponents and league-wide conditions, so the ranges were also worked out by season and by franchise and season together (two-way clustering). The effects are the same ones as above.

| Result | Estimate | By franchise | By season | Two-way |
|---|---|---|---|---|
| Win percentage | +0.42 | +0.23 to +0.64 | +0.26 to +0.58 | +0.24 to +0.61 |
| One-score win percentage | +1.01 | +0.80 to +1.24 | +0.87 to +1.15 | +0.87 to +1.14 |
| Playoff wins | -0.26 | -0.55 to +0.06 | -0.58 to +0.03 | -0.60 to +0.07 |
| Fewer playoff points allowed | -0.60 | -0.88 to -0.23 | -1.00 to -0.22 | -1.04 to -0.16 |
| Next season's raw EPA | +0.02 | -0.24 to +0.28 | -0.21 to +0.24 | -0.20 to +0.24 |
| Made the playoffs (odds ratio) | 3.5 | 1.9 to 8.0 | 2.4 to 5.4 | 2.1 to 5.7 |
| Gap, early to late season | 0.013 | -0.048 to 0.078 | -0.057 to 0.069 | -0.013 to 0.039 |
| Gap, one season to the next | -0.065 | -0.173 to 0.034 | -0.192 to 0.038 | -0.216 to 0.085 |

No conclusion changes under any of the three. With only 16 seasons, the season and two-way ranges are rough. When they disagree, use the widest. The franchise ranges differ slightly from the tables above because each bootstrap draws new random samples.

## 3. Weights

50/25/25 was chosen while looking at 2020-2026. On 2010-2019, which wasn't used to choose it, it was compared to eight other mixes on average correlation with points allowed, fourth-quarter points, second-half points and wins. Several were close, so it's a reasonable choice, not a proven best one.

| Q1-Q3 EPA / Q4 EPA / Q4 WPA | Average, 2010-2019 |
|---|---|
| **50 / 25 / 25** | **0.618** |
| 40 / 30 / 30 | 0.613 |
| 50 / 50 / 0 | 0.610 |
| 60 / 20 / 20 | 0.609 |
| 50 / 0 / 50 | 0.604 |
| 33 / 33 / 33 | 0.603 |
| 70 / 15 / 15 | 0.589 |
| 80 / 10 / 10 | 0.562 |
| 80 / 20 / 0 | 0.562 |

## 4. Tests where QWD+ didn't win

**Games left out of the grade.** Each season was split into odd and even weeks. Grades from one half were compared to the other half on five results that don't favor the fourth quarter: points per drive, drive stop rate, third-down stops, fourth-down stops and red zone touchdown prevention. These are average correlations.

| | 2010-2025 | 2001-2009 |
|---|---|---|
| QWD+ | 0.155 | 0.242 |
| Raw EPA | 0.156 | 0.251 |
| Opponent-adjusted QWD+ | 0.177 | 0.248 |
| Opponent-adjusted raw EPA | 0.176 | 0.261 |

QWD+ and raw EPA were about even. A separate rebuild with a different setup had raw EPA slightly ahead on 2001-2009. Adjusting for opponents helped in 2010-2025, but it helped raw EPA just as much and the gain wasn't clear on the older seasons, so it isn't part of the formula.

## 5. QWO+ (offense)

QWO+ uses the QWD+ formula and weights without changes, so no season was used to tune it for offense. It counts plays by the offense, plus all offensive penalties on plays that didn't count.

| Correlation with | QWO+, 2010-2019 | Raw EPA | QWO+, 2020-2025 | Raw EPA |
|---|---|---|---|---|
| Points scored | 0.847 | 0.896 | 0.854 | 0.897 |
| Fourth-quarter and OT points | 0.590 | 0.493 | 0.553 | 0.422 |
| Second-half points | 0.730 | 0.710 | 0.744 | 0.697 |
| Wins | 0.762 | 0.740 | 0.790 | 0.764 |
| Average | 0.732 | 0.710 | 0.735 | 0.695 |

Points here are offensive touchdowns, their extra points and conversions, and field goals. Fourth-quarter points are part of three of these four results, which favors QWO+. Raw EPA is the better match for total scoring.

The gap between QWO+ and raw EPA didn't carry over from Weeks 1-9 to the rest of the season (correlation 0.01).

## 6. QWT+ (team)

QWT+ is QWO+ plus QWD+, rescaled to an average of 100 and a standard deviation of 10.

| Correlation with | QWT+ | Offense and defense raw EPA | Point differential |
|---|---|---|---|
| Same-season wins, 2010-2019 | 0.934 | 0.892 | 0.917 |
| Same-season wins, 2020-2025 | 0.919 | 0.887 | 0.904 |
| Weeks 1-9 to wins the rest of the way, 2010-2025 | 0.403 | 0.419 | 0.449 |

The match with same-season wins is partly built in, because win probability is part of the formula. QWT+ isn't meant to predict, and point differential does that better.

An independent rebuild matched all 32 teams on QWO+, QWD+ and QWT+ through Week 16 of 2026.

## Known issues

These came out of an independent rebuild of v1.0, which matched every number on the Week 16 leaderboard.

- **Offensive penalties on wiped-out plays count.** Through Week 16 of 2026 there are 544 of them. Without them, no team moves more than 4 spots, but Pittsburgh passes Minnesota for first and Baltimore goes from 21st to 19th.
- **Raw EPA ranks depend on the same choice.** Leaving wiped-out plays out of raw EPA changes 16 of 32 ranks through Week 16. Minnesota goes from 1st to 3rd and Jacksonville from 3rd to 1st. Baltimore stays 14th.
- **A few older plays are flagged wrong in the source data.** From 2010 to 2018, 14 kicking plays are counted as passes or runs and 57 real plays are left out. Fixing them moves no team more than 2 spots or about 1 point in any season, and no ranks change from 2017 on. For QWO+, fixing these plays and one play counted twice moves a grade 0.7 points and 3 spots at most.
- **The win probability filter matters some.** Counting every fourth-quarter and overtime snap moves one team 5 spots (the Rams, 16th to 11th) through Week 16.

## Limits

- **Win probability overlaps with winning.** Holding a late lead raises win probability by definition, so part of the link to wins and one-score games is built in. Those results describe what happened. They don't show cause.
- **Fourth-quarter EPA and WPA overlap.** Their average correlation within a season is about 0.82.
- **Playoff teams aren't a random group.** The playoff results only cover teams that got in, which can distort the comparison.
- **There's no schedule adjustment.**
- **Several outcomes were tested,** with no correction for that. Treat the smaller results with more caution.

Unless a table says otherwise, confidence intervals come from a bootstrap that resamples whole franchises, so each team's seasons stay together. The season ranges resample whole seasons the same way. The two-way ranges use clustered standard errors. The bootstraps used 3,000 random draws, or 600 to 800 for the playoff odds, so a rerun will give slightly different ranges.
