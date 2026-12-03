# Download and decompress an OpenSubtitles2024 monolingual dump into the shared
# data folder, with progress printed as it goes.
#
#   Rscript download_subs.R en            (run from 02-Stimuli/)
#   Rscript download_subs.R zh zh_CN      (when OPUS uses a different code)
#   Rscript download_subs.R en > en.log 2>&1 &     then:  tail -f en.log
#
# Needs RESEARCH_DATA_DIR (see paths.R / .Renviron.example). Output goes to
#   <RESEARCH_DATA_DIR>/open_subs/<lang>/<lang>.txt.gz  and  <lang>.txt
# Safe to re-run: an interrupted download resumes (curl -C -), and finished
# steps are skipped.

source("paths.R")

args <- commandArgs(trailingOnly = TRUE)
lang <- if (length(args) >= 1) args[1] else "en"

if (is.null(research_data_dir())) {
  stop("RESEARCH_DATA_DIR is not set; copy .Renviron.example to .Renviron ",
       "and run from this folder so R picks it up.")
}

dir <- file.path(subs_root(), lang)
dir.create(dir, recursive = TRUE, showWarnings = FALSE)
gz <- file.path(dir, paste0(lang, ".txt.gz"))
txt <- file.path(dir, paste0(lang, ".txt"))
opus <- if (length(args) >= 2) args[2] else lang
url <- paste0("https://object.pouta.csc.fi/OPUS-OpenSubtitles/v2024/mono/",
              opus, ".txt.gz")

say <- function(...) cat(format(Sys.time(), "%H:%M:%S"), "-", ..., "\n")
gb <- function(x) sprintf("%.2f GB", x / 1e9)

# ---- 1. download (resumable) ------------------------------------------------
head <- system2("curl", c("-sIL", shQuote(url)), stdout = TRUE)
total <- suppressWarnings(as.numeric(sub(
  "(?i)^content-length:\\s*", "",
  tail(grep("(?i)^content-length:", head, value = TRUE, perl = TRUE), 1),
  perl = TRUE)))
if (is.na(total)) stop("Could not read file size from ", url, " -- check the language code.")

if (file.exists(gz) && file.size(gz) == total) {
  say("download already complete:", gb(total))
} else {
  say("downloading", url, "(", gb(total), ")")
  # curl prints its own progress line (percent, speed, time left)
  status <- system2("curl", c("-L", "-C", "-", "--fail", "--progress-bar",
                              "-o", shQuote(gz), shQuote(url)))
  if (status != 0) stop("curl failed (exit ", status, "); re-run to resume.")
  if (file.size(gz) != total) stop("Size mismatch after download: ", file.size(gz), " vs ", total)
  say("download complete:", gb(file.size(gz)))
}

# ---- 2. decompress (progress = bytes written so far) -----------------------
if (file.exists(txt) && !file.exists(paste0(txt, ".partial"))) {
  say("already decompressed:", gb(file.size(txt)))
} else {
  part <- paste0(txt, ".partial")
  say("decompressing to", part)
  ok <- paste0(part, ".ok")  # only written if gzip finishes cleanly
  unlink(ok)
  system2("sh", c("-c", shQuote(sprintf("(gzip -dc %s > %s && touch %s) &",
                                        shQuote(gz), shQuote(part), shQuote(ok)))))
  Sys.sleep(5)
  repeat {
    running <- length(system2("pgrep", c("-f", shQuote(paste0("gzip -dc ", gz))), stdout = TRUE)) > 0
    say("decompressed so far:", gb(file.size(part)))
    if (!running) break
    Sys.sleep(30)
  }
  Sys.sleep(2)
  if (!file.exists(ok)) stop("Decompression failed (disk full?); re-run to retry.")
  unlink(ok)
  file.rename(part, txt)
  say("done:", txt, "(", gb(file.size(txt)), ")")
}
