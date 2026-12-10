# Trial-level example for German and English from the published SPAML data,
# for the priming reliability example in the manuscript. Run from the repository
# root with SPAML_DIR pointing to a copy of the SPAML repository.
library(dplyr)
library(readr)
source("06-Data/priming_trial_ids.R")

release <- file.path(Sys.getenv("SPAML_DIR", "../../SPAML/pub_SPAML-PSA"),
                     "05_Data/data_processing/output_data/priming_data")
targets <- read_csv("06-Data/sample_spaml_targets.csv", show_col_types = FALSE)

salt <- paste(openssl::rand_bytes(32), collapse = "")
hash_id <- function(x) substr(as.character(openssl::sha256(paste0(salt, x))), 1, 12)

bind_rows(lapply(c("de", "en"), function(lang) {
  read_csv(file.path(release, paste0(lang, "_prime_trials.csv")),
           show_col_types = FALSE) |>
    filter(keep_target == "keep", keep_participant == "keep", target_correct,
           type %in% c("related", "unrelated"), !is.na(target_Z_RT),
           target_word %in% targets$target[targets$language == lang]) |>
    inner_join(priming_trial_ids(lang), by = c("word_combo", "type"),
               relationship = "many-to-many") |>
    transmute(language = lang, participant_id = hash_id(observation),
              target = target_word, target_id, type, z_rt = round(target_Z_RT, 4))
})) |>
  write_csv("06-Data/sample_spaml_trials.csv")
