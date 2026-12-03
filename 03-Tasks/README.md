# Tasks

This folder builds the JATOS studies for each language: six word-rating tasks and the semantic priming task.

## Run order

| Step | File | What it does |
|---|---|---|
| 01 | `01_build_experiment.ipynb` | Builds and zips the studies for one language |
| 02 | `02_make_clickworker_urls.R` | Makes the list of survey links and completion codes to upload to Clickworker. Only needed for Clickworker, after the studies are in JATOS; run once per link (see the top of the script) |

Set two things at the top of the notebook before running it:

-   `LANG`: the language code.
-   `SAMPLE`: `"paid"` (BeSample, Clickworker) builds fixed 200-word list studies. `"convenience"` (labs, student pools) builds one pooled study per rating task and a router study that sends each person to one task.

Rebuilding reuses a study's earlier JATOS ids when it finds them in `builds/` (the `_uuids.txt` file or the earlier `.jzip`). Without them the rebuild gets new ids, so keep a copy of `builds/` for any language that is live.

## Inputs

| From | Files |
|---|---|
| `01-Translation/04_final_languages/LANG/` | `LANG_experiment.csv` (translated text), `LANG_trials_final.csv` and `LANG_practice_trials.csv` (priming) |
| `02-Stimuli/LANG/TASK/` | Rating lists (paid samples) |
| `spaml2-private` (private repository, next to this one) | Used to build the pooled studies for convenience samples |

## Folders

| Folder | Contents |
|---|---|
| `aoa`, `arousal`, `concrete`, `familiar`, `image`, `valence` | The template for each rating task |
| `semantic_priming` | The priming template (`spaml_template.json`), the script that makes its stimulus files (`build_priming_stimuli.R`, run by the notebook) and `response_keys.csv` |
| `builds` | Output, one folder per language. Not tracked in git |

`response_keys.csv` sets the word and nonword keys for languages whose keyboards need something other than `z` and `/`.

`clickworker_template.xlsx` shows the column layout Clickworker expects.

## What is in a rating task template

| File | Contents |
|---|---|
| `index_consent_demos.html` | Consent and demographic questions |
| `index_page1.html` to `index_page10.html` | The rating pages, 20 words each |
| `thank_you.html` | End screen and completion code |
| `consent.html` | Full consent text, linked from the first page |
| `TASK_components….jas` | The JATOS study file |
| `.js` and `.css` files | jsPsych and SurveyJS libraries |
| `arousal_image.png`, `valence_image.png` | Rating scale pictures (those two tasks) |

In age of acquisition, participants enter an age; the other tasks use rating scales.
