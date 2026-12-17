# Stimuli

This folder builds the word-level variables for each language and the word lists for new ratings.

## Run order

| Step | File | What it does | Main output |
|---|---|---|---|
| 01 | `01_subs_count.rmd` | Downloads the OpenSubtitles2024 text for a language and counts the words | `LANG/LANG_unigram_frequency.csv.gz` |
| 02 | `02_phonemizer.rmd` | Adds pronunciations to the counted words | `LANG/LANG_subs_phono.csv` |
| 03 | `03_diversity.rmd` | Computes semantic diversity from the subtitle text; it can take a long time | `LANG/LANG_semantic_diversity.csv` |
| 04 | `LANG/LANG.Rmd` | Combines the lexical variables, existing norms, priming and embeddings for one language | `LANG/LANG_variables_normed.csv`, `LANG/LANG_lexical.csv` (calculated variables only), `LANG/LANG_priming.csv` (one row per pair) |
| 05 | `05_create_stimuli.ipynb` | Builds rating lists from the words that have not been normed, and new lists after collection starts. Only needed for paid samples | `LANG/TASK/TASK_list_N.csv` |

`LANG` stands for the language code, such as `en` or `uk`, and `TASK` for a rating task, such as `aoa` or `valence`.

Step 04 lives in each language's folder.

### Running several languages unattended

`run_new_languages.R` downloads the subtitles and runs steps 01 to 03 (and 04 where the script has been rewritten) for one language after another. From the project root:

```bash
Rscript 02-Stimuli/run_new_languages.R --check de fr es    # report only
caffeinate -i Rscript 02-Stimuli/run_new_languages.R de fr es
```

Finished steps are skipped on a rerun. If a step fails, the rest of that language is skipped and the next one starts (`--stop` stops everything instead). Logs and a summary go to `logs/`. Semantic diversity uses a 2 GB sample of any corpus larger than that; the log says how much, and it should be reported.

### Semantic diversity sampling and top-up

Every language gets about the same amount of text, 2 GB, so the same amount of text goes into each language's semantic space (December 2026).

- A corpus smaller than 2 GB is used in full. A larger one is cut into 100,000-line chunks and sampled to exactly 2 GB, spread evenly through the file (the log says what share was kept).
- Study words, including each word inside a phrase, with fewer than 5 passages in the sample get more passages from the rest of the corpus, until they have 5 or the text runs out. Each extra passage is up to 1,000 tokens around one occurrence, made the same way as the sampled ones, with at most one per word per chunk.
- The extra passages are placed into the existing semantic space without rebuilding it, so other words' values don't change.
- `context_prop` is the proportion of sampled passages that contain the word, calculated from the sample only. The `extra_passages` column of `LANG_semantic_diversity.csv` records the number of extra passages per word.

### Backup text for rare words

If a word still has fewer than 2 subtitle passages after the top-up, `03_diversity.rmd` adds passages from `LANG/LANG_second_corpus.csv` and places them in the same semantic space. Step 03 runs `03_second_corpus.py` itself to collect them from Wikipedia, Wiktionary, and Wikisource. For that then still need more examples for diversity calculation, `03_cc100_passages.py` takes passages from CC-100 web text. Run it by hand, only when needed, and then run step 03 again. The file records the source of every passage, and can also hold words that ended up not needing it.

These study words use backup text for `semd` (December 2026):

| Language | Word | Word count in subtitles | Backup source |
|---|---|---|---|
| Greek | κινδυνώδης | 0 | Wikipedia, Wiktionary |
| Greek | ανένδυτος | 0 | CC-100 (3 passages) |
| Greek | προκύπτω | 1 | Wiktionary |
| Hungarian | orkesztra | 2 | Wikipedia |
| Hungarian | tanújel | 1 | Wikipedia, Wiktionary |
| Ukrainian | детермінація | 0 | Wikipedia |
| Ukrainian | неправедність | 0 | Wikipedia |
| Ukrainian | обладнувати | 0 | Wikipedia |
| Ukrainian | образливість | 0 | Wikipedia |
| Ukrainian | кесар | 1 | Wikipedia |

Their frequency and `context_prop` still come from the subtitles only. Values based on backup text describe more formal writing than the others, so check whether results change without these words.

### Words that borrow from a standard spelling

Some words are shown in a spelling the subtitles rarely or never use (vowel marks in Hebrew and Farsi, лопатись in Ukrainian). `LANG/LANG_stand_ins.csv` lists them with the standard spelling their frequency and semantic diversity are taken from.

### Word frequency

In `LANG_lexical.csv`:

- `unigram_freq` is the raw count of the word in the corpus.
- `corpus_tokens` is the total number of words counted in the whole corpus (tokens with at least one letter), not the 2 GB sample used for diversity.
- `freq_per_million` is `unigram_freq / corpus_tokens * 1,000,000`. Use this to compare languages.

### Apostrophes in Catalan and Italian

Catalan joins articles and pronouns to words with an apostrophe (`l'home`, `d'or`, `dona'm`). These are split into two words before counting and before semantic diversity, so the word keeps all its uses (`split_elided()` in `paths.R`). Italian is split the same way for elided first words (`l'isola`, `dell'acqua`, `c'è`). French elides too but is not split yet.

### Turkish, Romanian and Serbian

`lower_text()` in `paths.R` lowercases them for the counts, semantic diversity and norm matching: Turkish with its own I/ı and İ/i, Romanian with the cedilla and comma forms of ș and ț joined, and Serbian with Cyrillic turned into Latin, since both scripts are used in the text and the norms are in Latin. Serbian function words come from the Croatian stopword list.

### Japanese

Japanese is written without spaces, so `ja_text.py` handles its text for steps 01 to 03. Thai is also written without spaces; ICU cuts it into words, and `th_text.R` adds the study words that ICU cuts into pieces (ห้องสมุด) as one unit, for steps 01 to 03.

- Text is cut into pieces by `fugashi` (MeCab, unidic-lite), the same way in 01 and 03.
- A study word cut into several pieces (お金) is also counted as one unit wherever whole pieces spell it. The pieces are still counted, so other words don't change. The unit counts are in `ja/ja_unit_counts.csv`; step 02 adds them to the word's frequency.
- Only the form shown in the trials is counted, not other conjugations.
- espeak-ng can't read kanji, so step 02 pronounces each word's kana reading. Readings are automatic; corrections go in `ja/ja_readings.csv`, and `ja/ja_readings_check.csv` lists the study words' readings for checking by a speaker.
- If a real word changes, run 01 again as well as 02 and 03.
- The rare-word top-up does not handle Japanese. It isn't needed, because the subtitle file (about 0.1 GB) is used in full.

### Hindi uses web text, not subtitles

The OPUS OpenSubtitles v2024 Hindi file is corrupted upstream: the vowel signs ा ि ी ो are mostly missing, so common words are misspelled (our download is byte-identical to the server's file). Hindi is therefore counted, phonemized and semantically modelled from CC-100 web text (`cc100/hi/hi.txt` in the shared data folder, <https://data.statmt.org/cc-100/hi.txt.xz>, downloaded 2026-12-07). `paths.R` `corpus_dir()` is the one place that picks the corpus per language, and all three steps use it. Frequencies and diversity for Hindi therefore describe web text (news, forums, Wikipedia-like prose), not spoken-style subtitle language, and should be described that way in methods. The sampling rules above apply unchanged. `run_new_languages.R` defines its own `corpus_dir()` that only knows `open_subs`; for Hindi, run the three steps directly with `SPAML_LANG=hi`.

### What's in a language folder

A finished language folder should contain:

| File | Made by | Contents |
|---|---|---|
| `LANG.Rmd` | | The step 04 script; knitting it also makes `LANG.html` |
| `LANG_unigram_frequency.csv.gz` | 01 | Word counts from the subtitles (`en` and `uk` have an uncompressed `.csv`) |
| `LANG_subs_phono.csv` | 02 | The counted words with pronunciations |
| `LANG_semantic_diversity.csv` | 03 | Semantic diversity values |
| `LANG_variables_normed.csv` | 04 | One row per word, with a TRUE/FALSE column for each rating task (`aoa`, `image`, `concrete`, `valence`, `arousal`, `familiar`). TRUE means no existing norm covers the word, so it still needs ratings. Step 05 reads this file |
| `LANG_lexical.csv` | 04 | One row per word with only the values we calculated: length, frequency, pronunciation, neighbors, semantic diversity |
| `LANG_embeddings.csv.gz` | 04 | Embeddings and related and unrelated cue-target cosines |
| `LANG_priming.csv` | 04 | One row per related/unrelated pair (1,000): cue-target cosines, `embedding_cosine` and human priming |
| `LANG_norm_sources.csv` | 04 | The existing norm datasets considered for each rating task, their coverage and whether they were excluded |
| `TASK/TASK_list_N.csv` | 05 | Rating lists, in one folder per task (paid samples only) |
| `LANG_completion_summary.csv` | `spaml2-private` | Progress of rating collection, which step 05 reads when making new lists |

Some folders also have:

| File | Made by | Contents |
|---|---|---|
| `LANG_second_corpus.csv` | `03_second_corpus.py`, `03_cc100_passages.py` | Backup text for rare words, with the source of each passage (see "Backup text for rare words") |
| `LANG_stand_ins.csv` | by hand | Words that take their values from a standard spelling, and why |

## Priming by pair

`LANG_priming.csv` is written by `priming_file.R`, called at the end of each
`LANG.Rmd`. Some words are the target in two pairs, so priming is kept by pair
and is not joined onto the word-level files. `LANG_lexical.csv` stays one row
per word.

Columns that identify a row:

| Column | What it is |
|---|---|
| `word` | the target word |
| `spaml_target` | its name in SPAML's published `LANG_prime_summary.csv`; the priming scores are that row's |
| `trial_unique_related`, `trial_unique_unrelated` | the `target_word_unique` row of `LANG_trial_unique.csv` holding each cue |
| `cue_related`, `cue_unrelated` | the two cues |
| `word_combo_related`, `word_combo_unrelated` | cue and target joined, the code used in the trial files |

SPAML numbers a repeated target (`word`, `word.1`) by cue in character-code
order, which is not the dictionary order of `LANG_trial_unique.csv`, so these
names can differ for targets with accented or capitalized cues.

Blank priming means no SPAML data for that language or pair, or priming not yet
finished (fa, fi, he, hi).

## Getting a language ready for the tasks

Do these in order before building studies in `03-Tasks`.

**In `01-Translation`:**

- `LANG_trials_final.csv` and `LANG_practice_trials.csv` are the final lists. Make corrections directly in these files, and record them in `word_corrections.csv`.
- If a real word changes, also change it in the `05_match_stimuli` files.
- `LANG_experiment.csv` (the text people see in the study) is needed to build any study. It is made in `03_translate_experiment`.
- **Do not run `02_finalize_stimuli.Rmd` again for a language with corrections.** It builds the trial lists from the translators' first files, so the corrections would be lost.

**In this folder:**

| Step | Run it again when | Time |
|---|---|---|
| `01_subs_count.rmd` | The subtitle text changes | |
| `02_phonemizer.rmd` | A real word changes | about 10 minutes |
| `03_diversity.rmd` | A real word changes | 1 to 2 hours |
| `03_cc100_passages.py` by hand, then step 03 | A word still has no `semd` value after step 03 | |
| `LANG/LANG.Rmd` | After any step above | about 10 minutes |
| `05_create_stimuli.ipynb` | Only for paid samples | |

A change to a nonword needs none of these steps, because they use only the pairs of real words.

## Other files

-   `functions.r`: functions used by the scripts, such as neighborhood measures, Levenshtein distances, semantic diversity and embeddings.
-   `paths.R`: finds the shared data folder.
-   `download_subs.R`: downloads a subtitle file with progress shown, run from this folder as `Rscript download_subs.R en`.
-   `lab_variables_target_means.csv`: lists the word and variable columns in the existing lab norm datasets.

## Shared data folder

The subtitle text, lab norms and SPAML results are too large for the repository. Copy `.Renviron.example` in the project root to `.Renviron`, set `RESEARCH_DATA_DIR` to the shared data folder, and restart R. See the [main README](../README.md) for details.

## Inputs from other folders

-   Final trial lists: `01-Translation/04_final_languages/LANG/LANG_trials_final.csv`
-   Unique target lists: `01-Translation/05_match_stimuli/matched_stimuli/LANG_trial_unique.csv`
