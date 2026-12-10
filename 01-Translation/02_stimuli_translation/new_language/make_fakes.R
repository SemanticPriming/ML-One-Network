# Make fake words for LANG_translated_final.xlsx and write them into it.
#
# Usage, from ML-One-Network/ (--no-init-file: the renv library lacks hunspell):
#   Rscript --no-init-file 01-Translation/02_stimuli_translation/new_language/make_fakes.R LANG
#
# A word gets a new fake when its fake is blank (apply_edits.py blanks the
# fakes of changed words), is a real word, cannot be pronounced, has a space,
# or is shared with a different word. The new fake is the best-ranked
# Wuggy-like candidate (get_fake.R) that:
#   1. is not a real word in the language's LibreOffice dictionary
#      (LANG/dictionary/), the English dictionaries, or LANG_fake_blocklist.txt,
#   2. is not two real words joined (with or without a linking s/e),
#   3. uses only consonant clusters found at the start, middle and end of
#      real words (vowels in language_config.csv; blank skips this check),
#   4. has no space and no letter three times in a row,
#   5. is not a stimulus word and not already a fake (one fake per word).
# A phrase (per ongeluk) keeps its first words and fakes the last one.
# A shared fake with no good replacement stays (repeats are acceptable).
# Running it again changes nothing once every fake passes.
library(rio)
library(dplyr)

args <- commandArgs(trailingOnly = TRUE)
lang <- args[1]
root <- if (length(args) > 1) args[2] else "01-Translation/04_final_languages"
here <- "01-Translation/02_stimuli_translation"
lang_dir <- file.path(root, lang)

config <- read.csv(file.path(here, "new_language/language_config.csv"),
                   encoding = "UTF-8", na.strings = "")
cfg <- config[config$lang == lang, ]
if (nrow(cfg) != 1 || is.na(cfg$hyphen)) stop(
  "No hyphen rules for ", lang, " in language_config.csv; see its notes column")
source(file.path(here, "new_language/fake_checks.R"))
source(file.path(here, "new_language/get_fake.R"))

col <- function(x) paste0(lang, "_", x)
xlsx <- file.path(lang_dir, paste0(lang, "_translated_final.xlsx"))
DF <- import(xlsx)
cue <- DF[[col("cue_trans")]]; tar <- DF[[col("target_trans")]]
stimuli <- tolower(unique(c(cue, tar)))

# blank fakes that are real, unpronounceable or shared ------------------------
shared <- shared_fake(DF)
fc <- DF[[col("fake_cue_trans")]]; ft <- DF[[col("fake_target_trans")]]
old_cue <- ifelse(shared$cue, fc, NA)
old_tar <- ifelse(shared$target, ft, NA)
drop_cue <- !is.na(fc) & (bad_fake(fc) | shared$cue)
drop_tar <- !is.na(ft) & (bad_fake(ft) | shared$target)
cat("existing fakes replaced (real, unpronounceable or shared):",
    sum(drop_cue) + sum(drop_tar), "\n")
if (any(drop_cue, drop_tar)) print(c(fc[drop_cue], ft[drop_tar]))
fc[drop_cue] <- NA; ft[drop_tar] <- NA

need <- unique(tolower(c(cue[is.na(fc)], tar[is.na(ft)])))
cat("words needing a fake:", length(need), "\n")
if (!length(need)) { cat("nothing to do\n"); quit(save = "no") }

# ranked candidates -------------------------------------------------------------
hyph_file <- file.path(here, "hyphen", cfg$hyphen)
patterns <- tryCatch({
  p <- sylly::read.hyph.pat(hyph_file, lang)
  # sylly builds the pattern environment lazily, so use it once to surface errors
  invisible(sylly::hyphen(cue[1], hyph.pattern = p, quiet = TRUE))
  p
},
  # some hyph-utf8 files (bg) have a comment header sylly cannot parse; then
  # read only the \patterns{...} block. Files that parse (af) are unchanged.
  error = function(e) {
    tex <- readLines(hyph_file, encoding = "UTF-8")
    start <- grep("^\\\\patterns\\{", tex)[1]
    end <- start + grep("^\\}", tex[-(1:start)])[1]
    block <- sub("%.*", "", tex[(start + 1):(end - 1)])
    tmp <- tempfile(fileext = ".tex")
    writeLines(c("\\patterns{", block[nzchar(trimws(block))], "}"), tmp, useBytes = TRUE)
    sylly::read.hyph.pat(tmp, lang)
  })
set.seed(42)
cand <- get_fake(wordlist = c(cue, tar), language_hyp = patterns,
                 replacewords = unique(sub(".* ", "", need))) |>
  filter(!is.na(replacement_word)) |>
  arrange(original_word, rank)

# choose ------------------------------------------------------------------------
used <- tolower(na.omit(c(fc, ft)))
chosen <- character(0)
for (w in need) {
  w_last <- sub(".* ", "", w)
  w_first <- sub("[^ ]+$", "", w)
  x <- unique(cand$replacement_word[cand$original_word == w_last])
  x <- x[!grepl(" ", x) & !grepl("(.)\\1\\1", x) & x != w &
           !(x %in% stimuli) & !(x %in% used)]
  x <- x[pronounceable(x)]
  x <- x[!is_real(x)]
  # compound check only on the first few that survive (it is slow)
  for (y in head(x, 50)) {
    if (!is_compound(y)) { chosen[w] <- paste0(w_first, y); used <- c(used, y); break }
  }
}
cat("chosen:", length(chosen), "of", length(need), "\n")
if (length(chosen) < length(need)) {
  cat("no fake found for:\n"); print(setdiff(need, names(chosen)))
}

pick <- function(word, fake) ifelse(is.na(fake), unname(chosen[tolower(word)]), fake)
fc <- pick(cue, fc); ft <- pick(tar, ft)
kept <- sum(is.na(fc) & !is.na(old_cue)) + sum(is.na(ft) & !is.na(old_tar))
fc <- ifelse(is.na(fc), old_cue, fc); ft <- ifelse(is.na(ft), old_tar, ft)
cat("shared fakes kept (no good replacement):", kept, "\n")

DF[[col("fake_cue_trans")]] <- fc
DF[[col("fake_target_trans")]] <- ft
export(setNames(list(DF), paste0(lang, "_translate")), xlsx)
