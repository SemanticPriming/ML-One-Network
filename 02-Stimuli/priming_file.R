# <lang>_priming.csv: one row per related/unrelated pair (1,000), with the
# cue-target similarities and SPAML's human priming. <lang>_lexical.csv stays one
# row per word. Priming is never averaged over the pairs that share a target.
#
# Called at the end of <lang>.Rmd, from the language folder, after paths.R is
# sourced and <lang>_embeddings.csv.gz is written.
#
# Columns: `spaml_target` and the priming scores are those of SPAML's published
# <lang>_prime_summary.csv. A word that is the target twice is "word" and
# "word.1" there, numbered by cue separately for the related and the unrelated
# cues, in character-code order (capitals first, accented first letters after "z").
# `trial_unique_related` / `_unrelated` give the row of <lang>_trial_unique.csv
# (its target_word_unique) holding each cue, and `word_combo_*` the cue-target
# code used there and in SPAML's trial file.
# <lang>_trial_unique.csv sorts in dictionary order, so for a few targets its
# "word" holds another related or unrelated cue than the row here. Nothing in
# SPAML ties one of the two related cues to one of the two unrelated cues.

# `spaml` is the name SPAML gave the language's priming file, where it differs
write_priming_file <- function(lang, priming = TRUE, spaml = lang) {
  dt <- data.table::fread
  # as compared between SPAML and our lists
  # (some files double a quote mark inside a word, as in Hebrew DNA)
  key <- function(x) tolower(gsub('"+', '"', gsub("^[\u00a0 ]+|[\u00a0 ]+$", "", x)))
  stimuli <- "../../01-Translation/"

  # read.csv, because fread leaves quote marks inside a word doubled
  U <- utils::read.csv(paste0(stimuli, "05_match_stimuli/matched_stimuli/", lang,
                              "_trial_unique.csv"),
                       fileEncoding = "UTF-8-BOM", colClasses = "character")
  # mark the text as UTF-8: the character-code sort below needs it
  U[] <- lapply(U, function(x) {
    Encoding(x) <- "UTF-8"
    x
  })
  word <- sub("\\.[0-9]+$", "", U$target_word_unique)

  # words respelled here whose SPAML data goes with the new spelling
  fixes <- utils::read.csv(paste0(stimuli, "word_corrections.csv"),
                           encoding = "UTF-8", colClasses = "character")
  fixes <- fixes[fixes$language == lang & fixes$carry_over_spaml_data == "TRUE", ]
  swap <- function(x, from, to) {
    j <- match(key(x), key(from))
    x <- key(x)
    x[!is.na(j)] <- key(to)[j[!is.na(j)]]
    x
  }
  # SPAML's spelling with its capitals, which decide the order below
  as_spaml <- function(x) {
    j <- match(key(x), key(fixes$corrected_word))
    x <- key(x)
    x[!is.na(j)] <- fixes$spaml_word[j[!is.na(j)]]
    x
  }

  # the cues of each word, numbered as SPAML numbered them (on its own spellings)
  number <- function(cue, combo) {
    order_key <- paste0(as_spaml(cue), as_spaml(word))
    o <- order(word, order_key, method = "radix")
    # Korean has unrelated pairs with no related cue (blank in that column)
    o <- o[!is.na(cue[o]) & nzchar(cue[o])]
    data.frame(word = word[o], cue = cue[o], target = make.unique(word[o]),
               # the row of trial_unique that holds this cue
               trial_unique = U$target_word_unique[o], combo = combo[o])
  }
  related <- number(U$cue_word_related, U$word_combo_related)
  unrelated <- number(U$cue_word_unrelated, U$word_combo_unrelated)
  i <- match(related$target, unrelated$target)
  pairs <- data.frame(word = related$word, spaml_target = related$target,
                      trial_unique_related = related$trial_unique,
                      trial_unique_unrelated = unrelated$trial_unique[i],
                      cue_related = related$cue, cue_unrelated = unrelated$cue[i],
                      word_combo_related = related$combo,
                      word_combo_unrelated = unrelated$combo[i])

  # similarities, from the vectors the Rmd saved. Those rows are pairs as
  # trial_unique has them, so each condition is looked up by its own cue
  emb <- dt(paste0(lang, "_embeddings.csv.gz"), encoding = "UTF-8", data.table = FALSE)
  find <- function(cue, column) {
    i <- match(paste(key(cue), key(pairs$word), sep = "\r"),
               paste(key(emb[[column]]), key(emb$word), sep = "\r"))
    if (anyNA(i)) {
      stop(sum(is.na(i)), " cue-target pairs are not in ", lang,
           "_embeddings.csv.gz -- rerun the embeddings")
    }
    i
  }
  r <- find(pairs$cue_related, "cue_related")
  u <- find(pairs$cue_unrelated, "cue_unrelated")
  context <- function(prefix, rows) as.matrix(emb[rows, startsWith(names(emb), prefix)])
  a <- context("context_related_", r)
  b <- context("context_unrelated_", u)
  pairs$cosine_related <- emb$cosine_related[r]
  pairs$cosine_unrelated <- emb$cosine_unrelated[u]
  pairs$embedding_cosine <- rowSums(a * b) / sqrt(rowSums(a^2) * rowSums(b^2))

  pairs$human_avgZ_prime <- NA_real_
  pairs$human_avgRT_prime <- NA_real_
  summary_file <- spaml_output(paste0("priming_data/", spaml, "_prime_summary.csv"))
  if (priming && file.exists(summary_file)) {
    S <- dt(summary_file, encoding = "UTF-8", data.table = FALSE)
    # which pairs SPAML showed, from its trial data
    shown <- character(0)
    changed <- c(fixes$corrected_word, utils::read.csv(paste0(stimuli, "word_corrections.csv"),
                                                       encoding = "UTF-8", colClasses = "character")$corrected_word)
    if (any(key(c(pairs$word, pairs$cue_related, pairs$cue_unrelated)) %in% key(changed))) {
      trials <- dt(sub("_summary\\.csv$", "_trials.csv", summary_file), encoding = "UTF-8",
                   select = c("cue_word", "target_word"), data.table = FALSE)
      shown <- unique(paste(key(trials$cue_word), key(trials$target_word), sep = "\r"))
    }
    # SPAML's spelling of each pair's target. A respelled word can now equal a
    # target that was always spelled that way ("belirtmek"), so the two are told
    # apart by the cue they were shown with
    spaml_word <- key(pairs$word)
    for (j in which(key(pairs$word) %in% key(fixes$corrected_word))) {
      cue <- key(pairs$cue_related[j])
      cue <- c(cue, key(fixes$spaml_word[key(fixes$corrected_word) == cue]))
      if (any(paste(cue, spaml_word[j], sep = "\r") %in% shown)) next
      for (old in key(fixes$spaml_word[key(fixes$corrected_word) == spaml_word[j]])) {
        if (any(paste(cue, old, sep = "\r") %in% shown)) {
          spaml_word[j] <- old
          break
        }
      }
    }
    # numbered as SPAML numbered repeated targets
    i <- match(make.unique(spaml_word), key(S$target_word_unique))
    pairs$human_avgZ_prime <- S$avgZ_prime[i]
    pairs$human_avgRT_prime <- S$avgRT_prime[i]
    # a pair with a word replaced here without carrying SPAML's data has none.
    # Cues are matched on what SPAML showed in that pair, because the new word
    # can also be a good cue of other pairs (br_pt "nojento"). The unrelated
    # cue counts too: a cue people did not take for a word distorts priming
    new <- utils::read.csv(paste0(stimuli, "word_corrections.csv"),
                           encoding = "UTF-8", colClasses = "character")
    new <- new[new$language == lang & new$carry_over_spaml_data != "TRUE", ]
    new_cue <- key(new$corrected_word)
    old_cue <- key(new$spaml_word)
    replaced <- key(pairs$word) %in% new_cue
    if (nrow(new) && any(key(c(pairs$cue_related, pairs$cue_unrelated)) %in% new_cue)) {
      target <- spaml_word
      for (cue in list(key(pairs$cue_related), key(pairs$cue_unrelated))) {
        for (k in seq_along(new_cue)) {
          replaced <- replaced | (cue %in% new_cue[k] &
                                    paste(old_cue[k], target, sep = "\r") %in% shown)
        }
      }
    }
    pairs$human_avgZ_prime[replaced] <- NA
    pairs$human_avgRT_prime[replaced] <- NA
  }

  utils::write.csv(pairs, paste0(lang, "_priming.csv"), row.names = FALSE,
                   fileEncoding = "UTF-8")
  message(lang, "_priming.csv: ", nrow(pairs), " pairs, ",
          sum(!is.na(pairs$human_avgZ_prime)), " with human priming")
  invisible(pairs)
}
