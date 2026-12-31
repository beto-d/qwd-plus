# QWD+ (Quarter-Weighted Defense)

**Created by [beto-d](https://github.com/beto-d). Version 1.0.1, December 2026.**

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

## 2026 through Week 16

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
install.packages(c("nflreadr", "dplyr", "tidyr", "tibble", "ggplot2"))
```

```
Rscript qwd_plus.R                # 2026, Week 16, Ravens
Rscript qwd_plus.R 2026 17        # another week
Rscript qwd_plus.R 2025 18 PIT    # another season and team
```

It prints the full board and saves a CSV and a chart.

## Credit

If you use QWD+, please credit "QWD+ by beto-d" and link here. Play-by-play data comes from [nflverse](https://github.com/nflverse).

Copyright (c) 2026 beto-d.
