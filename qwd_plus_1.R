# ==============================================================================
# QWD+ (Quarter-Weighted Defense), with QWO+ (offense) and QWT+ (team), version 1.1
# Created by beto-d | https://github.com/beto-d | Copyright (c) 2026 beto-d
# ==============================================================================
# What it is:
#   QWD+ shows how an NFL defense has performed this season and where it ranks
#   against the other 31. 100 is average, and higher is better. Half the grade
#   comes from the first three quarters and half from the fourth quarter and
#   overtime. It describes what has happened so far. It does not predict what is
#   next, and it is not adjusted for schedule.
#
# Formula:
#   QWD+ = 100 + 10 * Z(0.50 * Z_Q1Q3_EPA + 0.25 * Z_Q4OT_EPA + 0.25 * Z_Q4OT_CompWPA_g)
#
#   QWO+ is the same formula for the offense. QWT+ adds QWO+ and QWD+ and puts the
#   total back on the 100 scale. It does not include special teams.
#
#   Q1, Q2 and Q3 are graded together as one block. They do not have separate weights.
#
# Scale:
#   League average = 100, standard deviation = 10, set within each season.
#   Tiers: Elite (>=115), Strong (105-114.9), Average (95-104.9),
#          Below Avg (85-94.9), Disaster (<85)
#
# Inputs:
#   - Defensive plays with pre-snap win probability from 5% to 95%, no kneels/spikes
#   - Penalties on plays that did not count: all defensive ones, plus offensive ones
#     when nflverse marks the play as a called pass or run (such as holding)
#   - Q4/OT defensive win probability added per game, same 5%-95% range
#
# Usage:
#   Rscript qwd_plus.R                  # Defaults: 2026, Week 16, BAL
#   Rscript qwd_plus.R 2026 17          # Another week
#   Rscript qwd_plus.R 2026 18 PIT      # Another week and spotlight team
#   If the week you ask for has no games yet, the script uses the latest week it has.
# ==============================================================================

# Install once if needed:
# install.packages(c("nflreadr", "dplyr", "tidyr", "tibble", "ggplot2", "ggrepel"))

suppressPackageStartupMessages({
  library(nflreadr)
  library(dplyr)
  library(tidyr)
  library(tibble)
})
options(pillar.sigfig = 4)

# --- Configuration (Override via CLI args) ------------------------------------
args <- commandArgs(trailingOnly = TRUE)

SEASON       <- if (length(args) >= 1) as.integer(args[1]) else 2026L
MAX_WEEK     <- if (length(args) >= 2) as.integer(args[2]) else 16L
SPOTLIGHT_TM <- if (length(args) >= 3) toupper(args[3])    else "BAL"
if (is.na(SEASON) || is.na(MAX_WEEK) || MAX_WEEK < 1) {
  stop("Season and week must be numbers, for example: Rscript qwd_plus.R 2026 17 BAL", call. = FALSE)
}

EXPORT_CSV   <- TRUE
EXPORT_CHART <- TRUE

# --- Helper Functions ---------------------------------------------------------

std_z <- function(x) {
  s <- sd(x, na.rm = TRUE)
  if (is.na(s) || s == 0) return(rep(0, length(x)))
  as.numeric((x - mean(x, na.rm = TRUE)) / s)
}

flipped_z <- function(x) {
  -std_z(x)
}

to_plus_index <- function(z) {
  100 + 10 * std_z(z)
}

assign_tier <- function(score) {
  case_when(
    is.na(score) ~ "No grade",
    score >= 115 ~ "Elite",
    score >= 105 ~ "Strong",
    score >=  95 ~ "Average",
    score >=  85 ~ "Below Avg",
    TRUE         ~ "Disaster"
  )
}

ordinal <- function(n) {
  suffix <- if (n %% 100 %in% 11:13) "th" else c("th", "st", "nd", "rd", rep("th", 6))[n %% 10 + 1]
  paste0(n, suffix)
}

# TRUE where a value is at least one standard deviation above the league average
is_high <- function(x) {
  coalesce(std_z(x) >= 1, FALSE)
}

# Classify opposing QBs into Top-16 qualified starters vs Bottom-16 / Backups
classify_qbs <- function(pbp_sub) {
  n_wks  <- n_distinct(pbp_sub$week)
  min_db <- max(50L, as.integer(10 * n_wks))

  qb_stats <- pbp_sub |>
    filter(
      !is.na(pass) & pass == 1,
      (is.na(qb_kneel) | qb_kneel == 0),
      (is.na(qb_spike) | qb_spike == 0),
      !is.na(passer_player_id),
      !is.na(epa)
    ) |>
    group_by(passer_player_id) |>
    summarise(
      qb_name = first(na.omit(passer_player_name)),
      qb_team = first(na.omit(posteam)),
      db      = n(),
      qb_epa  = mean(epa, na.rm = TRUE),
      .groups = "drop"
    )

  top16_ids <- qb_stats |>
    filter(db >= min_db) |>
    arrange(desc(qb_epa)) |>
    slice_head(n = 16) |>
    mutate(qb_rk = row_number())

  qb_table <- qb_stats |>
    left_join(select(top16_ids, passer_player_id, qb_rk), by = "passer_player_id") |>
    mutate(qb_tier = if_else(!is.na(qb_rk), "Top16_QB", "Bot16_Backup"))

  game_qb <- pbp_sub |>
    filter(!is.na(pass) & pass == 1, !is.na(passer_player_id), !is.na(posteam)) |>
    count(game_id, posteam, passer_player_id, name = "g_db") |>
    group_by(game_id, posteam) |>
    arrange(desc(g_db), .by_group = TRUE) |>
    slice_head(n = 1) |>
    ungroup() |>
    left_join(select(qb_table, passer_player_id, qb_name, qb_tier, qb_rk), by = "passer_player_id") |>
    mutate(qb_tier = coalesce(qb_tier, "Bot16_Backup"))

  list(top16 = top16_ids, game_qb = game_qb)
}

# Build drive-level defensive points allowed (excludes pick-6, fumble-return & ST TDs)
build_drives_qtr <- function(pbp_sub, competitive_only = FALSE) {
  drives <- pbp_sub |>
    filter(!is.na(fixed_drive), !is.na(posteam), !is.na(defteam), !is.na(qtr)) |>
    group_by(game_id, week, posteam, defteam, fixed_drive) |>
    summarise(
      open_wp = first(na.omit(wp)),
      scrim_plays = sum(
        ((!is.na(pass) & pass == 1) | (!is.na(rush) & rush == 1)) &
          (is.na(qb_kneel) | qb_kneel == 0) &
          (is.na(qb_spike) | qb_spike == 0),
        na.rm = TRUE
      ),
      off_tds = sum(
        !is.na(touchdown) & touchdown == 1 &
          !is.na(td_team) & td_team == posteam &
          (is.na(return_touchdown) | return_touchdown == 0),
        na.rm = TRUE
      ),
      xp_good     = sum(!is.na(extra_point_result) & extra_point_result == "good", na.rm = TRUE),
      two_pt_good = sum(!is.na(two_point_conv_result) & two_point_conv_result == "success", na.rm = TRUE),
      fg_good     = sum(!is.na(field_goal_result) & field_goal_result == "made", na.rm = TRUE),
      score_qtr   = {
        sc_idx <- (!is.na(touchdown) & touchdown == 1 & !is.na(td_team) & td_team == posteam &
                     (is.na(return_touchdown) | return_touchdown == 0)) |
                  (!is.na(field_goal_result) & field_goal_result == "made")
        if (any(sc_idx)) max(qtr[sc_idx], na.rm = TRUE) else max(qtr, na.rm = TRUE)
      },
      .groups = "drop"
    ) |>
    filter(scrim_plays >= 1 | fg_good == 1) |>
    mutate(
      pts_allowed = if_else(
        off_tds > 0,
        6 * off_tds + pmin(xp_good, off_tds) + 2 * pmin(two_pt_good, off_tds),
        0
      ) + 3 * fg_good,
      qtr_bucket = if_else(score_qtr >= 4, "Q4_OT", paste0("Q", score_qtr))
    )

  if (competitive_only) {
    drives <- drives |> filter(!is.na(open_wp), open_wp >= 0.05, open_wp <= 0.95)
  }
  drives
}

# --- Core QWD+ Computation Engine ---------------------------------------------
compute_qwd_plus <- function(pbp_sub) {
  qb_info <- classify_qbs(pbp_sub)

  def_snaps <- pbp_sub |>
    filter(!is.na(defteam), !is.na(posteam), !is.na(qtr), !is.na(epa), !is.na(wp)) |>
    mutate(
      is_scrim = ((!is.na(pass) & pass == 1) | (!is.na(rush) & rush == 1)) &
        (is.na(qb_kneel) | qb_kneel == 0) &
        (is.na(qb_spike) | qb_spike == 0),
      is_def_noplay_pen = (!is.na(play_type) & play_type == "no_play" &
                             !is.na(penalty) & penalty == 1 &
                             !is.na(penalty_team) & penalty_team == defteam),
      is_any_def_pen    = (!is.na(penalty) & penalty == 1 &
                             !is.na(penalty_team) & penalty_team == defteam),
      def_wpa    = -wpa,
      comp_play  = wp >= 0.05 & wp <= 0.95,
      qtr_bucket = if_else(qtr >= 4, "Q4_OT", paste0("Q", qtr))
    ) |>
    filter(is_scrim | is_def_noplay_pen) |>
    left_join(select(qb_info$game_qb, game_id, posteam, qb_name, qb_tier),
              by = c("game_id", "posteam")) |>
    mutate(qb_tier = coalesce(qb_tier, "Bot16_Backup"))

  comp_all   <- def_snaps |> filter(comp_play)
  comp_scrim <- comp_all  |> filter(is_scrim)

  # 1. Raw EPA benchmark (time-blind scrimmage EPA without no-play penalties)
  raw_tbl <- comp_scrim |>
    group_by(defteam) |>
    summarise(raw_epa = mean(epa, na.rm = TRUE), .groups = "drop")

  # 2. QWD+ Pillars 1 & 2 (Q1-Q3 EPA & Q4/OT EPA, competitive + def penalties)
  #    plus Sidecar Tags (Q4 Fade & Top-16 QB EPA)
  epa_tbl <- comp_all |>
    group_by(defteam) |>
    summarise(
      epa_full_pen = mean(epa, na.rm = TRUE),
      epa_q1q3     = mean(epa[qtr <= 3], na.rm = TRUE),
      epa_q4       = mean(epa[qtr >= 4], na.rm = TRUE),
      top16_qb_epa = mean(epa[qb_tier == "Top16_QB"], na.rm = TRUE),
      bot16_qb_epa = mean(epa[qb_tier == "Bot16_Backup"], na.rm = TRUE),
      top16_games  = n_distinct(game_id[qb_tier == "Top16_QB"]),
      comp_snaps   = n(),
      noplay_pens  = sum(is_def_noplay_pen & !is_scrim, na.rm = TRUE),
      .groups      = "drop"
    ) |>
    mutate(
      q4_fade = epa_q4 - epa_q1q3,
      qb_gap  = top16_qb_epa - bot16_qb_epa
    )

  # 3. QWD+ Pillar 3 (Competitive Q4/OT Defensive WPA per game)
  wpa_tbl <- def_snaps |>
    filter(!is.na(def_wpa)) |>
    group_by(defteam) |>
    summarise(
      games          = n_distinct(game_id),
      tot_wpa        = sum(def_wpa, na.rm = TRUE),
      wpa_pg         = sum(def_wpa, na.rm = TRUE) / n_distinct(game_id),
      wpa_q4_comp_g  = sum(def_wpa[qtr >= 4 & comp_play], na.rm = TRUE) / n_distinct(game_id),
      wpa_q4_all_g   = sum(def_wpa[qtr >= 4], na.rm = TRUE) / n_distinct(game_id),
      epa_q4_all     = mean(epa[qtr >= 4], na.rm = TRUE),
      .groups        = "drop"
    )

  # 4. Drive scoring & Team Win% (for outcome alignment audit)
  all_drv  <- build_drives_qtr(pbp_sub, competitive_only = FALSE)
  comp_drv <- build_drives_qtr(pbp_sub, competitive_only = TRUE)

  ppd_tbl <- comp_drv |>
    group_by(defteam) |>
    summarise(raw_ppd = mean(pts_allowed, na.rm = TRUE), .groups = "drop")

  pts_tbl <- all_drv |>
    group_by(defteam) |>
    summarise(
      def_pts_pg = sum(pts_allowed, na.rm = TRUE) / n_distinct(game_id),
      q4_pts_pg  = sum(pts_allowed[score_qtr >= 4], na.rm = TRUE) / n_distinct(game_id),
      h2_pts_pg  = sum(pts_allowed[score_qtr >= 3], na.rm = TRUE) / n_distinct(game_id),
      .groups    = "drop"
    )

  g_res <- pbp_sub |>
    group_by(game_id) |>
    summarise(
      home_team  = first(home_team),
      away_team  = first(away_team),
      home_score = max(home_score, na.rm = TRUE),
      away_score = max(away_score, na.rm = TRUE),
      .groups    = "drop"
    )

  win_tbl <- bind_rows(
    transmute(g_res, defteam = home_team, w = case_when(home_score > away_score ~ 1, home_score == away_score ~ 0.5, TRUE ~ 0)),
    transmute(g_res, defteam = away_team, w = case_when(away_score > home_score ~ 1, away_score == home_score ~ 0.5, TRUE ~ 0))
  ) |>
    group_by(defteam) |>
    summarise(win_pct = mean(w, na.rm = TRUE), .groups = "drop")

  # 5. Assemble Official QWD+ Table
  lb <- raw_tbl |>
    inner_join(epa_tbl, by = "defteam") |>
    inner_join(wpa_tbl, by = "defteam") |>
    inner_join(ppd_tbl, by = "defteam") |>
    inner_join(pts_tbl, by = "defteam") |>
    inner_join(win_tbl, by = "defteam") |>
    mutate(
      # Standardized pillars (higher = better defense)
      Z_Q1Q3    = flipped_z(epa_q1q3),
      Z_Q4_EPA  = flipped_z(epa_q4),
      Z_Q4_WPA  = std_z(wpa_q4_comp_g),

      # Official QWD+ Index (exact mean = 100.0, exact SD = 10.0)
      qwd_raw   = 0.50 * Z_Q1Q3 + 0.25 * Z_Q4_EPA + 0.25 * Z_Q4_WPA,
      QWD_Plus  = to_plus_index(qwd_raw),
      Tier      = assign_tier(QWD_Plus),

      # Ranks & Deltas
      QWD_Rk    = min_rank(desc(QWD_Plus)),
      RawEPA_Rk = min_rank(raw_epa),
      Top16_Rk  = min_rank(top16_qb_epa),
      Shift     = RawEPA_Rk - QWD_Rk,  # Positive = ranks higher in QWD+ than in raw EPA

      # Notes: what happened, for teams at least 1 SD from the league average
      Note_Q4 = case_when(
        is_high(q4_fade)  ~ "Worse in Q4",
        is_high(-q4_fade) ~ "Better in Q4",
        TRUE              ~ ""
      ),
      Note_QB = if_else(is_high(qb_gap) & top16_games >= 3, "Worse vs top QBs", ""),
      Notes   = case_when(
        Note_Q4 != "" & Note_QB != "" ~ paste(Note_Q4, Note_QB, sep = "; "),
        Note_Q4 != ""                 ~ Note_Q4,
        Note_QB != ""                 ~ Note_QB,
        TRUE                          ~ "-"
      ),

      # Same formula with every Q4/OT snap counted, to show what the 5%-95% filter does there
      QWD_AllQ4 = to_plus_index(0.50 * Z_Q1Q3 + 0.25 * flipped_z(epa_q4_all) + 0.25 * std_z(wpa_q4_all_g)),
      Filter_Move = QWD_Rk - min_rank(desc(QWD_AllQ4))
    ) |>
    arrange(QWD_Rk)

  list(
    leaderboard = lb,
    def_snaps   = def_snaps,
    all_drv     = all_drv,
    qb_info     = qb_info,
    meta        = list(
      games_n       = n_distinct(pbp_sub$game_id),
      weeks_n       = n_distinct(pbp_sub$week),
      snaps_total   = nrow(def_snaps),
      snaps_comp    = nrow(comp_all),
      noplay_comp_n = sum(comp_all$is_def_noplay_pen, na.rm = TRUE)
    )
  )
}

# --- Shareable Chart Generator (ggplot2 with clean base-R PNG fallback) -------
save_qwd_chart <- function(lb, season, week_label, out_file) {
  plot_df <- lb |>
    filter(!is.na(QWD_Plus)) |>
    arrange(QWD_Plus) |>
    mutate(
      Team_Lbl  = paste0("#", QWD_Rk, " ", defteam),
      Score_Lbl = sprintf("%.1f (%s)", QWD_Plus, if_else(Shift == 0, "0", sprintf("%+d", Shift))),
      Tier_Col = case_when(
        QWD_Plus >= 115 ~ "#1B6B52",  # Elite: deep teal
        QWD_Plus >= 105 ~ "#3A86A8",  # Strong: steel blue
        QWD_Plus >=  95 ~ "#7A8490",  # Average: slate gray
        QWD_Plus >=  85 ~ "#D9822B",  # Below Avg: amber
        TRUE            ~ "#B83A3A"   # Disaster: crimson
      )
    )

  if (requireNamespace("ggplot2", quietly = TRUE)) {
    plot_df$Team_Lbl <- factor(plot_df$Team_Lbl, levels = plot_df$Team_Lbl)

    p <- ggplot2::ggplot(plot_df, ggplot2::aes(x = Team_Lbl, y = QWD_Plus)) +
      ggplot2::geom_hline(yintercept = 100, linetype = "dashed", color = "#333333", linewidth = 0.6) +
      ggplot2::geom_segment(
        ggplot2::aes(xend = Team_Lbl, y = 100, yend = QWD_Plus, color = I(Tier_Col)),
        linewidth = 1.6
      ) +
      ggplot2::geom_point(ggplot2::aes(color = I(Tier_Col)), size = 3.2) +
      ggplot2::geom_text(
        ggplot2::aes(
          label = Score_Lbl,
          hjust = ifelse(QWD_Plus >= 100, -0.18, 1.18)
        ),
        size = 2.9, color = "#222222"
      ) +
      ggplot2::coord_flip(ylim = c(min(70, floor(min(plot_df$QWD_Plus) - 8)),
                                   max(128, ceiling(max(plot_df$QWD_Plus) + 8)))) +
      ggplot2::labs(
        title    = sprintf("%d NFL Defenses by QWD+ (%s)", season, week_label),
        subtitle = "Quarter-Weighted Defense: how each defense has performed so far. 100 = average, higher is better.\nIn parentheses: spots higher (+) or lower (-) than its raw EPA rank.",
        caption  = "Formula: 50% Q1-Q3 EPA, 25% Q4/OT EPA, 25% Q4/OT WPA per game\nDescribes the season so far. Not a prediction, not adjusted for schedule.\nQWD+ by beto-d | Data: nflverse",
        x        = NULL,
        y        = "QWD+ (100 = league average)"
      ) +
      ggplot2::theme_minimal(base_size = 11) +
      ggplot2::theme(
        plot.title         = ggplot2::element_text(face = "bold", size = 14),
        plot.subtitle      = ggplot2::element_text(size = 9.5, color = "#444444"),
        plot.caption       = ggplot2::element_text(size = 8, color = "#666666"),
        panel.grid.major.y = ggplot2::element_blank(),
        panel.grid.minor   = ggplot2::element_blank(),
        plot.background    = ggplot2::element_rect(fill = "white", color = NA)
      )

    ggplot2::ggsave(out_file, plot = p, width = 9.5, height = 10.5, dpi = 180)
  } else {
    grDevices::png(out_file, width = 1200, height = 1350, res = 150)
    graphics::par(mar = c(5, 6.5, 4.5, 3))
    x_lim <- c(min(72, floor(min(plot_df$QWD_Plus) - 6)),
               max(128, ceiling(max(plot_df$QWD_Plus) + 8)))
    y_pos <- seq_len(nrow(plot_df))
    graphics::plot(
      plot_df$QWD_Plus, y_pos,
      type = "n", xlim = x_lim, ylim = c(0.5, nrow(plot_df) + 0.5),
      yaxt = "n", xlab = "QWD+ Index (100 = League Average)", ylab = "",
      main = sprintf("%d NFL Defenses by QWD+ (%s)", season, week_label)
    )
    graphics::abline(v = 100, lty = 2, col = "#444444", lwd = 1.4)
    graphics::segments(100, y_pos, plot_df$QWD_Plus, y_pos, col = plot_df$Tier_Col, lwd = 3)
    graphics::points(plot_df$QWD_Plus, y_pos, pch = 19, col = plot_df$Tier_Col, cex = 1.2)
    graphics::axis(2, at = y_pos, labels = plot_df$Team_Lbl, las = 1, cex.axis = 0.85)
    pos_vec <- ifelse(plot_df$QWD_Plus >= 100, 4, 2)
    graphics::text(
      plot_df$QWD_Plus, y_pos,
      labels = plot_df$Score_Lbl,
      pos = pos_vec, cex = 0.72, col = "#222222"
    )
    graphics::mtext("50% Q1-Q3 EPA, 25% Q4/OT EPA, 25% Q4/OT WPA per game | QWD+ by beto-d | Data: nflverse", side = 3, line = 0.4, cex = 0.85)
    grDevices::dev.off()
  }
}

# ==============================================================================
# EXECUTION
# ==============================================================================
cat(sprintf("Loading %d NFL play-by-play data through Week %d...\n", SEASON, MAX_WEEK))
pbp <- load_pbp(SEASON) |>
  filter(season_type == "REG", week <= MAX_WEEK)
if (nrow(pbp) == 0) stop("No regular-season plays found for that season and week.", call. = FALSE)

# Label the run by the games that are really in the data
DATA_WEEK <- max(pbp$week)
if (DATA_WEEK < MAX_WEEK) {
  cat(sprintf("NOTE: no Week %d games in the data. Using Weeks 1-%d.\n", MAX_WEEK, DATA_WEEK))
}

sched <- tryCatch(
  load_schedules(SEASON) |> filter(game_type == "REG", week <= DATA_WEEK),
  error = function(e) NULL
)
if (!is.null(sched) && nrow(sched) == 0) sched <- NULL

last_wk_have  <- n_distinct(pbp$game_id[pbp$week == DATA_WEEK])
last_wk_total <- if (is.null(sched)) NA_integer_ else sum(sched$week == DATA_WEEK)
IS_PARTIAL    <- !is.na(last_wk_total) && last_wk_have < last_wk_total

WEEK_LABEL <- if (DATA_WEEK == 1) "Week 1" else sprintf("Weeks 1-%d", DATA_WEEK)
if (IS_PARTIAL) {
  WEEK_LABEL <- sprintf("%s, %d of %d Week %d games", WEEK_LABEL, last_wk_have, last_wk_total, DATA_WEEK)
  cat(sprintf("NOTE: Week %d is not complete (%d of %d games in the data).\n", DATA_WEEK, last_wk_have, last_wk_total))
}
FILE_TAG <- sprintf("%d_wk%d%s", SEASON, DATA_WEEK, if (IS_PARTIAL) "_partial" else "")

# Accept common team codes such as LAR, JAC or WSH
spot_in      <- SPOTLIGHT_TM
SPOTLIGHT_TM <- suppressWarnings(nflreadr::clean_team_abbrs(spot_in))
if (is.na(SPOTLIGHT_TM) || !SPOTLIGHT_TM %in% pbp$defteam) {
  cat(sprintf("NOTE: '%s' is not a team code in this data, so there is no spotlight. Use one of: %s\n",
              spot_in, paste(sort(unique(na.omit(pbp$defteam))), collapse = " ")))
  SPOTLIGHT_TM <- NA_character_
}

res <- compute_qwd_plus(pbp)
lb  <- res$leaderboard
no_grade <- sort(lb$defteam[is.na(lb$QWD_Plus)])
if (length(no_grade) > 0) {
  cat(sprintf("NOTE: no grade yet for %s (no close-game Q4/OT snaps so far).\n", paste(no_grade, collapse = ", ")))
}
if (max(lb$games) < 4) {
  cat(sprintf("NOTE: teams have played %d game(s) at most, so expect these grades to move a lot.\n", max(lb$games)))
}

# --- OUTPUT 1: 32-TEAM QWD+ LEADERBOARD ---------------------------------------
cat("\n==============================================================================\n")
cat(sprintf("OUTPUT 1: %d QWD+ LEADERBOARD (%s | 100 = average)\n", SEASON, WEEK_LABEL))
cat("How each defense has performed so far. Not a prediction, not schedule-adjusted.\n")
cat("==============================================================================\n")

lb_print <- lb |>
  transmute(
    Rk       = QWD_Rk,
    Team     = defteam,
    QWD_Plus = round(QWD_Plus, 1),
    Tier     = Tier,
    Raw_Rk   = RawEPA_Rk,
    Shift    = Shift,
    Z_Q1Q3   = round(Z_Q1Q3, 2),
    Z_Q4EPA  = round(Z_Q4_EPA, 2),
    Z_Q4WPA  = round(Z_Q4_WPA, 2),
    Q4_Diff  = round(q4_fade, 3),
    Top16_Rk = Top16_Rk,
    DefPts_g = round(def_pts_pg, 1),
    Q4Pts_g  = round(q4_pts_pg, 1),
    Notes    = Notes
  )

print(lb_print, n = 32, width = Inf)
cat("Shift: spots higher (+) or lower (-) than raw EPA rank. Q4_Diff: Q4/OT EPA minus Q1-Q3 EPA (+ = worse late).\n")
cat("Notes mark teams at least one standard deviation from the league average. Teams close in score are close in quality.\n")

# --- OUTPUT 2: CHECKS ---------------------------------------------------------
cat("\n==============================================================================\n")
cat("OUTPUT 2: DATA CHECKS & CONTEXT\n")
cat("==============================================================================\n")

# 2A. Data checks (each of these can fail)
cat("\n--- 2A. Data Checks ---\n")
status <- function(ok) if (is.na(ok)) "SKIPPED" else if (ok) "PASS" else "FAIL"

pbp_scores <- pbp |>
  group_by(game_id) |>
  summarise(h = max(home_score, na.rm = TRUE), a = max(away_score, na.rm = TRUE), .groups = "drop")

if (is.null(sched)) {
  n_missing <- NA_integer_
  n_bad     <- NA_integer_
} else {
  played    <- filter(sched, !is.na(home_score), !is.na(away_score))
  n_missing <- length(setdiff(played$game_id, pbp_scores$game_id))
  n_bad     <- inner_join(pbp_scores, played, by = "game_id") |>
    filter(h != home_score | a != away_score) |>
    nrow()
}

n_dup    <- sum(duplicated(pbp[, c("game_id", "play_id")]))
scrim    <- filter(pbp, !is.na(posteam), pass == 1 | rush == 1)
pct_miss <- 100 * mean(is.na(scrim$epa) | is.na(scrim$wp))

checks_tbl <- tibble(
  Check  = c(
    "All 32 teams present",
    "Every team has a grade",
    "No finished games missing",
    "Final scores match the schedule",
    "No duplicate plays",
    "Under 1% of plays missing EPA or WP"
  ),
  Value  = c(
    sprintf("%d teams, %d games", nrow(lb), res$meta$games_n),
    sprintf("%d without a grade", length(no_grade)),
    if (is.na(n_missing)) "schedule not available" else sprintf("%d missing", n_missing),
    if (is.na(n_bad)) "schedule not available" else sprintf("%d mismatched", n_bad),
    sprintf("%d duplicates", n_dup),
    sprintf("%.2f%% missing", pct_miss)
  ),
  Status = c(
    status(nrow(lb) == 32),
    status(length(no_grade) == 0),
    status(n_missing == 0),
    status(n_bad == 0),
    status(n_dup == 0),
    status(pct_miss < 1)
  )
)
print(checks_tbl, width = Inf)
cat(sprintf(
  "Plays graded: %d (including %d defensive penalties on plays that did not count).\n",
  res$meta$snaps_comp, res$meta$noplay_comp_n
))
cat(sprintf(
  "Leaving out Q4/OT snaps under 5%% or over 95%% win probability moves any team %d spot(s) at most.\n",
  max(abs(lb$Filter_Move), na.rm = TRUE)
))

# 2B. How the three parts relate, and how close QWD+ is to raw EPA
cat("\n--- 2B. How the Parts Relate ---\n")
graded <- filter(lb, !is.na(QWD_Plus))
graded |>
  select(Z_Q1Q3, Z_Q4_EPA, Z_Q4_WPA, QWD_Plus) |>
  cor() |>
  round(3) |>
  print()
cat(sprintf(
  "Rank match with raw EPA: %.3f (1 = same order)\n",
  cor(graded$QWD_Plus, -graded$raw_epa, method = "spearman")
))

# 2C. Match with same-season results. Clutch WPA is left out because Q4/OT WPA is
#     already part of the QWD+ formula, so QWD+ would be graded partly on itself.
cat("\n--- 2C. Match With This Season's Results (higher = closer match) ---\n")
match_row <- function(label, good) {
  tibble(
    Metric    = label,
    Total_Pts = cor(good, -graded$def_pts_pg),
    Q4_Pts    = cor(good, -graded$q4_pts_pg),
    H2_Pts    = cor(good, -graded$h2_pts_pg),
    Wins      = cor(good, graded$win_pct)
  )
}
bind_rows(
  match_row("QWD+", graded$QWD_Plus),
  match_row("Points per drive", -graded$raw_ppd),
  match_row("Raw EPA", -graded$raw_epa)
) |>
  mutate(
    Average = (Total_Pts + Q4_Pts + H2_Pts + Wins) / 4,
    across(where(is.numeric), ~ round(.x, 3))
  ) |>
  print(width = Inf)

# 2D. Where QWD+ and raw EPA disagree most
cat("\n--- 2D-1. Rank Lower in QWD+ Than in Raw EPA ---\n")
lb_print |>
  filter(Shift < 0) |>
  arrange(Shift) |>
  slice_head(n = 5) |>
  select(Rk, Team, QWD_Plus, Tier, Raw_Rk, Shift, Q4_Diff, Q4Pts_g, Notes) |>
  print(width = Inf)

cat("\n--- 2D-2. Rank Higher in QWD+ Than in Raw EPA ---\n")
lb_print |>
  filter(Shift > 0) |>
  arrange(desc(Shift)) |>
  slice_head(n = 5) |>
  select(Rk, Team, QWD_Plus, Tier, Raw_Rk, Shift, Q4_Diff, Q4Pts_g, Notes) |>
  print(width = Inf)

cat("\n--- 2D-3. Biggest Drop-Off Against Top-16 QBs (at least 3 games) ---\n")
lb |>
  filter(top16_games >= 3, !is.na(qb_gap)) |>
  arrange(desc(qb_gap)) |>
  slice_head(n = 5) |>
  transmute(
    Team     = defteam,
    QWD_Rk   = QWD_Rk,
    Top16_Rk = Top16_Rk,
    Top16_G  = top16_games,
    vs_Top16 = round(top16_qb_epa, 3),
    vs_Rest  = round(bot16_qb_epa, 3),
    QB_Gap   = round(qb_gap, 3)
  ) |>
  print(width = Inf)

# --- OUTPUT 3: SPOTLIGHT TEAM QUARTER-BY-QUARTER DIAGNOSTIC -------------------
if (!is.na(SPOTLIGHT_TM) && SPOTLIGHT_TM %in% lb$defteam) {
  cat("\n==============================================================================\n")
  cat(sprintf("OUTPUT 3: SPOTLIGHT - %d %s (%s)\n", SEASON, SPOTLIGHT_TM, WEEK_LABEL))
  cat("==============================================================================\n")

  spot <- filter(lb, defteam == SPOTLIGHT_TM)
  if (is.na(spot$QWD_Plus)) {
    cat(sprintf("%s does not have a grade yet.\n\n", SPOTLIGHT_TM))
  } else {
    cat(sprintf(
      "%s: %.1f QWD+ (%s), %s of %d. Raw EPA rank: %s.\n\n",
      SPOTLIGHT_TM, spot$QWD_Plus, spot$Tier, ordinal(spot$QWD_Rk), nrow(graded), ordinal(spot$RawEPA_Rk)
    ))
  }

  qtr_snaps <- res$def_snaps |>
    group_by(defteam, qtr_bucket) |>
    summarise(
      plays     = n(),
      comp_epa  = mean(epa[comp_play], na.rm = TRUE),
      comp_wpa  = sum(def_wpa[comp_play], na.rm = TRUE),
      sacks     = sum(!is.na(sack) & sack == 1, na.rm = TRUE),
      pass_att  = sum(!is.na(pass_attempt) & pass_attempt == 1 & (is.na(sack) | sack == 0), na.rm = TRUE),
      takeaways = sum((!is.na(interception) & interception == 1) |
                        (!is.na(fumble_lost) & fumble_lost == 1), na.rm = TRUE),
      pen_epa   = sum(if_else(is_any_def_pen, epa, 0), na.rm = TRUE),
      .groups   = "drop"
    )

  qtr_pts <- res$all_drv |>
    group_by(defteam, qtr_bucket) |>
    summarise(def_pts = sum(pts_allowed, na.rm = TRUE), .groups = "drop")

  qtr_ranks <- qtr_snaps |>
    left_join(qtr_pts, by = c("defteam", "qtr_bucket")) |>
    mutate(
      def_pts  = coalesce(def_pts, 0),
      sack_pct = 100 * sacks / pmax(pass_att + sacks, 1)
    ) |>
    group_by(qtr_bucket) |>
    mutate(
      EPA_Rk = min_rank(comp_epa),
      WPA_Rk = min_rank(desc(comp_wpa)),
      Pts_Rk = min_rank(def_pts)
    ) |>
    ungroup()

  spot_tbl <- qtr_ranks |>
    filter(defteam == SPOTLIGHT_TM) |>
    mutate(qtr_bucket = factor(qtr_bucket, levels = c("Q1", "Q2", "Q3", "Q4_OT"))) |>
    arrange(qtr_bucket) |>
    transmute(
      Qtr      = qtr_bucket,
      Plays    = plays,
      CompEPA  = round(comp_epa, 3),
      EPA_Rk   = EPA_Rk,
      CompWPA  = round(comp_wpa, 2),
      WPA_Rk   = WPA_Rk,
      DefPts   = def_pts,
      Pts_Rk   = Pts_Rk,
      SackPct  = paste0(round(sack_pct, 1), "%"),
      TO       = takeaways,
      PenEPA   = round(pen_epa, 1)
    )

  print(spot_tbl, width = Inf)
}

# --- EXPORTS ------------------------------------------------------------------
if (EXPORT_CSV) {
  csv_name <- sprintf("qwd_plus_%s.csv", FILE_TAG)
  write.csv(lb_print, csv_name, row.names = FALSE)
  cat(sprintf("\nSaved leaderboard CSV: %s\n", csv_name))
}

if (EXPORT_CHART) {
  png_name <- sprintf("qwd_plus_chart_%s.png", FILE_TAG)
  save_qwd_chart(lb, SEASON, WEEK_LABEL, png_name)
  cat(sprintf("Saved chart: %s\n", png_name))
}

# ==============================================================================
# QWO+ (offense) AND QWT+ (team)
# ==============================================================================
compute_qwo_plus <- function(pbp_sub) {
  off_snaps <- pbp_sub |>
    filter(!is.na(defteam), !is.na(posteam), !is.na(qtr), !is.na(epa), !is.na(wp)) |>
    mutate(
      is_scrim = ((!is.na(pass) & pass == 1) | (!is.na(rush) & rush == 1)) &
        (is.na(qb_kneel) | qb_kneel == 0) &
        (is.na(qb_spike) | qb_spike == 0),
      is_off_noplay_pen = (!is.na(play_type) & play_type == "no_play" &
                             !is.na(penalty) & penalty == 1 &
                             !is.na(penalty_team) & penalty_team == posteam),
      comp_play = wp >= 0.05 & wp <= 0.95
    ) |>
    filter(is_scrim | is_off_noplay_pen)

  off_snaps |>
    group_by(Team = posteam) |>
    summarise(
      off_raw     = mean(epa[comp_play & is_scrim], na.rm = TRUE),
      off_q1q3    = mean(epa[comp_play & qtr <= 3], na.rm = TRUE),
      off_q4      = mean(epa[comp_play & qtr >= 4], na.rm = TRUE),
      off_q4_wpa  = sum(wpa[comp_play & qtr >= 4], na.rm = TRUE) / n_distinct(game_id),
      .groups     = "drop"
    ) |>
    mutate(
      QWO_Plus = to_plus_index(0.50 * std_z(off_q1q3) + 0.25 * std_z(off_q4) + 0.25 * std_z(off_q4_wpa))
    )
}

team_tbl <- compute_qwo_plus(pbp) |>
  inner_join(transmute(lb, Team = defteam, QWD_Plus = QWD_Plus), by = "Team") |>
  mutate(
    QWT_Plus = to_plus_index(QWO_Plus + QWD_Plus),
    QWT_Rk   = min_rank(desc(QWT_Plus)),
    QWO_Rk   = min_rank(desc(QWO_Plus)),
    QWD_Rk   = min_rank(desc(QWD_Plus))
  ) |>
  arrange(QWT_Rk)

team_print <- team_tbl |>
  transmute(
    Team, QWT_Plus = round(QWT_Plus, 1), QWT_Rk,
    QWO_Plus = round(QWO_Plus, 1), QWO_Rk,
    QWD_Plus = round(QWD_Plus, 1), QWD_Rk
  )

cat("\n==============================================================================\n")
cat(sprintf("OUTPUT 4: %d OFFENSE AND TEAM - QWO+ AND QWT+ (%s | 100 = average)\n", SEASON, WEEK_LABEL))
cat("==============================================================================\n")
print(team_print, n = 32, width = Inf)
cat("QWT+ combines offense and defense. It does not include special teams.\n")

save_team_chart <- function(tbl, season, week_label, spotlight, out_file) {
  if (!requireNamespace("ggplot2", quietly = TRUE)) {
    cat("NOTE: install ggplot2 to get the offense and defense chart.\n")
    return(invisible(FALSE))
  }
  d <- tbl |>
    filter(!is.na(QWO_Plus), !is.na(QWD_Plus)) |>
    mutate(
      is_spot = !is.na(spotlight) & Team == spotlight,
      col = case_when(
        is_spot                           ~ "#4B2A86",
        QWO_Plus >= 100 & QWD_Plus >= 100 ~ "#1B6B52",
        QWO_Plus <  100 & QWD_Plus <  100 ~ "#B83A3A",
        TRUE                              ~ "#66707C"
      )
    )
  span <- max(27, ceiling(max(abs(c(d$QWO_Plus, d$QWD_Plus) - 100)) + 3))
  lo <- 100 - span
  hi <- 100 + span
  boxes <- tibble(
    x0 = c(100, lo, 100, lo), x1 = c(hi, 100, hi, 100),
    y0 = c(100, lo, lo, 100), y1 = c(hi, 100, 100, hi),
    f  = c("#E6F1EC", "#F8E9E7", "#F4F5F7", "#F4F5F7")
  )
  corners <- tibble(
    x = c(hi - 0.6, lo + 0.6, hi - 0.6, lo + 0.6), y = c(hi - 0.8, hi - 0.8, lo + 0.8, lo + 0.8),
    t = c("Above average at both", "Better on defense", "Better on offense", "Below average at both"),
    h = c(1, 0, 1, 0), v = c(1, 1, 0, 0)
  )
  lab <- ggplot2::aes(QWO_Plus, QWD_Plus, label = Team, color = I(ifelse(is_spot, "#4B2A86", "#222222")),
                      fontface = ifelse(is_spot, "bold", "plain"))

  p <- ggplot2::ggplot() +
    ggplot2::geom_rect(data = boxes, ggplot2::aes(xmin = x0, xmax = x1, ymin = y0, ymax = y1, fill = I(f))) +
    ggplot2::geom_vline(xintercept = 100, linetype = "dashed", color = "#444444", linewidth = 0.4) +
    ggplot2::geom_hline(yintercept = 100, linetype = "dashed", color = "#444444", linewidth = 0.4) +
    ggplot2::geom_text(data = corners, ggplot2::aes(x, y, label = t, hjust = h, vjust = v),
                       fontface = "italic", color = "#555555", size = 4.2) +
    ggplot2::geom_point(data = d, ggplot2::aes(QWO_Plus, QWD_Plus, color = I(col), size = I(ifelse(is_spot, 4, 2.8)))) +
    (if (requireNamespace("ggrepel", quietly = TRUE)) {
      ggrepel::geom_text_repel(data = d, lab, size = 3.6, seed = 1, box.padding = 0.28,
                               point.padding = 0.15, min.segment.length = 0.6, max.overlaps = Inf)
    } else {
      ggplot2::geom_text(data = d, lab, size = 3.6, vjust = -0.9)
    }) +
    ggplot2::coord_fixed(xlim = c(lo, hi), ylim = c(lo, hi), expand = FALSE) +
    ggplot2::labs(
      title    = sprintf("%d NFL teams by QWO+ and QWD+ (%s)", season, week_label),
      subtitle = "How each offense and defense has performed so far. The 4th quarter and OT count for half.",
      x        = "QWO+ (100 = average, better offense to the right)",
      y        = "QWD+ (100 = average, better defense at the top)",
      caption  = "Formula: 50% Q1-Q3 EPA, 25% Q4/OT EPA, 25% Q4/OT WPA per game\nDescribes the season so far. Not a prediction, not adjusted for schedule.\nQWO+ and QWD+ by beto-d | Data: nflverse"
    ) +
    ggplot2::theme_minimal(base_size = 11) +
    ggplot2::theme(
      plot.title      = ggplot2::element_text(face = "bold", size = 15),
      plot.subtitle   = ggplot2::element_text(size = 10.5, color = "#444444"),
      plot.caption    = ggplot2::element_text(size = 8, color = "#666666"),
      panel.grid      = ggplot2::element_blank(),
      plot.background = ggplot2::element_rect(fill = "white", color = NA)
    )
  ggplot2::ggsave(out_file, plot = p, width = 9, height = 9.8, dpi = 180)
  invisible(TRUE)
}

if (EXPORT_CSV) {
  team_csv <- sprintf("qwt_plus_%s.csv", FILE_TAG)
  write.csv(team_print, team_csv, row.names = FALSE)
  cat(sprintf("\nSaved team CSV: %s\n", team_csv))
}
if (EXPORT_CHART) {
  team_png <- sprintf("qwt_plus_chart_%s.png", FILE_TAG)
  if (isTRUE(save_team_chart(team_tbl, SEASON, WEEK_LABEL, SPOTLIGHT_TM, team_png))) {
    cat(sprintf("Saved team chart: %s\n", team_png))
  }
}
