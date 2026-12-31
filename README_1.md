# QWD+ (Quarter-Weighted Defense)

**Created by [beto-d](https://github.com/beto-d). Version 1.1, December 2026.**

QWD+ ("quad plus") shows how an NFL defense has performed this season and where it ranks against the other 31. 100 is average, and higher is better.

Half the grade comes from the first three quarters. The other half comes from the fourth quarter and overtime, because I think that's when stops matter most.

![QWD+ through Week 16, 2026](qwd_plus_chart_2026_wk16.png)

## The formula

| Part | Weight |
|---|---|
| Q1-Q3 EPA per play allowed | 50% |
| Q4/OT EPA per play allowed | 25% |
| Q4/OT defensive win probability added, per game | 25% |

- Each part is compared to the league average, combined, and put on a scale where 100 is average and 10 points is one standard deviation.
- Q1, Q2 and Q3 are graded together as one block. They don't have separate weights.
- Only plays with a win probability from 5% to 95% count, so most garbage time is left out. Kneels and spikes are out.
- Penalties count, even when the play itself didn't. That covers every defensive penalty, plus offensive penalties on called passes and runs, like holding. False starts and other pre-snap offensive penalties usually don't count.

| Score | Tier |
|---|---|
| 115 and up | Elite |
| 105 to 114.9 | Strong |
| 95 to 104.9 | Average |
| 85 to 94.9 | Below Avg |
| Under 85 | Disaster |

## What it isn't

- **Not a prediction.** It describes what has already happened.
- **Not adjusted for schedule.** It doesn't account for who a defense has played.
- **Not a clutch rating.** A bad fourth quarter counts here, but in testing, fourth-quarter fades barely carried over from early in a season to late.
- **Not far from raw EPA for most teams.** The rankings are close (rank correlation of about 0.94, 2010-2019). The interesting teams are the ones where they split.

Teams with close scores are close in quality, so don't read much into a spot or two.

## How it held up

The formula was built using 2020-2025 and the 2026 season so far, then run on 2010-2019 (320 team-seasons) without changes. This is how closely each stat matched points allowed, fourth-quarter points, second-half points and wins, averaged:

| Stat | 2010-2019 | 2020-2025 |
|---|---|---|
| Points per drive allowed | 0.652 | 0.614 |
| QWD+ | 0.618 | 0.606 |
| Raw EPA per play | 0.585 | 0.577 |

QWD+ matched better than raw EPA in both. Points per drive matched best overall, and QWD+ matched fourth-quarter points best.

Full definitions, tests and known issues are in [METHODS.md](METHODS.md).

In games left out of the grade, QWD+ was no better than raw EPA at describing a defense. What it does better is show how a season went, finish included.

## Offense and team: QWO+ and QWT+

- **QWO+ (Quarter-Weighted Offense)** is the same formula and weights for the team with the ball.
- **QWT+ (Quarter-Weighted Team)** adds QWO+ and QWD+ and puts the total back on the 100 scale. It doesn't include special teams.

![QWO+ and QWD+ through Week 16, 2026](qwt_plus_chart_2026_wk16.png)

| Rank | Team | QWT+ | QWO+ (rank) | QWD+ (rank) |
|---|---|---|---|---|
| 1 | SF | 121.3 | 123.8 (1) | 108.5 (6) |
| 2 | JAX | 114.3 | 105.5 (10) | 116.1 (3) |
| 3 | DEN | 111.4 | 107.3 (8) | 110.1 (5) |
| 4 | KC | 111.3 | 109.1 (7) | 108.1 (8) |
| 5 | SEA | 111.3 | 101.4 (13) | 115.7 (4) |
| 6 | BUF | 110.3 | 118.8 (2) | 96.9 (19) |
| 7 | MIN | 109.3 | 94.0 (24) | 120.1 (1) |
| 8 | CHI | 108.8 | 106.7 (9) | 106.6 (9) |
| 9 | PIT | 107.7 | 91.7 (26) | 119.9 (2) |
| 10 | DET | 107.1 | 109.4 (5) | 101.3 (14) |
| 11 | LA | 105.6 | 109.2 (6) | 99.3 (16) |
| 12 | CIN | 105.3 | 111.7 (4) | 96.3 (20) |
| 13 | NYG | 104.0 | 104.3 (11) | 101.7 (12) |
| 14 | GB | 101.5 | 99.4 (15) | 102.9 (10) |
| 15 | NE | 101.1 | 100.3 (14) | 101.4 (13) |
| 16 | CLE | 99.8 | 96.8 (23) | 102.9 (11) |
| 17 | CAR | 99.5 | 103.8 (12) | 95.4 (22) |
| 18 | TB | 99.0 | 90.1 (27) | 108.3 (7) |
| 19 | WAS | 98.9 | 98.2 (19) | 100.1 (15) |
| 20 | HOU | 98.3 | 98.4 (18) | 99.0 (17) |
| 21 | NYJ | 96.3 | 97.0 (22) | 97.4 (18) |
| 22 | BAL | 95.8 | 97.8 (20) | 95.9 (21) |
| 23 | NO | 95.0 | 97.6 (21) | 94.9 (23) |
| 24 | DAL | 92.7 | 112.0 (3) | 76.9 (32) |
| 25 | LV | 92.2 | 98.6 (17) | 89.5 (30) |
| 26 | ARI | 90.1 | 93.4 (25) | 91.6 (28) |
| 27 | TEN | 88.2 | 99.3 (16) | 82.8 (31) |
| 28 | IND | 86.7 | 87.6 (28) | 92.3 (25) |
| 29 | MIA | 86.0 | 86.9 (29) | 91.9 (26) |
| 30 | ATL | 85.9 | 85.9 (31) | 92.8 (24) |
| 31 | PHI | 85.4 | 86.0 (30) | 91.9 (27) |
| 32 | LAC | 79.9 | 78.2 (32) | 91.4 (29) |

QWT+ lines up closely with a team's record, but win probability is part of the formula, so some of that is built in. For predicting the rest of a season, point differential did better.

## 2026 defenses through Week 16

| Rank | Team | QWD+ | Tier | Raw EPA rank |
|---|---|---|---|---|
| 1 | MIN | 120.1 | Elite | 1 |
| 2 | PIT | 119.9 | Elite | 6 |
| 3 | JAX | 116.1 | Elite | 3 |
| 4 | SEA | 115.7 | Elite | 2 |
| 5 | DEN | 110.1 | Strong | 12 |
| 6 | SF | 108.5 | Strong | 7 |
| 7 | TB | 108.3 | Strong | 5 |
| 8 | KC | 108.1 | Strong | 4 |
| 9 | CHI | 106.6 | Strong | 8 |
| 10 | GB | 102.9 | Average | 11 |
| 11 | CLE | 102.9 | Average | 9 |
| 12 | NYG | 101.7 | Average | 19 |
| 13 | NE | 101.4 | Average | 16 |
| 14 | DET | 101.3 | Average | 15 |
| 15 | WAS | 100.1 | Average | 17 |
| 16 | LA | 99.3 | Average | 10 |
| 17 | HOU | 99.0 | Average | 13 |
| 18 | NYJ | 97.4 | Average | 18 |
| 19 | BUF | 96.9 | Average | 20 |
| 20 | CIN | 96.3 | Average | 22 |
| 21 | BAL | 95.9 | Average | 14 |
| 22 | CAR | 95.4 | Average | 23 |
| 23 | NO | 94.9 | Below Avg | 21 |
| 24 | ATL | 92.8 | Below Avg | 26 |
| 25 | IND | 92.3 | Below Avg | 24 |
| 26 | MIA | 91.9 | Below Avg | 28 |
| 27 | PHI | 91.9 | Below Avg | 25 |
| 28 | ARI | 91.6 | Below Avg | 29 |
| 29 | LAC | 91.4 | Below Avg | 27 |
| 30 | LV | 89.5 | Below Avg | 31 |
| 31 | TEN | 82.8 | Disaster | 30 |
| 32 | DAL | 76.9 | Disaster | 32 |

## Run it yourself

You need R and these packages:

```r
install.packages(c("nflreadr", "dplyr", "tidyr", "tibble", "ggplot2", "ggrepel"))
```

```
Rscript qwd_plus.R                # 2026, Week 16, Ravens
Rscript qwd_plus.R 2026 17        # another week
Rscript qwd_plus.R 2025 18 PIT    # another season and team
```

It prints all three boards and saves the CSVs and charts.

## Credit

If you use QWD+, please credit "QWD+ by beto-d" (or QWO+ and QWT+) and link here. Play-by-play data comes from [nflverse](https://github.com/nflverse).

Copyright (c) 2026 beto-d.
