# Builds the small example files in this folder from the private cleaned data.
# Run from ML-One-Network/. Only the columns listed here leave the private data:
# platform IDs, completion codes and free-text answers are never copied, and the
# participant ID is hashed with a random salt that is not saved.
library(dplyr)
library(readr)

private <- "../spaml2-private/formatted"
set.seed(20261210)

ratings <- read_csv(file.path(private, "clean_ratings.csv"), show_col_types = FALSE) |>
  mutate(task = sub("^uk_([a-z]+)_.*$", "\\1", file)) |>
  filter(grepl("^uk_", file))
demos <- read_csv(file.path(private, "clean_demos.csv"), show_col_types = FALSE,
                  col_types = cols(.default = col_character())) |>
  filter(language == "uk")

# 100 words with at least 35 ratings in all six tasks
words <- ratings |>
  count(word, task) |>
  filter(n >= 35) |>
  count(word) |>
  filter(n == 6) |>
  pull(word) |>
  sort() |>
  sample(100)

salt <- paste(openssl::rand_bytes(32), collapse = "")
hash_id <- function(x) substr(as.character(openssl::sha256(paste0(salt, x))), 1, 12)

sample_ratings <- ratings |>
  filter(word %in% words) |>
  transmute(language = "uk", task, word, participant_id = hash_id(participant_uuid),
            rating = score,
            # older pilot rows have no flag where a rating was given
            unknown = coalesce(unknown, as.numeric(is.na(score))),
            page = block_id, item_order) |>
  arrange(task, word, participant_id)

sample_participants <- demos |>
  transmute(
    participant_id = hash_id(participant_uuid), language, task,
    gender = recode(gender, "Жінка" = "female", "Чоловік" = "male",
                    "Інше" = "other", "Я не хочу говорити." = "prefer not to say"),
    age = as.integer(substr(session_date, 1, 4)) - as.integer(birth_year),
    native = tolower(trimws(native_language)),
    native_language = case_when(
      grepl("^укр|^україн|ukr", native) ~ "Ukrainian",
      grepl("^рус|^рос|^росі|russ", native) ~ "Russian",
      !is.na(native) ~ "other"
    )
  ) |>
  select(-native) |>
  semi_join(sample_ratings, by = c("participant_id", "task")) |>
  distinct(participant_id, task, .keep_all = TRUE) |>
  # demographics for 100 of them only: enough to show the layout
  slice_sample(n = 100) |>
  arrange(task, participant_id)

priming <- read_csv(file.path(private, "priming", "uk_summary.csv"),
                    show_col_types = FALSE) |>
  filter(type %in% c("related", "unrelated"))
targets <- sample(sort(unique(priming$target)), 200)
sample_priming <- priming |>
  filter(target %in% targets) |>
  transmute(language = "uk", target, cue, type, mean_z = M_Z, se_z = SE_Z,
            n = sampleN, n_answered = target_answeredN,
            percent_correct = target_prop_correct) |>
  arrange(target, type)

write_csv(sample_ratings, "06-Data/sample_ratings.csv")
write_csv(sample_participants, "06-Data/sample_participants.csv")
write_csv(sample_priming, "06-Data/sample_priming_items.csv")
