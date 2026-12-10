# Rating data processing: participant, block and trial exclusions.
#
# This is a public copy of the script that cleans the rating data, so the rules
# can be read exactly. The files it reads (formatted/*_demos.csv,
# *_ratings.csv, *_block_rts.csv and the JATOS downloads in zips/) hold
# participant identifiers and are not public. See sample_ratings.csv for the
# layout of the cleaned ratings.

library(rio)
library(dplyr)
library(tidyr)
options(scipen = 9999)

# Study file and folder names are <lang>_<task>_..., and <lang> can itself
# contain "_" (br_pt, zh_hk).
language_code_pattern <- "(br_pt|zh_hk|[^_]+)"

file_language <- function(x) {
  sub(paste0("^", language_code_pattern, "(_.*)?$"), "\\1", x)
}

file_task <- function(x) {
  sub(paste0("^", language_code_pattern, "_([^_]+)_.*$"), "\\2", x)
}

# ── Load formatted data ───────────────────────────────────────────────────────

demo_files <- list.files("formatted", pattern = "_demos\\.csv$", full.names = TRUE)
demo_files <- demo_files[!grepl("clean_", basename(demo_files))]

df.demos <- bind_rows(lapply(demo_files, function(f) {
  d <- import(f)
  d$tc              <- as.character(d$tc)
  d$labID           <- as.character(d$labID)
  d$completion_code <- as.character(d$completion_code)
  d
})) |>
  mutate(
    study_result_id = stringr::str_extract(file, "(?<=study_result_)\\d+"),
    ratings         = coalesce(ratings, ages),
    file            = sub("^[^/]*/([^/]+)/.*$", "\\1", file)
  ) |>
  select(-any_of("ages"))

# Date each session started (UTC), from the metadata.json in each JATOS download
session_dates <- bind_rows(
  tibble(study_result_id = character(), session_date = as.Date(character())),
  lapply(list.files("zips", "\\.zip$", full.names = TRUE), function(z) {
    meta <- tryCatch({
      con <- unz(z, "metadata.json")
      on.exit(close(con))
      jsonlite::fromJSON(readLines(con, warn = FALSE), simplifyVector = FALSE)
    }, error = function(e) NULL, warning = function(w) NULL)
    bind_rows(lapply(meta$data, function(study) {
      bind_rows(lapply(study$studyResults, function(r) {
        if (is.null(r$startDate)) return(NULL)
        tibble(study_result_id = as.character(r$id),
               session_date = as.Date(as.POSIXct(r$startDate / 1000, tz = "UTC")))
      }))
    }))
  })
) |>
  distinct(study_result_id, .keep_all = TRUE)

df.demos <- left_join(df.demos, session_dates, by = "study_result_id")
message("  Sessions with no start date: ", sum(is.na(df.demos$session_date)))

ratings_files <- list.files("formatted", pattern = "_ratings\\.csv$", full.names = TRUE)
ratings_files <- ratings_files[!grepl("clean_", basename(ratings_files))]

df.ratings <- bind_rows(lapply(ratings_files, import)) |>
  mutate(file = sub("^[^/]*/([^/]+)/.*$", "\\1", file))

# ── Remove test/empty data ────────────────────────────────────────────────────

# Fuzzy "test" match on ID fields: the leading letters (before any digit or
# separator) within edit distance 1 of "test" (or a transposition / "test..."
# prefix), so TEST123, Test, tset, tesst, testing match but random platform IDs
# do not.
is_test_id <- function(x) {
  lead <- sub("[^A-Za-z].*$", "", as.character(x))
  lead <- tolower(lead)
  anagram <- vapply(strsplit(lead, ""), \(ch) paste(sort(ch), collapse = ""), "") == "estt"
  !is.na(x) & nchar(lead) >= 3 &
    (adist(lead, "test")[, 1] <= 1 | anagram | startsWith(lead, "test"))
}

df.demos <- df.demos |>
  filter(
    !is.na(ratings),
    !(is_test_id(bpid) | is_test_id(labID) | is_test_id(tg) |
        is_test_id(assignment_id) | is_test_id(battempt)),
    assignment_id != "test"  | is.na(assignment_id),
    assignment_id != "1234"  | is.na(assignment_id),
    battempt      != "test"  | is.na(battempt),
    bnum          != "1234"  | is.na(bnum),
    as.character(completion_code) != "1234" | is.na(completion_code)
  )

df.ratings <- df.ratings |>
  filter(participant_uuid %in% df.demos$participant_uuid)

# ── Compute participant-level stats ───────────────────────────────────────────

# Unified score column (AOA uses `age`, concrete/arousal use `rating`)
df.ratings <- df.ratings |>
  mutate(score = coalesce(
    suppressWarnings(as.numeric(rating)),
    suppressWarnings(as.numeric(age))
  )) |>
  select(-any_of(c("rating", "age")))

df.demos <- df.demos |>
  mutate(
    language      = file_language(file),
    task          = file_task(file),
    time_total_ms = suppressWarnings(as.numeric(total_time_ms)),
    ms_per_trial  = time_total_ms / n_trials,
    unknown_rate  = suppressWarnings(as.numeric(unknowns)) / n_trials
  )

# Per-participant rating stats
rating_stats <- df.ratings |>
  filter(!is.na(participant_uuid)) |>
  group_by(participant_uuid) |>
  summarize(
    rating_sd      = sd(score, na.rm = TRUE),
    rating_mean    = mean(score, na.rm = TRUE),
    n_distinct_val = n_distinct(score[!is.na(score)]),
    single_val     = if (n_distinct(score[!is.na(score)]) == 1) first(score[!is.na(score)]) else NA_real_,
    prop_extreme   = mean(score %in% c(1, 9), na.rm = TRUE),
    .groups = "drop"
  )

# Max single-rating frequency per participant
rating_freq_max <- df.ratings |>
  filter(!is.na(participant_uuid), !is.na(score)) |>
  count(participant_uuid, score, name = "n") |>
  group_by(participant_uuid) |>
  mutate(freq_pct = n / sum(n)) |>
  summarize(max_rating_pct = max(freq_pct, na.rm = TRUE), .groups = "drop")

# Longest run of identical consecutive answers, in each participant's actual
# presentation order. Item order is independently randomized per participant,
# so a long unbroken run is a much more specific straightlining signal than
# overall answer frequency: it isn't confounded by tasks (e.g. concreteness)
# where the true answer distribution is itself heavily skewed toward one
# value, since genuine variation in item content still breaks up runs even
# when the overall rate of any one value is high.
max_run <- function(x) {
  if (!length(x)) return(NA_integer_)
  max(rle(x)$lengths)
}

run_length_stats <- df.ratings |>
  filter(!is.na(participant_uuid), !is.na(score), !is.na(item_order)) |>
  arrange(participant_uuid, item_order) |>
  group_by(participant_uuid) |>
  summarize(max_run = max_run(score), .groups = "drop")

df.demos <- df.demos |>
  left_join(rating_stats, by = "participant_uuid") |>
  left_join(rating_freq_max, by = "participant_uuid") |>
  left_join(run_length_stats, by = "participant_uuid")

excl_start <- df.demos |> count(language, task, name = "n_start")
excl_start_list <- df.demos |> count(language, task, file, name = "n_start")

# ── Exclusion 1: minimum trials ───────────────────────────────────────────────

keep_minimum_responses <- function(demos) {
  # The six task files from the extra study retain the same JATOS result ID.
  extra <- grepl("_list_extra$", demos$file) & !is.na(demos$study_result_id)
  extra_sessions <- demos[extra, ] |>
    group_by(language, study_result_id, task) |>
    summarize(task_responses = max(c(0, n_trials), na.rm = TRUE), .groups = "drop") |>
    group_by(language, study_result_id) |>
    summarize(session_responses = sum(task_responses), .groups = "drop")

  demos |>
    mutate(extra_session = extra) |>
    left_join(extra_sessions, by = c("language", "study_result_id")) |>
    filter(if_else(extra_session, session_responses, n_trials) >= 40) |>
    select(-extra_session, -session_responses)
}

df.demos.exclude <- keep_minimum_responses(df.demos)

# Straightlining rule, the same for every task and language: a participant who
# gave one identical numeric answer to every item, with no unknown responses (a single distinct value
# across the whole study). Used by Exclusion 3 further down.
#
# Replaced the earlier per-task "longest run of identical answers >= cutoff"
# rules (aoa 30, arousal 40, concrete 150, valence/image 100) on 2026-10-08.
# Run-length cutoffs depend on each task's answer distribution and will differ
# by language, and tasks with heavily skewed answers (familiar: 76% of answers
# are 9; image and concrete also pile up on 9) can't separate long honest runs
# from straightlining. Checked on the uk data (~300-380 participants per task):
# everyone with one identical answer throughout had r ~ 0 against leave-one-out
# item means (none >= .30), while the longer-run cutoffs also caught
# near-constant raters and, for familiar, many honest ones. Also checked
# "identical within every block (e.g. all 1s, then all 9s)": it never flagged
# anyone the whole-study rule didn't, so it isn't used.
#
# Exception (2026-11-03), familiar only: an all-9 participant is not flagged.
# 76% of familiar answers are 9 and most kept participants give >= 95% nines,
# so 9 to every word is the end of an honest tail, not a pattern of its own:
# of 72 familiar participants flagged, 71 were all-9, and they were no faster
# than kept participants (median 2.4 s/item vs 2.4). Rushing is still caught
# by the block-RT exclusion, which applies to them as to everyone. Any other
# constant answer in familiar, and all-9 in other tasks, is still flagged.
is_straightlining <- function(n_distinct_val, task, single_val, unknown_rate) {
  flagged <- !is.na(n_distinct_val) & n_distinct_val == 1 &
    !is.na(unknown_rate) & unknown_rate == 0
  flagged & !(task == "familiar" & !is.na(single_val) & single_val == 9)
}

excl_after_trials <- df.demos.exclude |> count(language, task, name = "n_after_trials")
excl_after_trials_list <- df.demos.exclude |> count(language, task, file, name = "n_after_trials")

normalize_block_rt_df <- function(df) {
  if (!nrow(df)) {
    return(tibble(
      file = character(), participant_uuid = character(),
      task = character(), block_id = integer(), block_rt = double()
    ))
  }
  df |>
    transmute(
      file             = as.character(file),
      participant_uuid = as.character(participant_uuid),
      task             = as.character(task),
      block_id         = as.integer(block_id),
      block_rt         = as.numeric(block_rt)
    )
}

# ── Exclusion 1b: under 18 or no birth year ────────────────────────────────────────────────────
# Age is the year the session started minus the reported birth year, as in
# priming. As in SPAML, anyone who did not give a birth year is also removed.
# A session with no date is dated today.

age_years <- coalesce(
  as.integer(format(df.demos.exclude$session_date, "%Y")),
  as.integer(format(Sys.Date(), "%Y"))
) - suppressWarnings(as.numeric(df.demos.exclude$birth_year))
df.demos.exclude <- df.demos.exclude[coalesce(age_years >= 18, FALSE), ]

excl_after_age <- df.demos.exclude |> count(language, task, name = "n_after_age")
excl_after_age_list <- df.demos.exclude |> count(language, task, file, name = "n_after_age")

# ── Exclusion 2: unknown rate > 50% ──────────────────────────────────────────

df.demos.exclude <- df.demos.exclude |>
  filter(unknown_rate <= .50)

excl_after_unknown <- df.demos.exclude |> count(language, task, name = "n_after_unknown")
excl_after_unknown_list <- df.demos.exclude |> count(language, task, file, name = "n_after_unknown")

# ── Exclusion 3: straightlining (identical answer to every item) ─────────────
# Same rule for every task except the familiar all-9 exception; see
# is_straightlining near Exclusion 1.

df.demos.exclude <- df.demos.exclude |>
  mutate(
    exclude_straightline = is_straightlining(n_distinct_val, task, single_val, unknown_rate)
  )

# ── Apply participant exclusions ──────────────────────────────────────────────

excl_straight_removed <- df.demos.exclude |>
  filter(exclude_straightline) |>
  count(language, task, name = "n_removed_straight")
excl_straight_removed_list <- df.demos.exclude |>
  filter(exclude_straightline) |>
  count(language, task, file, name = "n_removed_straight")

df.demos.exclude <- df.demos.exclude |>
  filter(!exclude_straightline)

df.ratings.exclude <- df.ratings |>
  filter(participant_uuid %in% df.demos.exclude$participant_uuid)

excl_ratings_start <- df.ratings.exclude |>
  mutate(
    language = file_language(file),
    task     = file_task(file)
  ) |>
  count(language, task, name = "n_ratings_start")
excl_ratings_start_list <- df.ratings.exclude |>
  mutate(
    language = file_language(file),
    task     = file_task(file)
  ) |>
  count(language, task, file, name = "n_ratings_start")

# ── Trial-level exclusions: block RT outliers ─────────────────────────────────
# Drop individual rating blocks where block RT < median - 2*MAD (per task).

block_files <- list.files(path = "formatted", pattern = "_block_rts.csv$", full.names = TRUE)

block_rt_rows <- if (length(block_files) > 0) {
  bind_rows(lapply(block_files, function(f) normalize_block_rt_df(import(f)))) |>
    filter(!is.na(participant_uuid), !is.na(task), !is.na(block_id), !is.na(block_rt)) |>
    # Block 1 has instructions + ratings sub-pages; keep only the ratings page (max RT)
    group_by(file, participant_uuid, task, block_id) |>
    summarize(block_rt = max(block_rt), .groups = "drop") |>
    # Keep most recent comp-result per participant×block
    mutate(comp_num = as.integer(stringr::str_extract(file, "(?<=comp-result_)\\d+"))) |>
    group_by(participant_uuid, task, block_id) |>
    slice_max(comp_num, n = 1, with_ties = FALSE) |>
    ungroup() |>
    select(-comp_num) |>
    filter(participant_uuid %in% df.demos.exclude$participant_uuid)
} else {
  tibble()
}

if (nrow(block_rt_rows) > 0) {
  block_rt_rows <- block_rt_rows |>
    mutate(
      language = file_language(sub("^[^/]*/([^/]+)/.*$", "\\1", file))
    )

  block_ref_stats <- block_rt_rows |>
    group_by(language, task) |>
    summarize(
      ref_median = median(block_rt, na.rm = TRUE),
      ref_mad    = mad(block_rt, constant = 1, na.rm = TRUE),
      .groups = "drop"
    ) |>
    mutate(rt_cutoff = ref_median - 2 * ref_mad)

  participant_block_flags <- block_rt_rows |>
    left_join(block_ref_stats, by = c("language", "task")) |>
    mutate(exclude_block = block_rt < rt_cutoff)

  df.ratings.exclude <- df.ratings.exclude |>
    left_join(
      participant_block_flags |> distinct(participant_uuid, block_id, exclude_block),
      by = c("participant_uuid", "block_id")
    ) |>
    filter(is.na(exclude_block) | !exclude_block) |>
    select(-exclude_block)
}

# ── Build exclusion summary ───────────────────────────────────────────────────

excl_retained <- df.demos.exclude |> count(language, task, name = "n_retained")
excl_retained_list <- df.demos.exclude |> count(language, task, file, name = "n_retained")

excl_ratings_retained <- df.ratings.exclude |>
  mutate(
    language = file_language(file),
    task     = file_task(file)
  ) |>
  count(language, task, name = "n_ratings_retained")
excl_ratings_retained_list <- df.ratings.exclude |>
  mutate(
    language = file_language(file),
    task     = file_task(file)
  ) |>
  count(language, task, file, name = "n_ratings_retained")

exclusion_summary <- excl_start |>
  left_join(excl_after_trials,     by = c("language", "task")) |>
  left_join(excl_after_age,        by = c("language", "task")) |>
  left_join(excl_after_unknown,    by = c("language", "task")) |>
  left_join(excl_straight_removed, by = c("language", "task")) |>
  left_join(excl_retained,         by = c("language", "task")) |>
  left_join(excl_ratings_start,    by = c("language", "task")) |>
  left_join(excl_ratings_retained, by = c("language", "task")) |>
  replace_na(list(
    n_after_trials = 0L, n_after_age = 0L, n_after_unknown = 0L,
    n_removed_straight = 0L,
    n_retained = 0L, n_ratings_start = 0L, n_ratings_retained = 0L
  )) |>
  mutate(
    n_removed_min_trials   = n_start - n_after_trials,
    n_removed_under_18     = n_after_trials - n_after_age,
    n_removed_unknown_rate = n_after_age - n_after_unknown,
    n_removed_block_rt     = n_ratings_start - n_ratings_retained
  ) |>
  select(
    language, task,
    n_start,
    n_removed_min_trials,
    n_removed_under_18,
    n_removed_unknown_rate,
    n_removed_straightline = n_removed_straight,
    n_retained,
    n_ratings_start,
    n_removed_block_rt,
    n_ratings_retained
  )

# Same funnel broken out per list (file) instead of pooled by task, so
# individual lists (e.g. a freshly-retranslated list vs older ones) can be
# compared directly on the Shiny app's Data Quality page.
exclusion_summary_by_list <- excl_start_list |>
  left_join(excl_after_trials_list,     by = c("language", "task", "file")) |>
  left_join(excl_after_age_list,        by = c("language", "task", "file")) |>
  left_join(excl_after_unknown_list,    by = c("language", "task", "file")) |>
  left_join(excl_straight_removed_list, by = c("language", "task", "file")) |>
  left_join(excl_retained_list,         by = c("language", "task", "file")) |>
  left_join(excl_ratings_start_list,    by = c("language", "task", "file")) |>
  left_join(excl_ratings_retained_list, by = c("language", "task", "file")) |>
  replace_na(list(
    n_after_trials = 0L, n_after_age = 0L, n_after_unknown = 0L,
    n_removed_straight = 0L,
    n_retained = 0L, n_ratings_start = 0L, n_ratings_retained = 0L
  )) |>
  mutate(
    n_removed_min_trials   = n_start - n_after_trials,
    n_removed_under_18     = n_after_trials - n_after_age,
    n_removed_unknown_rate = n_after_age - n_after_unknown,
    n_removed_block_rt     = n_ratings_start - n_ratings_retained
  ) |>
  select(
    language, task, file,
    n_start,
    n_removed_min_trials,
    n_removed_under_18,
    n_removed_unknown_rate,
    n_removed_straightline = n_removed_straight,
    n_retained,
    n_ratings_start,
    n_removed_block_rt,
    n_ratings_retained
  )

# ── Write cleaned outputs ─────────────────────────────────────────────────────

write.csv(exclusion_summary,  "formatted/exclusion_summary.csv", row.names = FALSE)
write.csv(exclusion_summary_by_list, "formatted/exclusion_summary_by_list.csv", row.names = FALSE)
write.csv(df.demos.exclude,   "formatted/clean_demos.csv",       row.names = FALSE)
write.csv(df.ratings.exclude, "formatted/clean_ratings.csv",     row.names = FALSE)

message("Preprocessing complete.")
message("  Participants: ", nrow(df.demos.exclude))
message("  Ratings:      ", nrow(df.ratings.exclude))
message("  Files written: formatted/clean_demos.csv, formatted/clean_ratings.csv")
