# Translation

This folder takes the stimuli from the English word pairs to the final word pairs in each language. It also holds the translated experiment text.

| Folder | What happens there | Main output |
|---|---|---|
| [01_stimuli_selection](01_stimuli_selection/) | Choose the English cue-target pairs | `final_selected_words.csv` |
| [02_stimuli_translation](02_stimuli_translation/) | Make the translator files, then build the trials from the translations | `LANG_trials_final.csv`, `LANG_matched.csv` |
| [03_translate_experiment](03_translate_experiment/) | Translate the experiment text | `LANG_experiment.csv` |
| [04_final_languages](04_final_languages/) | One folder per language, with its translation files and final lists | |
| [05_match_stimuli](05_match_stimuli/) | Line up the stimuli across languages | `matched_stimuli.csv`, `LANG_trial_unique.csv` |

`LANG` stands for the language code, such as `cs` or `uk`.

There are two kinds of language:

- **Languages from the first round (SPAML).** Translators corrected the words and nonwords. The trials were then built in `02_finalize_stimuli.Rmd`.
- **Languages SPAML did not run:** af, bg, ca, et, eu, gl, hr, hy, id, lt, lv, sv, ta and vi. They are prepared with the scripts described in [Languages SPAML did not run](#languages-spaml-did-not-run).

## 01_stimuli_selection

-   `stimuli_creation.Rmd`: shows how the stimuli were first made, as described in our pre-print. The process is also drawn in `selection_flowchart.drawio` and `selection_flowchart.png`.
-   `stimuli_options.xlsx`: all the languages we could use, with links to their *subs2vec* files and *udpipe* information.
-   `similarity/LANG_sims.csv`: the output of `stimuli_creation.Rmd`. It has the top 10,000 words, each with its 5 highest cosine values, as a starting point for the stimuli.
-   `translation_dict.csv`: those files combined into one list of possible cue-target pairs, roughly translated with Google Translate.
-   `finalstimuli_list.xlsx`: the English word pairs with the most overlap between languages. We tried not to use a word twice and to avoid some pairs that look alike, but this was not always possible.
-   `final_selected_words.csv`: the starting point for the final stimuli, with all available translations from English. These are not the experiment stimuli, because translators had not yet checked them.

### Subtitle and vector files

The subs2vec files are several GB and are not in the repository. As of June 2026, subs2vec requires a login to download them, so this part cannot be fully reproduced without an account.

We built the files below ourselves. Put them here before running those chunks:

| Language | File | Location |
|---|---|---|
| Japanese | `ja_300_5_sg_wxd.csv` | `01_stimuli_selection/subs_vec/ja/` |
| Chinese Simplified | `zh_300_5_sg_wxd.csv` | `01_stimuli_selection/subs_vec/zh_cn/` |
| Chinese Traditional | `tw_300_5_sg_wxd.csv` | `01_stimuli_selection/subs_vec/zh_tw/` |
| Vietnamese (counts) | `vi.zip` | `01_stimuli_selection/subs_count/vi/` |
| Vietnamese (vectors) | `vi.zip` | `01_stimuli_selection/subs_vec/vi/` |

The CSV files are in word2vec format: a `word` column, then 300 embedding dimensions.

## 02_stimuli_translation

-   `final_selected_words.xlsx`: the selected words filled in with Google Translate, as a starting point for translators.
-   `01_translation_stimuli.Rmd`: makes each language's translator file in `04_final_languages/LANG/`. It makes Wuggy-like nonwords for most languages. For Chinese it takes nonwords from the Chinese Lexicon Project, `CLP.xlsx`. It also makes first-pass trial pairings; the unrelated pairs were later changed to control their cosine similarity.
-   `hyphen/`: the hyphenation rules the nonword method uses, where they exist.
-   `02_finalize_stimuli.Rmd`: builds the lists shown to participants from the translated files.
    -   Cues, targets and nonwords are updated from the translator list.
    -   Unrelated pairs start from the English pairings and are reshuffled until their cosine similarity is low.
    -   Related pairs and randomly shuffled nonword pairs complete the list.

    It writes `LANG_trials_final.csv` to `04_final_languages/LANG/` and `LANG_matched.csv` to `05_match_stimuli/matched_stimuli/`. Its sections are in the order we added the languages, not in alphabetical order.
-   `new_language/`: scripts for languages SPAML did not run (see [below](#languages-spaml-did-not-run)):
    -   `apply_edits.py`: applies the word corrections.
    -   `make_fakes.R`: makes the nonwords. It uses `get_fake.R` for the candidates and `fake_checks.R` for the checks.
    -   `language_config.csv`: each language's hyphenation file, dictionary, and vowel list.

## 03_translate_experiment

-   `task_translation_template.xlsx`: every English string in the experiment pages, in alphabetical order. The BeSample lines appear only in studies that recruit through BeSample.
-   `check_experiment.py`: checks a translated `LANG_experiment.csv` against the template, and fixes its apostrophes.

These files were used together with Claude (Opus 5.5) to translate the experiment text into `LANG_experiment.csv` in each language's folder, with a back-translation for review by a native speaker. 

## 04_final_languages

Not every language folder is finished. Some hold only the translator file. A folder may include:

| File | Contents |
|---|---|
| `LANG_translate.csv` | Original file given to translators |
| `LANG_fake_cues.csv`, `LANG_fake_targets.csv` | Statistics for the original nonwords; many nonwords changed later |
| `LANG_translated.xlsx` | A step between the original and final translations, used when new nonwords were needed |
| `LANG_update.R` | Makes new nonwords when translators asked for them |
| `LANG_translated_updated.xlsx` | The new nonwords combined with the earlier translations, sent back to translators |
| `LANG_translated_final.xlsx` | Final translations |
| `LANG_edits.py` | Word corrections; see [Languages SPAML did not run](#languages-spaml-did-not-run) |
| `LANG_fake_blocklist.txt` | Words not allowed as nonwords; see [Languages SPAML did not run](#languages-spaml-did-not-run) |
| `dictionary/` | The LibreOffice spelling dictionary used to check nonwords. These files keep their own licence (see the README file in the folder), not this repository's MIT licence |
| `LANG_trials_final.csv` | Final trial list |
| `LANG_practice_trials.csv` | Practice trials |
| `LANG_experiment.csv` | Translated experiment text |
| `materials_LANG.docx` or `.pdf` | Translated materials |
| `consent_LANG.docx` or `.pdf` | Translated consent form |

Other files come from the translation teams or are used to make the final trials; see the code.

In a trial list, `LANG_cosine_original` is the similarity of the two words when the pairs were chosen. If a word was changed later, the value still describes the first word. The analysis files in `02-Stimuli` calculate new values from the current words.

### Language variants and exceptions

-   **Chinese:** Simplified files are in `zh/simplified/`, and Traditional (`zh_hk`) files are in `zh/traditional/`.
-   **Greek:** `nonwords_fix.Rmd` records the accent corrections made to the nonwords after the main script. It is a record, not something to run again.
-   **Korean:** there are two final trial files; see [ko_notes.md](04_final_languages/ko/ko_notes.md).
-   **Portuguese:** European files are in `pt/`, and Brazilian files (code `br_pt`) are in `pt/br_pt/`.
-   **Spanish:** the Argentinian consent and materials files in `es/` end in `_arg`.
-   **Thai:** udpipe and the other resources did not support Thai, so it could not go through the normal pipeline. A collaborator asked for it, so we added it by hand from the English translation. The finalize script therefore reads `th_stimuli_final.xlsx` and `th_fake_final.xlsx`. `materials_th_corrections.docx` lists corrections to the materials. `th_model.Rmd` builds the Thai vector file (`matrix_with_labels.csv`) used for the Thai cosines.
-   **Ukrainian:** some words were replaced after data collection started; see [Changes to the stimuli](#changes-to-the-stimuli-for-this-round).

## 05_match_stimuli

-   `match_stimuli.Rmd`: combines the languages into `matched_stimuli.csv`. It runs four steps in order and stops if one fails:
    1. checks that every correction in `word_corrections.csv` and `nonword_corrections.csv` is in `LANG_trials_final.csv` and `LANG_matched.csv`;
    2. builds `LANG_trial_unique.csv` for every language from `LANG_trials_final.csv`;
    3. checks the corrections and every related and unrelated pair against those unique files;
    4. matches the languages.

    The unique files are rebuilt only when their content changes. The table `unique_cfg` in the Rmd says how each language is built: `trial` (trial order), `target_cue` (sorted by target, then cue, which reproduces the SPAML files) or `keep` (not rebuilt, with the reason written next to it). To add a language, add it to `unique_cfg` and to the joins in the Rmd, and knit. A correction that is meant to stay but should not trigger the check (an old spelling that is still a different word in another pair) goes in the `exceptions` table, with a reason. Do not rerun `02_finalize_stimuli.Rmd` to refresh these files: it reshuffles the unrelated and nonword pairs.
-   `matched_stimuli/LANG_matched.csv`: each language's words and nonwords next to the English pairs. `02_finalize_stimuli.Rmd` writes it.
-   `matched_stimuli/LANG_trial_unique.csv`: one row per target, with its related and unrelated cues. A target used more than once gets a suffix (`word`, `word.1`). `match_stimuli.Rmd` writes it, and the scripts in `02-Stimuli` use it.

## Languages SPAML did not run

These languages have only their translator starting file. The word list is first corrected and the nonwords and experiment text are made with the scripts below. A native speaker then reviews them, and the trials are built with `02_finalize_stimuli.Rmd` as for the other languages. How to run each script is at the top of the script.

**Word corrections.** Each language's corrections are listed in `04_final_languages/LANG/LANG_edits.py`, by row of `LANG_translate.csv`, each with a note on why. `apply_edits.py` applies them and writes `LANG_translated_final.xlsx`, with the notes in `LANG_notes`. The corrections follow these rules:
- a cue is never the same word as its target;
- words are real and, where there is a choice, the more frequent word;
- words keep the same part of speech when possible;
- words are single words when possible;
- a word may appear in more than one trial.

**Nonwords.** `make_fakes.R` keeps the existing nonwords that pass the checks below and replaces the rest. It replaces a nonword that is missing (for example, because its word was corrected), a real word in the language or in English, used for a different word, or hard to pronounce. Candidates come from the same Wuggy-like method as `01_translation_stimuli.Rmd` (`get_fake.R`): one syllable of the word is swapped for a syllable that follows the same syllable elsewhere in the word list. The script takes the best-ranked candidate that:
- is not a real word in the language's LibreOffice spelling dictionary (`LANG/dictionary/`), in English, or in `LANG_fake_blocklist.txt` (real words the dictionary misses);
- is not two real words joined;
- uses only consonant clusters that real words in the dictionary have at the start, middle and end of a word;
- is not used for any other word, so each word has its own nonword.

For a phrase, only the last word is changed. `language_config.csv` gives each language's hyphenation file, dictionary and vowels. Two languages do not fit this method and have their own script, also in `02_stimuli_translation/new_language/`. Both check candidates against VOCAB, the word list of that language's words2many vector model (the first column of `LANG_50_5_sg_wxd.csv`), and both use `LANG_fake_blocklist.txt` the same way.

- **Tamil** (`make_fakes_ta.py`) is written in an abugida: each letter is a consonant plus a vowel mark. `make_fakes.R` splits a letter into its parts and makes impossible strings, so this script changes whole letters. It changes the consonant or the vowel mark of one letter, or of two letters in words of four or more letters. Short words fall back to two changes, then to one extra letter, because almost every short letter string is a real Tamil word. A candidate is kept only if:
  - it does not start or end in a way Tamil words do not;
  - every pair of neighbouring letters occurs in VOCAB;
  - it is not in VOCAB or the LibreOffice Tamil dictionary;
  - it does not start five or more VOCAB words (a verb or noun root).
- **Vietnamese** (`make_fakes_vi.py`) is written one syllable at a time (âm nhạc is one word of two syllables), and it has no hyphenation rules. The script splits each syllable into its first consonant, vowel, final consonant and tone. It changes one of the first three in one syllable and keeps the tone. The new syllable must:
  - follow Vietnamese spelling (c/k/q, g/gh, ng/ngh) and the tones Vietnamese allows before p, t, c and ch;
  - not be a real syllable in VOCAB, in either way of placing the tone mark (hoà, hòa).

  If every such syllable is real or already used, it changes two of the three parts. Loanword syllables (jazz, video) get one letter swapped instead.

**Experiment text.** `LANG_experiment.csv` has one row for each string in `task_translation_template.xlsx`, with the translation and a back-translation into English. `check_experiment.py` checks it before the build:
- every English string matches the template exactly, because the build replaces only text that matches the pages;
- no translation is empty;
- placeholders (`${...}`), the tags `<kbd>`, `<b>` and `<strong>`, and the e-mail address are unchanged.

It also changes straight apostrophes to typographic ones (`'n` → `’n`). The build finds text inside the page code by matching quote marks, so a straight apostrophe would leave that string in English.

## Changes to the stimuli for this round

Some word lists differ from the lists used in the first round (SPAML). We found errors by checking dictionaries, subtitle text, and how people answered in the first round, and we corrected them for this round. We do not change the first round's files here; its corrections will be in its next data release.

**All changes are in two files:** [word_corrections.csv](word_corrections.csv) for real words and [nonword_corrections.csv](nonword_corrections.csv) for nonwords. For each change they list:
- the language;
- version 1, the old item (`spaml_word` or `spaml_nonword`);
- version 2, the new item (`corrected_word` or `corrected_nonword`);
- the reason (`correction`);
- whether the old answers are also used for version 2 (`carry_over_spaml_data`: `TRUE` = yes, `FALSE` = no).

**Nonwords.** We replaced a set of nonwords that are real words (or probably are) in several languages, or that had strange characters. We found them with spelling dictionaries and subtitle counts. Priming scores use only pairs of real words, so these changes do not affect the scores. `nonword_corrections.csv` also has the word each nonword was paired with (`paired_word`) and the evidence for replacing it: `confidence`, `accuracy` (the share of first-round answers that called it a nonword), `n`, `evidence`, the subtitle counts, the `method` used to make the new nonword and its `alternates`. A row with an empty `corrected_nonword` is a real word that is still used as a nonword; no replacement has been chosen yet and one has to be written by hand. `check_corrections` in `match_stimuli.Rmd` counts these rows and skips them.

The first round did not include Ukrainian, so for Ukrainian, version 1 is an earlier list from this round. In October 2026 we replaced some Ukrainian words that few people considered real words.

**We may not collect data for all of the new items.** For some languages, the priming study was finished in the first round. If you plan a new study with these stimuli, we suggest you use version 2.

Types of changes to real words:

- **Spelling mistakes**, including extra spaces and wrong or hidden characters. The meaning is the same, so the old answers are also used for version 2.
- **Wrong words.** For example, the Ukrainian list had дна ("of the bottom") but needed ДНК ("DNA"). We replaced these words, and the old answers are not used for version 2.
- **Capital letters.** Names are now in lowercase (Spanish, Czech, Slovene), so that a capital letter does not hint at the answer. Abbreviations keep their capitals (ADN, SIDA, VIH, NLP, ДНК, НЛО).

**When we process the data again** (this code is not written yet):

- If the old answers are **not** used for version 2 (`FALSE`), keep both items in the data and mark them `version_1` and `version_2`. This applies to words and nonwords.
- If the old answers **are** used for version 2 (`TRUE`), keep one item, with the new spelling.
- Some Ukrainian words were changed and later changed back. Answers collected for the correct word, before or after, belong together.

We tried to keep file names consistent. Please let us know if you see any problems.
