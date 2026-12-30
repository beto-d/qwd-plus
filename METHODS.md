# QWD+ methods and testing notes

By beto-d. Tests cover the 2010-2025 regular seasons, 512 team-seasons, using nflverse play-by-play.

## Definitions

- **QWD+**: the formula in the README, worked out separately for each season.
- **Raw EPA**: EPA per play allowed on scrimmage plays with a win probability from 5% to 95%. No kneels, spikes or penalties on plays that didn't count. Flipped so higher is better.
- **One-score game**: decided by 8 points or fewer. Ties count as half a win.
- **Gap**: QWD+ minus raw EPA, both in standard deviations for that season. A positive gap means a team rates higher in QWD+ than in raw EPA.

Everything is compared within its own season, so changes in league scoring don't affect the results.

## 1. Does QWD+ add anything beyond raw EPA?

Two regressions for each outcome:

- Model A: outcome ~ raw EPA
- Model B: outcome ~ raw EPA + QWD+

The R² here is ordinary least squares R², not adjusted. The outcome and both ratings are standardized within season. "QWD+ effect" is how many standard deviations the outcome moves when QWD+ is one standard deviation higher and raw EPA stays the same.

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

50/25/25 was chosen while looking at 2020-2026. On 2010-2019, which wasn't used to choose it, it was compared to eight other mixes on average correlation with points allowed, fourth-quarter points, second-half points and wins. It scored highest (0.618, with the others from 0.562 to 0.613). Several were close, so it's a reasonable choice, not a proven best one.

## Limits

- **Win probability overlaps with winning.** Holding a late lead raises win probability by definition, so part of the link to wins and one-score games is built in. Those results describe what happened. They don't show cause.
- **Fourth-quarter EPA and WPA overlap.** Their average correlation within a season is about 0.82.
- **Playoff teams aren't a random group.** The playoff results only cover teams that got in, which can distort the comparison.
- **There's no schedule adjustment.**
- **Several outcomes were tested,** with no correction for that. Treat the smaller results with more caution.

Unless a table says otherwise, confidence intervals come from a bootstrap that resamples whole franchises, so each team's seasons stay together. The season ranges resample whole seasons the same way. The two-way ranges use clustered standard errors.
