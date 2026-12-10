# Builds the example participant and trial files from the private data.
# Run from ML-One-Network/, then run 06-Data/make_examples.R.
#
# Only the columns written below leave the private data: platform IDs, completion
# codes, user-agent strings and free-text answers are never copied, and the
# participant ID is hashed with a random salt that is not saved.
library(dplyr)
library(readr)

private <- "../spaml2-private/formatted"
set.seed(20261210)

salt <- paste(openssl::rand_bytes(32), collapse = "")
hash_id <- function(x) substr(as.character(openssl::sha256(paste0(salt, x))), 1, 12)

# Answers are stored in the language of the task
recode_gender <- function(x) case_when(
  grepl("^Жінка|^female", x, ignore.case = TRUE) ~ "female",
  grepl("^Чоловік|^male", x, ignore.case = TRUE) ~ "male",
  grepl("не хочу|prefer", x, ignore.case = TRUE) ~ "prefer not to say",
  !is.na(x) ~ "other"
)
recode_education <- function(x) case_when(
  grepl("нижче|Менше|less than", x, ignore.case = TRUE) ~ "less than high school",
  grepl("середньої школи|high school", x, ignore.case = TRUE) ~ "high school",
  grepl("доцента|associate|two-year", x, ignore.case = TRUE) ~ "associate",
  grepl("^college$", x, ignore.case = TRUE) ~ "college",
  grepl("Бакалавр|bachelor|four-year", x, ignore.case = TRUE) ~ "bachelor",
  grepl("магістр|master", x, ignore.case = TRUE) ~ "master",
  grepl("Доктор|doctor", x, ignore.case = TRUE) ~ "doctorate"
)
recode_hand <- function(x) case_when(
  grepl("^Прав|right", x, ignore.case = TRUE) ~ "right",
  grepl("^Лів|left", x, ignore.case = TRUE) ~ "left"
)
recode_language <- function(x) {
  x <- tolower(trimws(x))
  case_when(grepl("^укр|^україн|ukr", x) ~ "Ukrainian",
            grepl("^рус|^рос|russ", x) ~ "Russian",
            !is.na(x) ~ "other")
}

# Ratings ---------------------------------------------------------------------
ratings <- read_csv(file.path(private, "clean_ratings.csv"), show_col_types = FALSE) |>
  filter(grepl("^uk_", file)) |>
  mutate(task = sub("^uk_([a-z]+)_.*$", "\\1", file))
demos <- read_csv(file.path(private, "clean_demos.csv"), show_col_types = FALSE,
                  col_types = cols(.default = col_character())) |>
  filter(language == "uk")

# 50 words with at least 35 ratings in all six tasks
words <- ratings |>
  count(word, task) |>
  filter(n >= 35) |>
  count(word) |>
  filter(n == 6) |>
  pull(word) |>
  sort() |>
  sample(50)

ratings_trials <- ratings |>
  filter(word %in% words) |>
  transmute(language = "uk", task, word, participant_id = hash_id(participant_uuid),
            rating = score,
            # older pilot rows have no flag where a rating was given
            unknown = coalesce(unknown, as.numeric(is.na(score))),
            page = block_id, item_order) |>
  arrange(task, word, participant_id)

ratings_participants <- demos |>
  transmute(
    language, task, participant_id = hash_id(participant_uuid),
    lab = labID,
    source = case_when(!is.na(battempt) | !is.na(bnum) ~ "BeSample"),
    session_date,
    gender = recode_gender(gender),
    age = as.integer(substr(session_date, 1, 4)) - as.integer(birth_year),
    education = recode_education(education),
    native_language = recode_language(native_language),
    handedness = recode_hand(handedness),
    minutes = round(as.numeric(total_time_ms) / 60000, 1),
    n_trials = as.integer(n_trials),
    n_unknown = as.integer(unknowns),
    kept = 1L
  ) |>
  semi_join(ratings_trials, by = c("participant_id", "task")) |>
  distinct(participant_id, task, .keep_all = TRUE) |>
  # 100 of them: enough to show the layout
  slice_sample(n = 100) |>
  arrange(task, participant_id)

# Priming ---------------------------------------------------------------------
# From the latest local backup of the Ukrainian priming database, with the
# pipeline's own rules, one session at a time.
pipeline <- new.env()
here <- setwd("../spaml2-private")
sys.source("pipeline/functions_priming.R", pipeline)
sys.source("pipeline/priming_cache.R", pipeline)
word_pairs <- read_csv("R/wordLists/uk_trials_final.csv", show_col_types = FALSE) |>
  rename(cue = uk_cue, target = uk_target)
backup <- max(list.files("backups/priming", "^uk_data_.*sqlite$", full.names = TRUE))
con <- DBI::dbConnect(RSQLite::SQLite(), backup, flags = RSQLite::SQLITE_RO)
idx <- pipeline$labjs_row_index(con)
id_len <- pipeline$labjs_id_length(idx$session, idx$observation)

first <- function(d, column) {
  value <- d[[column]][!is.na(d[[column]])]
  if (length(value)) as.character(value[1]) else NA_character_
}
system_info <- function(ua) tibble(
  browser = case_when(grepl("Edg", ua) ~ "Edge", grepl("OPR|Opera", ua) ~ "Opera",
                      grepl("YaBrowser", ua) ~ "Yandex", grepl("Firefox", ua) ~ "Firefox",
                      grepl("Chrome|CriOS", ua) ~ "Chrome", grepl("Safari", ua) ~ "Safari",
                      !is.na(ua) ~ "other"),
  os = case_when(grepl("Windows", ua) ~ "Windows", grepl("Android", ua) ~ "Android",
                 grepl("iPhone|iPad", ua) ~ "iOS", grepl("Mac OS", ua) ~ "macOS",
                 grepl("Linux", ua) ~ "Linux", !is.na(ua) ~ "other")
)

pairs <- stimuli <- sessions <- list()
# a random 200 sessions keeps the example small
chosen <- sample(unique(idx$observation), 200)
for (batch in split(chosen, ceiling(seq_along(chosen) / 25))) {
  ids <- idx$id[idx$observation %in% batch]
  rows <- DBI::dbGetQuery(con, paste0("SELECT * FROM labjs WHERE id IN (",
                                      paste(ids, collapse = ","), ")"))
  parsed <- pipeline$labjs_parse_rows(rows, id_len)
  for (o in unique(parsed$observation)) {
    d <- unique(pipeline$priming_type_convert(parsed[parsed$observation == o, ]))
    # same start date as the pipeline; sessions with no stimuli are skipped
    if (min(d$timestamp) <= as.POSIXct("2026-09-24") ||
        !"Stimulus Real" %in% d$sender) next
    out <- suppressWarnings(pipeline$summarize_priming(d, word_pairs))
    year <- as.integer(format(min(d$timestamp), "%Y"))
    born <- suppressWarnings(as.integer(first(d, "which_year_were_you_born")))
    sessions[[o]] <- bind_cols(
      out$participants,
      tibble(session_date = as.Date(min(d$timestamp)),
             gender = recode_gender(first(d, "please_tell_us_your_gender")),
             age = year - born,
             education = recode_education(first(d, "please_tell_us_your_education_level")),
             native_language = recode_language(first(d, "native_language")),
             handedness = recode_hand(first(d, "dominanthand"))),
      system_info(first(d, "meta_user_agent"))
    )
    # a column that is all empty for one session can change type
    as_text <- c("response", "response_action", "ended_on", "which", "class", "word")
    text <- c("cue_word", "cue_type", "target_word", "target_type", "type",
              "keep_trial", "keep_participant", "target_end_of_trial")
    pairs[[o]] <- mutate(out$trials, across(any_of(text), as.character),
                         across(any_of(c("target_duration", "target_Z_RT", "trial_order")),
                                as.numeric),
                         target_correct = as.logical(target_correct),
                         cue_correct = as.logical(cue_correct))
    stimuli[[o]] <- mutate(out$stimuli, across(any_of(as_text), as.character),
                           correct = as.logical(correct), duration = as.numeric(duration),
                           Z_RT = as.numeric(Z_RT), trial_code = as.integer(trial_code))
  }
}
DBI::dbDisconnect(con)
setwd(here)
sessions <- bind_rows(sessions)
pairs <- bind_rows(pairs)
stimuli <- bind_rows(stimuli)
kept <- sessions$observation[sessions$keep == "keep"]

priming_participants <- sessions |>
  transmute(
    language = "uk", participant_id = hash_id(observation),
    lab = url_lab, source, session_date, gender, age, education, native_language,
    handedness, browser, os, minutes = round(study_length, 1), n_trials, n_answered,
    accuracy_seen = round(correct, 4),
    accuracy_answered = round(ifelse(n_answered > 0, correct * n_trials / n_answered, NA), 4),
    kept = as.integer(keep == "keep"), exclusion_reason
  ) |>
  arrange(participant_id)

# every stimulus for 5 retained sessions
priming_trials <- stimuli |>
  filter(observation %in% sample(kept, 5)) |>
  transmute(
    language = "uk", participant_id = hash_id(observation),
    trial = trial_code, position = which, stimulus = word, stimulus_type = class,
    response, answered = as.integer(ended_on == "response"),
    correct = as.integer(correct %in% TRUE),
    rt = round(as.numeric(duration), 1), z_rt = round(Z_RT, 4),
    excluded = as.integer(keep != "keep")
  ) |>
  arrange(participant_id, trial, position)

targets <- sample(sort(unique(word_pairs$target[word_pairs$type != "nonword"])), 100)

# one cue-target pair per row, retained participants
priming_pairs <- pairs |>
  filter(keep_participant == "keep", target_word %in% targets) |>
  transmute(
    language = "uk", participant_id = hash_id(observation), trial = trial_order,
    cue = cue_word, target = target_word, type,
    answered = as.integer(target_end_of_trial == "response"),
    correct = as.integer(target_correct %in% TRUE),
    rt = round(as.numeric(target_duration), 1),
    z_rt = round(as.numeric(target_Z_RT), 4),
    excluded = as.integer(!(keep_trial %in% "keep" & target_correct %in% TRUE))
  ) |>
  arrange(participant_id, trial)

# one row per stimulus word, all retained participants
item_stats <- function(d) {
  d |>
    group_by(stimulus = word, stimulus_type = class) |>
    summarize(
      n_answered = sum(ended_on == "response", na.rm = TRUE),
      n = sum(!is.na(Z_RT)),
      mean_rt = mean(duration, na.rm = TRUE),
      se_rt = sd(duration, na.rm = TRUE) / sqrt(n),
      mean_z = mean(Z_RT, na.rm = TRUE),
      se_z = sd(Z_RT, na.rm = TRUE) / sqrt(n),
      accuracy = n / n_answered,
      .groups = "drop"
    )
}
# the same number of nonwords, so both stimulus types are shown
nonwords <- sample(sort(unique(word_pairs$target[word_pairs$target_type == "nonword"])), 100)
retained <- stimuli |> filter(observation %in% kept, word %in% c(targets, nonwords))
priming_items <- item_stats(retained)
for (cut in c(2.5, 3)) {
  trimmed <- item_stats(filter(retained, is.na(Z_RT) | abs(Z_RT) < cut)) |>
    select(stimulus, stimulus_type, n, mean_rt, mean_z, se_z)
  names(trimmed)[-(1:2)] <- paste0("z", cut * 10, "_", names(trimmed)[-(1:2)])
  priming_items <- left_join(priming_items, trimmed, by = c("stimulus", "stimulus_type"))
}
priming_items <- priming_items |>
  mutate(language = "uk", .before = 1) |>
  mutate(across(where(is.double), ~ round(.x, 4)))

source("06-Data/priming_trial_ids.R")

# Published SPAML target results for three more languages, only so that the
# across-language example has more than one language
spaml <- bind_rows(lapply(c("de", "en", "es"), function(lang) {
  words <- read_csv(file.path("../spaml2-private/R/wordLists",
                              paste0(lang, "_trials_final.csv")), show_col_types = FALSE) |>
    filter(type %in% c("related", "unrelated"))
  names(words)[names(words) == paste0(lang, "_cue")] <- "cue"
  names(words)[names(words) == paste0(lang, "_target")] <- "target"
  words <- filter(words, target %in% sample(sort(unique(target)), 100))
  read_csv(file.path(private, "priming", "baseline", paste0(lang, "_pairs.csv")),
           show_col_types = FALSE) |>
    filter(source == "SPAML release", z_n > 0) |>
    inner_join(
      words |> transmute(word_combo = paste0(cue, target), target, type) |> distinct(),
      by = "word_combo"
    ) |>
    inner_join(priming_trial_ids(lang), by = c("word_combo", "type"),
               relationship = "many-to-many") |>
    group_by(target_id, target, type) |>
    summarize(n = sum(z_n), mean_z = sum(z_s1) / sum(z_n), .groups = "drop") |>
    mutate(language = lang, .before = 1)
}))

write_csv(ratings_trials, "06-Data/sample_ratings_trials.csv")
write_csv(ratings_participants, "06-Data/sample_ratings_participants.csv")
write_csv(priming_participants, "06-Data/sample_priming_participants.csv")
write_csv(priming_trials, "06-Data/sample_priming_trials.csv")
write_csv(priming_pairs, "06-Data/sample_priming_pairs.csv")
write_csv(priming_items, "06-Data/sample_priming_items.csv")
write_csv(mutate(spaml, mean_z = round(mean_z, 4)), "06-Data/sample_spaml_targets.csv")
