# Stimuli

This folder builds the word-level variables for each language and the word lists for new ratings.

## Run order

| Step | File | What it does | Main output |
|---|---|---|---|
| 01 | `01_subs_count.rmd` | Downloads the OpenSubtitles2024 text for a language and counts the words | `LANG/LANG_unigram_frequency.csv.gz` |
| 02 | `02_phonemizer.rmd` | Adds pronunciations to the counted words | `LANG/LANG_subs_phono.csv` |
| 03 | `03_diversity.rmd` | Computes semantic diversity from the subtitle text; it can take a long time | `LANG/LANG_semantic_diversity.csv` |
| 04 | `LANG/LANG.Rmd` | Combines the lexical variables, existing norms, priming and embeddings for one language | `LANG/LANG_variables_normed.csv` |
| 05 | `05_create_stimuli.ipynb` | Builds rating lists from the words that have not been normed, and new lists after collection starts. Only needed for paid samples | `LANG/TASK/TASK_list_N.csv` |

`LANG` stands for the language code, such as `en` or `uk`, and `TASK` for a rating task, such as `aoa` or `valence`.

Step 04 lives in each language's folder.

### Running several languages unattended

`run_new_languages.R` downloads the subtitles and runs steps 01 to 03 (and 04 where the script has been rewritten) for one language after another. From the project root:

```bash
Rscript 02-Stimuli/run_new_languages.R --check de fr es    # report only
caffeinate -i Rscript 02-Stimuli/run_new_languages.R de fr es
```

Finished steps are skipped on a rerun. If a step fails, the rest of that language is skipped and the next one starts (`--stop` stops everything instead). Logs and a summary go to `logs/`. Semantic diversity uses a sample of any corpus over 2.5 GB of text; the log says how much, and it should be reported.

### To do: semantic diversity sampling

Decided but not yet in the code (December 2026): sample the **same amount of text** in every language, about 2 GB, rather than the same percentage, and **top up rare words**.

- Corpora smaller than 2 GB are used in full. Larger ones are sampled to an exact fraction, replacing the current whole-number "1 chunk in N".
- Study words, including each word inside a phrase, with fewer than 5 passages in the sample get more passages from the rest of the corpus, until they have 5 or the text runs out.
- The extra passages are placed into the existing semantic space without rebuilding it, so other words' values don't change.
- `prop` is calculated from the sample only. A new column records the number of extra passages per word.
- A word with fewer than 2 passages anywhere keeps a blank `semd`, not 0.

Suggested methods wording, once built: "Semantic diversity was calculated from an approximately 2 GB random sample of each language's subtitle corpus. Study words appearing in fewer than 5 sampled passages were supplemented with passages from the remaining corpus."

### What's in a language folder

A finished language folder should contain:

| File | Made by | Contents |
|---|---|---|
| `LANG.Rmd` | | The step 04 script; knitting it also makes `LANG.html` |
| `LANG_unigram_frequency.csv.gz` | 01 | Word counts from the subtitles (`en` and `uk` have an uncompressed `.csv`) |
| `LANG_subs_phono.csv` | 02 | The counted words with pronunciations |
| `LANG_semantic_diversity.csv` | 03 | Semantic diversity values |
| `LANG_variables_normed.csv` | 04 | One row per word, with a TRUE/FALSE column for each rating task (`aoa`, `image`, `concrete`, `valence`, `arousal`, `familiar`). TRUE means no existing norm covers the word, so it still needs ratings. Step 05 reads this file |
| `LANG_embeddings.csv.gz` | 04 | Embeddings and related and unrelated cue-target cosines |
| `LANG_norm_sources.csv` | 04 | The existing norm datasets considered for each rating task, their coverage and whether they were excluded |
| `TASK/TASK_list_N.csv` | 05 | Rating lists, in one folder per task (paid samples only) |
| `LANG_completion_summary.csv` | `spaml2-private` | Progress of rating collection, which step 05 reads when making new lists |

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
