# Builds the item-level and priming-level example files, and the codebook, from
# the example trial files. This script runs from the public repository alone.
# Run from ML-One-Network/.
library(dplyr)
library(readr)
source("06-Data/priming_trial_ids.R")

# Ratings: one row per word and task -------------------------------------------
# age of acquisition also gets statistics without ratings more than 3 SD from
# the word's mean; the trimmed columns are empty for the other tasks
trim_3sd <- function(x) {
  x <- x[!is.na(x)]
  if (length(x) < 2) x else x[abs(x - mean(x)) <= 3 * sd(x)]
}
read_csv("06-Data/sample_ratings_trials.csv", show_col_types = FALSE) |>
  group_by(language, task, word) |>
  summarize(
    n = n(),
    n_numeric = sum(!is.na(rating)),
    prop_unknown = mean(unknown),
    mean = if (n_numeric > 0) mean(rating, na.rm = TRUE) else NA_real_,
    sd = sd(rating, na.rm = TRUE),
    se = if (n_numeric >= 2) sd / sqrt(n_numeric) else NA_real_,
    trimmed = list(if (task[1] == "aoa") trim_3sd(rating) else numeric(0)),
    .groups = "drop"
  ) |>
  mutate(
    n_trimmed = if_else(task == "aoa", lengths(trimmed), NA_integer_),
    mean_trimmed = vapply(trimmed, \(x) if (length(x)) mean(x) else NA_real_, numeric(1)),
    sd_trimmed = vapply(trimmed, sd, numeric(1)),
    se_trimmed = sd_trimmed / sqrt(n_trimmed)
  ) |>
  select(-trimmed) |>
  mutate(across(c(prop_unknown, mean, sd, se, mean_trimmed, sd_trimmed, se_trimmed),
                ~ round(.x, 4))) |>
  write_csv("06-Data/sample_ratings_items.csv")

# Priming: one row per trial-unique target entry ----------------------------------------------------
ids <- priming_trial_ids("uk")
pairs <- read_csv("06-Data/sample_priming_pairs.csv", show_col_types = FALSE) |>
  mutate(word_combo = paste0(cue, target)) |>
  left_join(ids, by = c("word_combo", "type"), relationship = "many-to-many")

by_condition <- pairs |>
  filter(excluded == 0, !is.na(target_id)) |>
  group_by(language, target_id, target, type) |>
  summarize(n = n(), mean_rt = mean(rt), mean_z = mean(z_rt),
            se_z = sd(z_rt) / sqrt(n()), .groups = "drop") |>
  tidyr::pivot_wider(names_from = type, values_from = c(n, mean_rt, mean_z, se_z))

cosine <- read_csv("01-Translation/04_final_languages/uk/uk_trials_final.csv",
                   show_col_types = FALSE) |>
  filter(type %in% c("related", "unrelated")) |>
  transmute(word_combo = paste0(uk_cue, uk_target), type,
            cosine = uk_cosine_original) |>
  inner_join(ids, by = c("word_combo", "type"), relationship = "many-to-many") |>
  select(-word_combo) |>
  tidyr::pivot_wider(names_from = type, values_from = cosine, names_prefix = "cosine_")

uk <- by_condition |> left_join(cosine, by = "target_id")

# the three SPAML languages have mean z only
spaml <- read_csv("06-Data/sample_spaml_targets.csv", show_col_types = FALSE) |>
  tidyr::pivot_wider(names_from = type, values_from = c(n, mean_z))

bind_rows(uk, spaml) |>
  mutate(priming_z = mean_z_unrelated - mean_z_related,
         priming_rt = mean_rt_unrelated - mean_rt_related) |>
  mutate(across(where(is.double), ~ round(.x, 4))) |>
  arrange(language, target) |>
  write_csv("06-Data/sample_priming_summary.csv")

# Codebook ------------------------------------------------------------------------
describe <- c(
  language = "Language code",
  participant_id = "Hashed participant ID",
  task = "Rating task: aoa, arousal, concrete, familiar, image, valence",
  word = "Word rated",
  rating = "1 to 9, or age in years for aoa; empty if unknown",
  unknown = "1 if marked unknown",
  page = "Page of the rating task",
  item_order = "Order of the word in the session",
  lab = "Lab code from the study link, if any",
  source = "Recruitment source",
  session_date = "Date the session started",
  gender = "female, male, other, prefer not to say",
  age = "Session year minus year of birth",
  education = "Highest level of education",
  native_language = "Native language, recoded from free text",
  handedness = "right or left",
  browser = "Web browser family",
  os = "Operating system family",
  minutes = "Length of the session in minutes",
  n_trials = "Words (ratings) or stimuli (priming) seen",
  n_unknown = "Words marked unknown",
  n_answered = "Trials answered before the time limit",
  accuracy_seen = "Correct divided by trials seen",
  accuracy_answered = "Correct divided by trials answered",
  kept = "1 if the participant was retained",
  exclusion_reason = "Why the participant was removed",
  trial = "Number of the cue-target pair in the session",
  position = "cue or target",
  stimulus = "String shown",
  stimulus_type = "word or nonword",
  response = "Key pressed",
  answered = "1 if a response was made",
  correct = "1 if the response was correct",
  rt = "Response time in ms; empty if excluded",
  z_rt = "Response time z-scored within participant; empty if excluded",
  excluded = "1 for timeouts, errors, and times under 160 or over 3000 ms",
  cue = "Cue word",
  target = "Target word",
  target_id = "Target entry ID from the language-specific trial-unique file",
  type = "related or unrelated",
  prop_unknown = "Proportion of responses marked unknown",
  mean = "Mean rating",
  sd = "Standard deviation of the rating",
  se = "Standard error of the rating",
  n = "Number of responses in the statistics",
  n_numeric = "Number of numeric ratings, excluding unknown responses",
  n_trimmed = "aoa only: numeric ratings within 3 SD of the word's mean",
  mean_trimmed = "aoa only: mean of the ratings within 3 SD",
  sd_trimmed = "aoa only: standard deviation of the ratings within 3 SD",
  se_trimmed = "aoa only: standard error of the ratings within 3 SD",
  mean_rt = "Mean response time in ms",
  se_rt = "Standard error of the response time",
  mean_z = "Mean z-scored response time",
  se_z = "Standard error of the z-scored response time",
  accuracy = "Proportion of answered trials that were correct",
  priming_z = "Priming: unrelated minus related mean z",
  priming_rt = "Priming: unrelated minus related mean response time in ms"
)
# columns made by crossing a statistic with a condition or an outlier cut-off
describe_column <- function(x) {
  if (x %in% names(describe)) return(describe[[x]])
  if (grepl("^z(25|30)_", x)) {
    cut <- if (startsWith(x, "z25")) "2.5" else "3.0"
    return(paste0(describe[[sub("^z(25|30)_", "", x)]], ", trials beyond z = ", cut, " removed"))
  }
  condition <- sub("^.*_", "", x)
  if (condition %in% c("related", "unrelated")) {
    stem <- sub("_(un)?related$", "", x)
    text <- if (stem == "cosine") "Cosine similarity of cue and target" else describe[[stem]]
    return(paste0(text, ", ", condition, " condition"))
  }
  stop("No description for column ", x)
}

files <- list.files("06-Data", "^sample_(ratings|priming)_.*[.]csv$", full.names = TRUE)
bind_rows(lapply(files, function(f) {
  columns <- names(read_csv(f, n_max = 0, show_col_types = FALSE))
  tibble(file = basename(f), column = columns,
         description = vapply(columns, describe_column, character(1)))
})) |>
  write_csv("06-Data/codebook.csv")
