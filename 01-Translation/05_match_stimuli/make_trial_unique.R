# Build matched_stimuli/<lang>_trial_unique.csv for a new language from its
# finalized trial list.
#
# Run from this folder (05_match_stimuli):
#   Rscript make_trial_unique.R <lang>
#   Rscript make_trial_unique.R <lang> --overwrite   # replace an existing file
#
# Input:  ../04_final_languages/<lang>/<lang>_trials_final.csv
# Output: matched_stimuli/<lang>_trial_unique.csv
#
# Most existing files came from the SPAML data processing scripts, so an
# existing file is only replaced when --overwrite is given.

library(rio)
library(dplyr)

args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 1) stop("Usage: Rscript make_trial_unique.R <lang> [--overwrite]")
lang <- args[1]

in_file <- file.path("..", "04_final_languages", lang,
                     paste0(lang, "_trials_final.csv"))
out_file <- file.path("matched_stimuli", paste0(lang, "_trial_unique.csv"))

if (!file.exists(in_file)) stop("Not found: ", in_file)
if (file.exists(out_file) && !"--overwrite" %in% args) {
  stop(out_file, " already exists. Add --overwrite to replace it.")
}

trials <- import(in_file)

# one row per target, with its cue and cue-target combination for one pair type;
# targets that repeat get a suffix (word, word.1)
one_type <- function(pair_type) {
  x <- filter(trials, type == pair_type)
  cue <- x[[paste0(lang, "_cue")]]
  target <- x[[paste0(lang, "_target")]]
  out <- data.frame(target_word_unique = make.unique(as.character(target)),
                    combo = paste0(cue, target),
                    cue = cue)
  names(out)[2:3] <- paste0(c("word_combo_", "cue_word_"), pair_type)
  out
}

related <- one_type("related")
unrelated <- one_type("unrelated")

unmatched <- setdiff(related$target_word_unique, unrelated$target_word_unique)
extra <- setdiff(unrelated$target_word_unique, related$target_word_unique)
if (length(unmatched) || length(extra)) {
  warning(length(unmatched), " related target(s) have no unrelated pair and ",
          length(extra), " unrelated pair(s) have no related target.")
}

result <- left_join(related, unrelated, by = "target_word_unique")
export(result, out_file)
cat("Wrote", nrow(result), "rows to", out_file, "\n")
