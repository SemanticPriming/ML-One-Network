# Run from the repository root. The committed files define the pairing and
# retain separate IDs for different entries with the same target spelling.
priming_trial_ids <- function(lang) {
  readr::read_csv(
    file.path("01-Translation/05_match_stimuli/matched_stimuli",
              paste0(lang, "_trial_unique.csv")),
    show_col_types = FALSE
  ) |>
    dplyr::rename(target_id = target_word_unique) |>
    tidyr::pivot_longer(
      cols = dplyr::starts_with("word_combo_"),
      names_to = "type", names_prefix = "word_combo_", values_to = "word_combo"
    ) |>
    dplyr::filter(!is.na(word_combo), nzchar(word_combo)) |>
    dplyr::select(target_id, type, word_combo)
}
