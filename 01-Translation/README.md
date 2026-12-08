# Translation

This folder takes the stimuli from selection to finalized word pairs in each language.

| Folder | What happens there | Main output |
|---|---|---|
| [01_stimuli_selection](01_stimuli_selection/) | Choose English cue-target pairs | `final_selected_words.csv` |
| [02_stimuli_translation](02_stimuli_translation/) | Prepare translator files, then build trials from the returned translations | `LANG_trials_final.csv`, `LANG_matched.csv` |
| [03_translate_experiment](03_translate_experiment/) | Translate the experiment text and build priming stimulus files | `LANG_experiment.csv` |
| [04_final_languages](04_final_languages/) | One folder per language with its translation files and final lists | |
| [05_match_stimuli](05_match_stimuli/) | Line up stimuli across languages | `matched_stimuli.csv`, `LANG_trial_unique.csv` |

The `archive` folder holds older material (`translate_stimuli.ipynb`, `en_words.csv`).

`LANG` stands for the language code, such as `cs` or `uk`.

## Changes to the stimuli for this round

Some word lists are different from the lists used in the first round (SPAML). We found errors by checking dictionaries, subtitle text and how people answered in the first round. We corrected these errors for this round. We do not change the first round's files here. Its corrections will be in its next data release.

**All changes are in [word_corrections.csv](word_corrections.csv).** For each change it shows the language, version 1, the old item (`spaml_word`), version 2, the new item (`corrected_word`), the reason, and whether the old answers are also used for version 2 (`carry_over_spaml_data`: `TRUE` = yes, `FALSE` = no). The first round did not include Ukrainian. For Ukrainian, version 1 is an earlier list from this round. In October 2026 we replaced six Ukrainian words that few people recognised, and also changed замок (from "lock" to "castle", so "lock" is now засув). The new words match the Russian list of the first round. Two other words, мера and черевний, also had low scores (about 57-59% correct) but we did not change them.

**We may not collect data for all of the new items.** For some languages, the priming study was already finished in the first round. If you plan a new study with these stimuli, we suggest that you use version 2.

Types of changes:

- **Spelling mistakes**, including extra spaces and wrong or hidden characters. The meaning is the same, so we also use the old answers for version 2.
- **Wrong words.** For example, the Ukrainian list had дна ("of the bottom") but needed ДНК ("DNA"). We replaced these words and do not use the old answers for version 2.
- **Capital letters.** Names are now in lowercase (Spanish, Czech, Slovene), so that a capital letter does not give a clue about the item. Abbreviations keep capital letters (ADN, SIDA, VIH, NLP, ДНК, НЛО).
- **Nonwords.** We replaced some nonwords that had wrong characters or were real words. Priming scores use only pairs of real words, so these changes do not change the scores.

**Not decided yet:** [spaml_nonwords_under50.csv](spaml_nonwords_under50.csv) lists nonwords from the first round where fewer than half of the people answered "nonword". The column `real_word` shows the items that seem to be real words. The column `replace` shows the items we suggest to change. Speakers of these languages have not checked these columns, and we have not changed these nonwords yet.

**Study tracking:** an old item is not an error or a surprise. It is version 1 of an item we know about.

**When we process the data again** (this code is not written yet):

- If the old answers are **not** used for version 2 (`FALSE`), keep both items in the data. Mark them `version_1` and `version_2`. This is for words and nonwords.
- If the old answers **are** used for version 2 (`TRUE`), keep one item, with the new spelling.
- Some Ukrainian words were changed and later switched back. Answers collected for the correct word, before or after, belong together.

## 01_stimuli_selection

-   `stimuli_creation.Rmd`: shows how the stimuli were originally generated, as described in our pre-print. The process is also drawn in `selection_flowchart.drawio` and `selection_flowchart.png`.
-   `stimuli_options.xlsx`: all the languages we could use, with links to their *subs2vec* files and *udpipe* information.
-   `similarity/LANG_sims.csv`: output of `stimuli_creation.Rmd`, containing the top 10,000 words with the top 5 cosine values for each word, as a starting point for stimuli.
-   `translation_dict.csv`: those files combined into one list of potential cue-target pairs, loosely translated with Google Translate.
-   `finalstimuli_list.xlsx`: the English word pairs with the most overlap between languages. We tried to avoid using words twice and to avoid some direct orthographic forms, although this was not always possible.
-   `final_selected_words.csv`: the starting point for the final stimuli, with all available translations from English. These are not the experiment stimuli, because they had not yet been checked and fixed by translators.

### Subtitle and vector files

The subs2vec files are several GB and are not in the repository. As of June 2026, subs2vec requires a login to download them, so this part of the pipeline cannot be fully reproduced without credentials.

We had to build the files below ourselves. Place them here before running those chunks:

| Language | File | Location |
|---|---|---|
| Japanese | `ja_300_5_sg_wxd.csv` | `01_stimuli_selection/subs_vec/ja/` |
| Chinese Simplified | `zh_300_5_sg_wxd.csv` | `01_stimuli_selection/subs_vec/zh_cn/` |
| Chinese Traditional | `tw_300_5_sg_wxd.csv` | `01_stimuli_selection/subs_vec/zh_tw/` |
| Vietnamese (counts) | `vi.zip` | `01_stimuli_selection/subs_count/vi/` |
| Vietnamese (vectors) | `vi.zip` | `01_stimuli_selection/subs_vec/vi/` |

The CSV files are in word2vec style, with a `word` column followed by 300 embedding dimensions.

## 02_stimuli_translation

-   `final_selected_words.xlsx`: the selected words filled in with Google Translate, to give translators a starting point.
-   `01_translation_stimuli.Rmd`: creates the translator files for each language, saved in `04_final_languages/LANG/`. It makes Wuggy-like nonwords for most languages (Chinese samples nonwords from the Chinese Lexicon Project, `CLP.xlsx`) and first-pass trial pairings, which were later reorganized to control the cosine similarity of the unrelated pairs.
-   `hyphen/`: hyphenation rules used by the nonword algorithm, where available.
-   `02_finalize_stimuli.Rmd`: builds the lists shown to participants from the files translators returned. Cues, targets and nonwords are updated from the original translator list. Unrelated pairs start from the English pairings and are reshuffled until their cosine similarity is low. The related pairs and randomly shuffled nonword pairs complete the list. It writes `LANG_trials_final.csv` to `04_final_languages/LANG/` and `LANG_matched.csv` to `05_match_stimuli/matched_stimuli/`. The sections are in the order we added the languages, not alphabetical.

## 03_translate_experiment

-   `translate_experiment.ipynb`: translates the experiment text in `task_translation_template.xlsx` and saves `LANG_experiment.csv` into the language's folder. It also builds the priming stimulus files from `LANG_trials_final.csv`.

## 04_final_languages

Not every language folder has finished translations; some hold only the translator starting files. A folder may include:

| File | Contents |
|---|---|
| `LANG_translate.csv` | Original file given to translators |
| `LANG_fake_cues.csv`, `LANG_fake_targets.csv` | Statistics for the original nonwords (many nonwords changed during translation) |
| `LANG_translated.xlsx` | A step between the original and final translations, used in some languages when new nonwords were needed |
| `LANG_update.R` | Creates new nonwords when translators requested them |
| `LANG_translated_updated.xlsx` | The new nonwords combined with the earlier translations, returned to translators |
| `LANG_translated_final.xlsx` | Finalized translations from translators |
| `LANG_trials_final.csv` | Final trial list |
| `LANG_practice_trials.csv` | Practice trials |
| `LANG_experiment.csv` | Translated experiment text |
| `materials_LANG.docx` or `.pdf` | Translated materials |
| `consent_LANG.docx` or `.pdf` | Translated consent form |

Other files come from the translation teams or are used to create the final trials; see the code.

`LANG_cosine_original` in a trial list is the similarity of the two words when the pairs were chosen. For a word we changed later, it still describes the first word. The analysis files in `02-Stimuli` calculate new similarity values from the current words.

### Language variants and exceptions

-   **Chinese:** Simplified files are in `zh/simplified/` and Traditional (`zh_hk`) files in `zh/traditional/`.
-   **Portuguese:** European files are in `pt/` and Brazilian files, with the code `br_pt`, in `pt/br_pt/`.
-   **Spanish:** Argentinian consent and materials files in `es/` end in `_arg`.
-   **Korean:** there are two final trial files; see [ko_notes.md](04_final_languages/ko/ko_notes.md).
-   **Thai:** Thai could not go through the normal pipeline because udpipe and the other resources did not make it possible. A collaborator requested it, so we added it manually from the English translation. As a result, the finalize script reads `th_stimuli_final.xlsx` and `th_fake_final.xlsx`. `materials_th_corrections.docx` lists corrections to the materials. `th_model.Rmd` builds the Thai vector file (`matrix_with_labels.csv`) used for the Thai cosines.
-   **Greek:** `nonwords_fix.Rmd` records the accent corrections made to the nonwords after the main script. It is kept as a record rather than something to re-run.
-   **Ukrainian:** some words were replaced after data collection started; see [word_corrections.csv](word_corrections.csv).

### Corrections to words SPAML ran

[word_corrections.csv](word_corrections.csv) lists words that SPAML showed one way and that are spelled or entered differently here, for the next SPAML data release. Its `uk` rows are not for SPAML, which did not run Ukrainian. When `carry_over_spaml_data` is `TRUE`, the old SPAML data belongs with the corrected word. When it is `FALSE`, the old data should not be attached to the corrected word. The Hebrew entry `פראנורמלית` is a respelling to the standard form made on 2026-12-07; its collected data goes with the new spelling. Ukrainian replacements of other kinds are different words and are described above.

## 05_match_stimuli

-   `match_stimuli.Rmd`: combines the languages into `matched_stimuli.csv`.
-   `matched_stimuli/LANG_matched.csv`: each language's words and nonwords next to the English pairs, written by `02_finalize_stimuli.Rmd`.
-   `matched_stimuli/LANG_trial_unique.csv`: one row per target with its related and unrelated cues, used by the scripts in `02-Stimuli`.
-   `make_trial_unique.R`: creates that file for a new language once its `LANG_trials_final.csv` exists. From inside `05_match_stimuli`, run `Rscript make_trial_unique.R LANG`. It does not add the language to `matched_stimuli.csv`.

We did our best to keep file names consistent. Please let us know if you see any issues.
