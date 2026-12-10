# Example data

Small subsets of the cleaned Ukrainian data, laid out like the planned data
release and used for the example code in the manuscript. They show the file
layouts; they are not the release and should not be used for results.
`codebook.csv` describes every column.

| File | One row per | Made by |
|---|---|---|
| `sample_ratings_participants.csv` | participant (100 of them) | `make_sample.R` |
| `sample_ratings_trials.csv` | rating, for 50 words in six tasks | `make_sample.R` |
| `sample_ratings_items.csv` | word and task | `make_examples.R` |
| `sample_priming_participants.csv` | session (a random 200 opened, those with stimuli) | `make_sample.R` |
| `sample_priming_trials.csv` | stimulus shown, for 5 sessions | `make_sample.R` |
| `sample_priming_pairs.csv` | cue-target pair seen, for 100 targets | `make_sample.R` |
| `sample_priming_items.csv` | stimulus, for 100 words and 100 nonwords | `make_sample.R` |
| `sample_priming_summary.csv` | target, related and unrelated | `make_examples.R` |
| `sample_spaml_targets.csv` | German, English and Spanish targets from the published SPAML data, for the across-language example only | `make_sample.R` |
| `sample_spaml_trials.csv` | correct German and English trial for those targets, from the published SPAML data | `make_spaml_trials.R` |

`make_sample.R` reads private files. Participant IDs are hashed with a salt that
is not saved; platform IDs, completion codes, user-agent strings and free-text
answers are not copied. `make_examples.R` runs from this repository alone.

## `preprocess_ratings.R`

A public copy of the script that applies the rating exclusions. It reads private
files, so it is here to be read, not run. Update it when the rules change.
