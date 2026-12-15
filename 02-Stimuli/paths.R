# Where the large, untracked data lives (subtitle dumps, etc.).
#
# Set RESEARCH_DATA_DIR in a gitignored .Renviron at the project root (copy
# .Renviron.example), e.g.
#   RESEARCH_DATA_DIR="/Volumes/Large Backup Backup/research-data"
# Restart R after editing it. The folder layout is described in the README
# at the top of that folder.
#
# If RESEARCH_DATA_DIR is not set, helpers fall back to the old local folders
# (e.g. 02-Stimuli/open_subs/), so a machine without the shared drive still
# works the way it did before.

research_data_dir <- function() {
  d <- Sys.getenv("RESEARCH_DATA_DIR", unset = "")
  if (!nzchar(d)) return(NULL)
  if (!dir.exists(d)) {
    stop("RESEARCH_DATA_DIR is set to '", d, "' but that folder does not ",
         "exist. Is the external drive connected?", call. = FALSE)
  }
  d
}

# OpenSubtitles2024 monolingual dumps: <root>/<lang_code>/<lang_code>.txt
# (plus the .txt.gz, and chunks/ made by 03_diversity.rmd)
subs_root <- function() {
  d <- research_data_dir()
  if (is.null(d)) "open_subs" else file.path(d, "open_subs")
}

# Shared data folders: item_data/, lab_data/, priming_data/, matched_stimuli/
# data_path("lab_data/Eilola2010.csv") -> <RESEARCH_DATA_DIR>/lab_data/Eilola2010.csv,
# or the old relative path (resolved from this folder) if it isn't set.
data_path <- function(...) {
  d <- research_data_dir()
  if (is.null(d)) file.path(...) else file.path(d, ...)
}

# Processed SPAML data (v1.0.2): spaml_output("item_data/ar_item_data.csv"),
# spaml_output("priming_data/ar_prime_summary.csv"). Files are flat inside
# item_data/, priming_data/, full_data/, participant_data/, trial_data/.
spaml_output <- function(...) data_path("spaml", "data_processing", "output_data", ...)

# Languages whose text is NOT the OpenSubtitles dump. The OPUS v2024 Hindi
# subtitle file is corrupted upstream (the vowel signs ा ि ी ो are mostly
# dropped), so Hindi uses CC-100 web text instead: <root>/cc100/hi/hi.txt
# (source https://data.statmt.org/cc-100/hi.txt.xz). Everything else is
# unchanged. corpus_dir("hi") is used by 01_subs_count, 02_phonemizer and
# 03_diversity so all three read the same text.
web_text_corpus <- c(hi = "cc100")

corpus_dir <- function(lang) {
  d <- research_data_dir()
  if (!is.null(d) && lang %in% names(web_text_corpus)) {
    return(file.path(d, web_text_corpus[[lang]], lang))
  }
  file.path(subs_root(), lang)
}

# rio::import() (data.table::fread) leaves a quote inside a quoted CSV field
# doubled, so Hebrew דנ"א comes back as דנ""א and matches nothing. Use this for
# files that hold words.
import_words <- function(...) {
  d <- rio::import(...)
  chr <- vapply(d, is.character, logical(1))
  d[chr] <- lapply(d[chr], gsub, pattern = '""', replacement = '"', fixed = TRUE)
  d
}

# Articles and pronouns joined to a word by an apostrophe are separate words:
# l'home -> l home, dona'm -> dona m, dell'isola -> dell isola. Without this the word's frequency misses
# those uses. Only languages listed here are changed; 01_subs_count and
# 03_diversity both use it. The pieces split off are function words.
elided_forms <- list(
  ca = list(before = c("l", "d", "s", "m", "n", "t"),        # l'home, d'or
            after = c("ls", "ns", "l", "m", "n", "s", "t")),  # dona'm, veure'ls
  # Italian elides only the first word (l'isola, c'è); the list is the prefixes
  # found before an apostrophe in the subtitles, without the English ones
  it = list(before = c("l", "un", "d", "c", "n", "m", "t", "s", "v", "ch", "gl",
                       "gliel", "all", "dall", "dell", "nell", "sull", "coll",
                       "quell", "quegl", "quest", "quel", "qual", "bell", "sant",
                       "tutt", "mezz", "anch", "neanch", "senz", "cos", "com",
                       "dov", "quand", "quant", "dev", "nient", "qualcos",
                       "qualcun", "nessun", "sott", "vent", "trent", "grand",
                       "brav", "pover", "prim"))
)

split_elided <- function(x, lang) {
  f <- elided_forms[[lang]]
  if (is.null(f)) return(x)
  alt <- function(v) paste(v, collapse = "|")
  x <- stringi::stri_replace_all_regex(
    x, paste0("(?<![\\p{L}\u00b7'\u2019])(", alt(f$before), ")['\u2019](?=\\p{L})"),
    "$1 ", case_insensitive = TRUE)
  if (is.null(f$after)) return(x)
  stringi::stri_replace_all_regex(
    x, paste0("(?<=\\p{L})['\u2019](", alt(f$after), ")(?![\\p{L}'\u2019])"),
    " $1", case_insensitive = TRUE)
}

# Lowercase as the counts, semantic diversity and norm matching need it. Three
# languages need more than plain lowercasing:
#   tr  I -> ı and İ -> i
#   ro  the cedilla letters ş ţ and the comma letters ș ț are both in use
#   sr  text is in both Cyrillic and Latin; everything is turned into Latin
lower_text <- function(x, lang) {
  x <- if (lang == "tr") stringi::stri_trans_tolower(x, locale = "tr") else
    stringi::stri_trans_tolower(x)
  if (lang == "ro") x <- chartr("\u015f\u0163", "\u0219\u021b", x)
  if (lang == "sr") {
    x <- stringi::stri_replace_all_fixed(x,
      strsplit("абвгдђежзијклљмнњопрстћуфхцчџш", "")[[1]],
      c("a","b","v","g","d","đ","e","ž","z","i","j","k","l","lj","m","n","nj",
        "o","p","r","s","t","ć","u","f","h","c","č","dž","š"),
      vectorize_all = FALSE)
  }
  x
}

# The trial list of a language. Some sit in a subfolder of another's, and the
# Brazilian list names its columns pt_cue, pt_target.
trials_path <- function(lang, final = "../01-Translation/04_final_languages") {
  folder <- c(br_pt = "pt/br_pt", zh = "zh/simplified", zh_hk = "zh/traditional")
  folder <- if (lang %in% names(folder)) folder[[lang]] else lang
  file.path(final, folder, paste0(lang, "_trials_final.csv"))
}
trials_prefix <- function(lang) if (lang == "br_pt") "pt" else lang

# language code for stopword lists, which have no regional versions
# stopwords-iso has no Serbian list; the Croatian one is the closest
stopword_lang <- function(lang) sub("^br_", "", sub("_hk$", "", sub("^sr$", "hr", lang)))
