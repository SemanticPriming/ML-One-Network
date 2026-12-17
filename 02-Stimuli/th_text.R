# Thai text handling shared by 01_subs_count, 02_phonemizer and 03_diversity.
#
# Thai is written without spaces. ICU's dictionary break iterator
# (stringi::stri_extract_all_words) cuts it into words, but it cuts about half
# of the study words into pieces (ห้องสมุด "library" -> ห้อง + สมุด), so they
# would get no frequency. As for Japanese (ja_text.py), a study word is also
# counted as one unit wherever a run of two or more whole pieces spells it. The
# pieces are still counted as before, so other words' counts do not change.

library(stringi)

TH_MAX_PIECES <- 6  # longest run of pieces checked for a study word

th_norm <- function(x) stri_trans_nfc(tolower(trimws(x)))

# the pieces of each line, keeping only those with a letter
th_tokens <- function(lines) {
  toks <- stri_extract_all_words(stri_trans_nfc(lines))
  lapply(toks, function(t) {
    t <- t[!is.na(t)]
    tolower(t[stri_detect_regex(t, "\\p{L}")])
  })
}

# for each line, the study words spelled by a run of 2+ whole pieces
th_units <- function(toks, study_words) {
  words <- unique(th_norm(study_words))
  words <- words[nzchar(words)]
  n_per <- lengths(toks)
  out <- vector("list", length(toks))
  if (!sum(n_per) || !length(words)) return(lapply(out, function(x) character(0)))
  flat <- unlist(toks, use.names = FALSE)
  line <- rep(seq_along(toks), n_per)
  hits_line <- integer(0); hits_word <- character(0)
  for (k in 2:TH_MAX_PIECES) {
    m <- length(flat) - k + 1
    if (m < 1) break
    idx <- seq_len(m)
    same <- line[idx] == line[idx + k - 1]
    if (!any(same)) next
    idx <- idx[same]
    joined <- flat[idx]
    for (j in 1:(k - 1)) joined <- paste0(joined, flat[idx + j])
    ok <- joined %in% words
    hits_line <- c(hits_line, line[idx[ok]])
    hits_word <- c(hits_word, joined[ok])
  }
  if (length(hits_line)) {
    sp <- split(hits_word, factor(hits_line, levels = seq_along(toks)))
    out <- unname(sp)
  } else {
    out <- lapply(out, function(x) character(0))
  }
  out
}

# each line as space-separated pieces, with split study words added as units
th_segment_lines <- function(lines, study_words) {
  toks <- th_tokens(lines)
  units <- th_units(toks, study_words)
  vapply(seq_along(toks), function(i) paste(c(toks[[i]], units[[i]]), collapse = " "),
         character(1))
}

# piece counts (as data.table: unigram, unigram_freq), and the count of each study
# word as a split unit written to units_path
th_count_corpus <- function(txt_path, units_path, study_words, chunk_size = 200000) {
  words <- unique(th_norm(study_words))
  con <- file(txt_path, "rt", encoding = "UTF-8")
  on.exit(close(con))
  pieces <- list(); units <- list(); seen <- 0
  repeat {
    lines <- readLines(con, n = chunk_size, encoding = "UTF-8")
    if (!length(lines)) break
    seen <- seen + length(lines)
    toks <- th_tokens(lines)
    flat <- unlist(toks, use.names = FALSE)
    if (length(flat)) pieces[[length(pieces) + 1]] <- data.table::data.table(unigram = flat)[, .N, by = unigram]
    u <- unlist(th_units(toks, words), use.names = FALSE)
    if (length(u)) units[[length(units) + 1]] <- data.table::data.table(unigram = u)[, .N, by = unigram]
    message("processed ", seen, " lines")
  }
  freq_all <- data.table::rbindlist(pieces)[, .(unigram_freq = sum(N)), by = unigram]
  data.table::setorder(freq_all, -unigram_freq)
  u <- if (length(units)) data.table::rbindlist(units)[, .(unigram_freq = sum(N)), by = unigram] else
    data.table::data.table(unigram = character(0), unigram_freq = integer(0))
  u <- merge(data.table::data.table(unigram = sort(words)), u, by = "unigram", all.x = TRUE)
  u$unigram_freq[is.na(u$unigram_freq)] <- 0L
  data.table::fwrite(u, units_path)
  freq_all
}
