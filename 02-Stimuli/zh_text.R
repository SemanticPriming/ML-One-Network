# Chinese text handling (zh and zh_hk) shared by 01_subs_count and 03_diversity.
#
# Chinese is written without spaces and is cut into words by jieba (the same cut
# 01_subs_count has always used), but jieba cuts some study words into pieces
# (图书馆 "library" -> 图书 + 馆), so they would get no frequency. As for Thai
# (th_text.R) and Japanese (ja_text.py), a study word is also counted as one unit
# wherever a run of two or more whole pieces spells it. The pieces are still
# counted as before, so other words' counts do not change.
#
# The caller sets up jieba first: reticulate::py_require("jieba") before Python
# starts (01_subs_count.rmd and 03_diversity.rmd both do).

library(stringi)

ZH_LANGS <- c("zh", "zh_hk")
ZH_MAX_PIECES_CAP <- 8  # longest run of pieces checked, however long the word

zh_norm <- function(x) tolower(trimws(x))

.zh_env <- new.env()
zh_jieba <- function() {
  if (is.null(.zh_env$jieba)) .zh_env$jieba <- reticulate::import("jieba")
  .zh_env$jieba
}

# the pieces of each line, keeping only those with a letter. The lines go to
# jieba in one call, joined by a newline, which jieba returns as a piece of its
# own: that marks the line ends. Whitespace always ends a jieba piece, so the
# pieces are the same as when the lines are joined by a space.
zh_tokens <- function(lines) {
  lines <- gsub("[\r\n]", " ", lines)
  n <- length(lines)
  if (!n) return(list())
  toks <- unlist(zh_jieba()$lcut(paste(lines, collapse = "\n")), use.names = FALSE)
  line <- cumsum(toks == "\n") + 1L
  keep <- toks != "\n"
  toks <- tolower(toks[keep]); line <- line[keep]
  keep <- !is.na(toks) & stri_detect_regex(toks, "\\p{L}")
  toks <- toks[keep]; line <- line[keep]
  unname(split(toks, factor(line, levels = seq_len(n))))
}

# for each line, the study words spelled by a run of 2+ whole pieces
zh_units <- function(toks, study_words) {
  words <- unique(zh_norm(study_words))
  words <- words[nzchar(words)]
  n_per <- lengths(toks)
  empty <- lapply(toks, function(x) character(0))
  if (!sum(n_per) || !length(words)) return(empty)
  max_k <- min(ZH_MAX_PIECES_CAP, max(stri_length(words)))
  if (max_k < 2) return(empty)
  flat <- unlist(toks, use.names = FALSE)
  line <- rep(seq_along(toks), n_per)
  hits_line <- integer(0); hits_word <- character(0)
  for (k in 2:max_k) {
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
  if (!length(hits_line)) return(empty)
  unname(split(hits_word, factor(hits_line, levels = seq_along(toks))))
}

# each line as space-separated pieces, with split study words added as units
zh_segment_lines <- function(lines, study_words) {
  toks <- zh_tokens(lines)
  units <- zh_units(toks, study_words)
  vapply(seq_along(toks), function(i) paste(c(toks[[i]], units[[i]]), collapse = " "),
         character(1))
}

# piece counts (as data.table: unigram, unigram_freq), and the count of each study
# word as a split unit written to units_path
zh_count_corpus <- function(txt_path, units_path, study_words, chunk_size = 200000) {
  words <- unique(zh_norm(study_words))
  words <- words[nzchar(words)]
  con <- file(txt_path, "rt", encoding = "UTF-8")
  on.exit(close(con))
  pieces <- list(); units <- list(); seen <- 0
  repeat {
    lines <- readLines(con, n = chunk_size, encoding = "UTF-8")
    if (!length(lines)) break
    seen <- seen + length(lines)
    toks <- zh_tokens(lines)
    flat <- unlist(toks, use.names = FALSE)
    if (length(flat)) pieces[[length(pieces) + 1]] <- data.table::data.table(unigram = flat)[, .N, by = unigram]
    u <- unlist(zh_units(toks, words), use.names = FALSE)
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
