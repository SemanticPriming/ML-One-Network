# Korean trial files

- `ko_trials_final.csv`: first round. 1,000 related and 1,000 unrelated pairs.
  The unrelated matching had an error: 34 related targets had no unrelated pair,
  and 34 unrelated rows repeated a target.
- `ko_trials_final2.csv`: second round, with the corrected matching. It is the
  first-round file plus 33 added unrelated pairs (1,033 unrelated), so the
  first-round pairs are still in it.

All pairs in both files appear in the collected SPAML trial data
(v1.0.2, `ko_trial_data.csv.gz`).

The target 배 has two related pairs (잠수함 and 크루) and one unrelated pair
(강인한). In `05_match_stimuli/matched_stimuli/ko_trial_unique.csv`, that same
unrelated pair is used for both (`배` and `배.1`).

`02_finalize_stimuli.Rmd` writes `ko_trials_final.csv`; it does not create
`ko_trials_final2.csv`.
