# Checks for fake words, sourced by make_fakes.R.
# Needs lang, lang_dir and cfg (this language's row of language_config.csv).
library(hunspell)
library(stringr)

dic_file <- file.path(lang_dir, "dictionary", paste0(cfg$dictionary, ".dic"))
if (!file.exists(dic_file)) stop(
  "Missing ", dic_file, ". Download ", cfg$dictionary, ".dic and .aff from ",
  "https://github.com/LibreOffice/dictionaries into ", dirname(dic_file))
dic <- dictionary(dic_file)

# consonant clusters seen in real words (skipped when vowels is blank) -------
vowels <- ifelse(is.na(cfg$vowels), "", cfg$vowels)
if (nzchar(vowels)) {
  # the .aff SET line gives the .dic encoding (et is ISO8859-15, not UTF-8)
  aff_set <- grep("^SET ", readLines(sub("\\.dic$", ".aff", dic_file), n = 50, warn = FALSE),
                  value = TRUE)
  dic_enc <- if (length(aff_set)) sub("^SET\\s+(\\S+).*$", "\\1", aff_set[1]) else "UTF-8"
  dic_enc <- sub("^ISO8859", "ISO-8859", dic_enc)
  dic_words <- iconv(readLines(dic_file, warn = FALSE)[-1], from = dic_enc, to = "UTF-8")
  dic_words <- tolower(sub("/.*$", "", dic_words))
  dic_words <- dic_words[!grepl("[[:space:][:digit:][:punct:]]", dic_words)]
  cons_re <- paste0("[^", vowels, "]+")
  start_cl <- unique(str_extract(dic_words, paste0("^", cons_re)))
  end_cl <- unique(str_extract(dic_words, paste0(cons_re, "$")))
  mid_cl <- unique(unlist(str_extract_all(str_sub(dic_words, 2, -2), cons_re)))
}
pronounceable <- function(w) {
  if (!nzchar(vowels)) return(rep(TRUE, length(w)))
  s <- str_extract(w, paste0("^", cons_re))
  e <- str_extract(w, paste0(cons_re, "$"))
  m <- str_extract_all(str_sub(w, 2, -2), cons_re)
  (is.na(s) | s %in% start_cl) &
    (is.na(e) | e %in% end_cl) &
    vapply(m, function(x) all(x %in% mid_cl), logical(1)) &
    grepl(paste0("[", vowels, "]"), w)
}

# real = the language's dictionary, English dictionaries (participants may
# know English), or LANG_fake_blocklist.txt: real words the dictionary misses
block_file <- file.path(lang_dir, paste0(lang, "_fake_blocklist.txt"))
blocklist <- if (file.exists(block_file)) tolower(readLines(block_file, encoding = "UTF-8")) else character(0)
is_word <- function(w) hunspell_check(w, dict = dic)
is_real <- function(w) is_word(w) | hunspell_check(w, dict = "en_US") |
  hunspell_check(w, dict = "en_GB") | w %in% blocklist

# two real words joined, with or without a linking s/e
is_compound <- function(w) {
  vapply(w, function(x) {
    n <- nchar(x)
    if (n < 6) return(FALSE)
    for (i in 3:(n - 3)) {
      a <- substr(x, 1, i); b <- substr(x, i + 1, n)
      if (is_word(a) && is_word(b)) return(TRUE)
      if (substr(a, i, i) %in% c("s", "e") && i > 3 &&
          is_word(substr(a, 1, i - 1)) && is_word(b)) return(TRUE)
    }
    FALSE
  }, logical(1))
}

# a fake is replaced if it is missing, real, has a space, or cannot be pronounced
bad_fake <- function(fake) {
  # for a phrase only the last word is changed (see make_fakes.R), so check
  # that word; otherwise phrase fakes are thrown out and remade on every run
  f <- ifelse(is.na(fake), "x", sub(".* ", "", tolower(fake)))
  is.na(fake) | is_real(f) | !pronounceable(f)
}

# each fake belongs to one real word: when different words share a fake, the
# first word (cues, then targets, in row order) keeps it. The same word on
# several rows may keep the same fake.
shared_fake <- function(DF) {
  w <- tolower(c(DF[[paste0(lang, "_cue_trans")]], DF[[paste0(lang, "_target_trans")]]))
  f <- tolower(c(DF[[paste0(lang, "_fake_cue_trans")]], DF[[paste0(lang, "_fake_target_trans")]]))
  ok <- !is.na(f) & !bad_fake(f)
  owner <- tapply(w[ok], f[ok], function(x) x[1])
  flag <- ok & w != owner[f]
  flag[is.na(flag)] <- FALSE
  n <- nrow(DF)
  list(cue = flag[1:n], target = flag[(n + 1):(2 * n)])
}
