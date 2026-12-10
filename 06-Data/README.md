# Example data

Small samples of the cleaned Ukrainian data, used for the example code and
output in the manuscript. They show the file layout; they are not the data
release and should not be used for results.

`make_sample.R` builds them from the private cleaned data. Participant IDs are
hashed with a salt that is not saved; platform IDs, completion codes and
free-text answers are not included.

## `preprocess_ratings.R`

A public copy of the script that applies the rating exclusions. It reads private
files, so it is here to be read, not run. Update it when the rules change.

## `sample_ratings.csv`

All ratings, after exclusions, for 100 words in each of the six tasks.

| Column | Meaning |
|---|---|
| `language` | Language code |
| `task` | `aoa`, `arousal`, `concrete`, `familiar`, `image`, `valence` |
| `word` | Word rated |
| `participant_id` | Hashed participant ID |
| `rating` | 1 to 9, or age in years for `aoa`; empty if unknown |
| `unknown` | 1 if marked unknown |
| `page` | Page of the task |
| `item_order` | Order within the participant's session |

## `sample_participants.csv`

A random 100 of the participants who gave those ratings, one row per
participant and task.

| Column | Meaning |
|---|---|
| `participant_id`, `language`, `task` | As above |
| `gender` | female, male, other, prefer not to say |
| `age` | Session year minus year of birth |
| `native_language` | Ukrainian, Russian, or other (recoded from free text) |

## `sample_priming_items.csv`

Item results for the related and unrelated pairs of 200 target words.

| Column | Meaning |
|---|---|
| `language`, `target`, `cue` | Language code and word pair |
| `type` | `related` or `unrelated` |
| `mean_z`, `se_z` | Mean and standard error of the z-scored response time |
| `n` | Correct, retained responses in the mean |
| `n_answered` | Answered trials |
| `percent_correct` | Percent of answered trials that were correct |
