# Runs the unattended stimulus steps for one language after another, e.g.
# overnight. Run from the project root:
#
#   Rscript 02-Stimuli/run_new_languages.R --check de fr es    # only check
#   caffeinate -i Rscript 02-Stimuli/run_new_languages.R de fr es
#
# Steps, in order, for each language:
#   download     subtitle text            (download_subs.R)
#   counts       word frequencies         (01_subs_count.rmd)
#   phonemes     pronunciations           (02_phonemizer.rmd)
#   diversity    semantic diversity       (03_diversity.rmd)
#   combine      <lang>/<lang>.Rmd        only for rewritten scripts
#
# A step whose output already exists is skipped, so rerunning picks up where it
# stopped. If a step fails, the rest of that language is skipped and the next
# language starts.
#
# Options
#   --check   report problems and what would run; run nothing
#   --stop    stop everything at the first failure
#   --redo    run steps again even if their output exists
#
# Logs: 02-Stimuli/logs/<start time>/

# languages whose <lang>.Rmd has been rewritten; add each one as it is done
ready_to_combine <- c("af", "bg", "br_pt", "ca", "en", "et", "eu", "gl", "it", "ja", "ko", "nl", "no", "pl", "pt", "ro", "ru", "sk", "sl", "sr", "tr", "uk",
                      "hr", "hy", "id", "lt", "lv", "sv", "ur", "th",
                      "ta", "vi", "zh", "zh_hk",
                      "ar", "cs", "da", "de", "el", "es", "fa", "fi", "fr", "he", "hi", "hu")

# where the folder code differs from the OPUS or espeak-ng code
opus_codes <- c(br_pt = "pt_BR", zh = "zh_CN", zh_hk = "zh_TW")  # zh_hk: traditional script
espeak_codes <- c(en = "en-us", fr = "fr-fr", no = "nb", br_pt = "pt-br",
                  zh = "cmn", zh_hk = "cmn",
                  gl = "es")  # no Galician voice in espeak-ng; see gl/gl.Rmd

args <- commandArgs(trailingOnly = TRUE)
flags <- args[startsWith(args, "--")]
langs <- setdiff(args, flags)
unknown <- setdiff(flags, c("--check", "--stop", "--redo"))
if (length(unknown)) stop("Unknown option: ", paste(unknown, collapse = " "))
if (!length(langs)) stop("Give at least one language code, e.g. de fr")
check_only <- "--check" %in% flags
redo <- "--redo" %in% flags

if (!dir.exists("02-Stimuli")) stop("Run this from the ML-One-Network project root.")
root <- getwd()
stim <- file.path(root, "02-Stimuli")
if (!nzchar(Sys.getenv("RESEARCH_DATA_DIR")) && file.exists(".Renviron")) readRenviron(".Renviron")
source(file.path(stim, "paths.R"))

opus_code <- function(l) if (l %in% names(opus_codes)) opus_codes[[l]] else l
espeak_code <- function(l) if (l %in% names(espeak_codes)) espeak_codes[[l]] else l
corpus_dir <- function(l) {
  d <- subs_root()
  if (!startsWith(d, "/")) d <- file.path(stim, d)
  file.path(d, l)
}
out_file <- function(l, name) file.path(stim, l, paste0(l, "_", name))
trials_file <- function(l) {
  trials_path(l, file.path(root, "01-Translation", "04_final_languages"))
}

outputs <- list(
  download  = function(l) file.path(corpus_dir(l), paste0(l, ".txt")),
  counts    = function(l) {
    # languages counted earlier have an uncompressed file
    f <- out_file(l, "unigram_frequency.csv.gz")
    old <- sub("\\.gz$", "", f)
    if (!file.exists(f) && file.exists(old)) old else f
  },
  phonemes  = function(l) out_file(l, "subs_phono.csv"),
  diversity = function(l) out_file(l, "semantic_diversity.csv"),
  combine   = function(l) out_file(l, "variables_normed.csv")
)

# why a step cannot run, or NULL
blocker <- function(step, l) {
  if (step == "phonemes") {
    voices <- sub("^\\s*\\S+\\s+(\\S+).*$", "\\1",
                  system2("espeak-ng", "--voices", stdout = TRUE)[-1])
    if (!espeak_code(l) %in% voices) return(paste("espeak-ng has no voice", espeak_code(l)))
  }
  if (step %in% c("diversity", "combine") && !file.exists(trials_file(l))) {
    return(paste("no", basename(trials_file(l))))
  }
  if (step == "combine" && !l %in% ready_to_combine) {
    return(paste0(l, "/", l, ".Rmd has not been rewritten yet"))
  }
  NULL
}

done <- function(step, l) {
  if (redo && step != "download") return(FALSE)
  f <- outputs[[step]](l)
  file.exists(f) && !(step == "download" && file.exists(paste0(f, ".partial")))
}

# ── checks that apply to every language ──────────────────────────────────────

problems <- character()
data_ok <- tryCatch({ subs_root(); TRUE }, error = function(e) {
  problems <<- c(problems, conditionMessage(e)); FALSE
})
needed <- c("rmarkdown", "readr", "stringi", "data.table", "dplyr", "tidyr", "rio",
            "reticulate", "quanteda", "Matrix", "stopwords", "irlba")
missing <- needed[!vapply(needed, requireNamespace, logical(1), quietly = TRUE)]
if (length(missing)) problems <- c(problems, paste("missing R packages:", paste(missing, collapse = ", ")))
if (!length(missing) && !rmarkdown::pandoc_available()) problems <- c(problems, "pandoc not found")
if (!nzchar(Sys.which("espeak-ng"))) problems <- c(problems, "espeak-ng not installed")
if (!file.exists(file.path(stim, ".env"))) problems <- c(problems, "02-Stimuli/.env is missing (espeak paths)")
bad <- langs[!dir.exists(file.path(stim, langs))]
if (length(bad)) problems <- c(problems, paste("no folder in 02-Stimuli for:", paste(bad, collapse = ", ")))
if (length(problems)) {
  cat("Fix these first:\n", paste0("  - ", problems, "\n"), sep = "")
  quit(status = 1)
}

cat("Plan (data folder:", subs_root(), ")\n")
for (l in langs) {
  cat(" ", l, "\n")
  for (step in names(outputs)) {
    why <- blocker(step, l)
    state <- if (done(step, l)) "done already" else if (!is.null(why)) paste("cannot run:", why) else "will run"
    cat(sprintf("    %-10s %s\n", step, state))
  }
}
space_dir <- if (dir.exists(subs_root())) subs_root() else dirname(subs_root())
if (!dir.exists(space_dir)) space_dir <- stim
free <- system2("df", c("-k", shQuote(space_dir)), stdout = TRUE)
free <- as.numeric(strsplit(trimws(free[length(free)]), "\\s+")[[1]][4]) / 1024^2
cat(sprintf("Free space in the data folder: %.0f GB (a large language can need 30 GB)\n", free))
if (check_only) quit(status = 0)

# ── run ──────────────────────────────────────────────────────────────────────

log_dir <- file.path(stim, "logs", format(Sys.time(), "%Y-%m-%d_%H%M"))
dir.create(log_dir, recursive = TRUE, showWarnings = FALSE)

# each step gets a fresh R process, so memory is released between steps
rscript <- function(code_args, log, env = character(), wd = root) {
  old <- setwd(wd)
  on.exit(setwd(old))
  system2(file.path(R.home("bin"), "Rscript"), code_args, stdout = log, stderr = log, env = env)
}

knit <- function(rmd, l, log) {
  expr <- sprintf("rmarkdown::render(%s, output_file = %s, output_dir = %s, envir = new.env())",
                  deparse(rmd), deparse(paste0(l, "_", sub("[.][Rr]md$", "", basename(rmd)), ".html")),
                  deparse(log_dir))
  rscript(c("-e", shQuote(expr)), log,
          env = c(paste0("SPAML_LANG=", l), paste0("SPAML_ESPEAK=", espeak_code(l))))
}

run_step <- function(step, l, log) {
  switch(step,
    download = {
      # run from 02-Stimuli, with the project library
      Sys.setenv(R_LIBS = paste(.libPaths(), collapse = .Platform$path.sep))
      rscript(c("download_subs.R", l, opus_code(l)), log, wd = stim)
    },
    counts    = knit(file.path(stim, "01_subs_count.rmd"), l, log),
    phonemes  = knit(file.path(stim, "02_phonemizer.rmd"), l, log),
    diversity = knit(file.path(stim, "03_diversity.rmd"), l, log),
    combine   = knit(file.path(stim, l, paste0(l, ".Rmd")), l, log))
}

results <- data.frame()
record <- function(l, step, status, minutes = NA, note = "") {
  results <<- rbind(results, data.frame(language = l, step = step, status = status,
                                        minutes = minutes, note = note))
  utils::write.csv(results, file.path(log_dir, "summary.csv"), row.names = FALSE)
  cat(sprintf("%s  %-6s %-10s %s %s\n", format(Sys.time(), "%H:%M"), l, step, status, note))
}

failed <- FALSE
for (l in langs) {
  for (step in names(outputs)) {
    if (done(step, l)) { record(l, step, "skipped", note = "output exists"); next }
    why <- blocker(step, l)
    if (!is.null(why)) {
      record(l, step, "not run", note = why)
      # later steps need the corpus; the others do not depend on each other
      if (step == "download") break else next
    }
    log <- file.path(log_dir, paste0(l, "_", step, ".log"))
    cat(sprintf("%s  %-6s %-10s started (log: %s)\n", format(Sys.time(), "%H:%M"), l, step, log))
    start <- Sys.time()
    status <- tryCatch(run_step(step, l, log), error = function(e) {
      cat(conditionMessage(e), "\n", file = log, append = TRUE); 1L
    })
    minutes <- round(as.numeric(difftime(Sys.time(), start, units = "mins")), 1)
    if (status == 0 && file.exists(outputs[[step]](l))) {
      record(l, step, "ok", minutes)
    } else {
      record(l, step, "FAILED", minutes, paste("see", basename(log)))
      cat(paste0("    ", utils::tail(readLines(log, warn = FALSE), 8)), sep = "\n")
      failed <- TRUE
      break
    }
  }
  if (failed && "--stop" %in% flags) break
}

cat("\n")
print(results, row.names = FALSE)
cat("\nLogs and summary:", log_dir, "\n")
quit(status = as.integer(failed))
