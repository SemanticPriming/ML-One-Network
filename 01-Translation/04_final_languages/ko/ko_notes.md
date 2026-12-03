# Korean trial files

- `ko_trials_final.csv`: first round. 1,000 related and 1,000 unrelated pairs.
  The unrelated matching had an error: 34 related targets had no unrelated pair,
  and 34 unrelated rows repeated a target.
- `ko_trials_final2.csv`: second round, with the corrected matching. It is the
  first-round file plus 33 added unrelated pairs (1,033 unrelated), so the
  first-round pairs are still in it.

All pairs in both files appear in the collected SPAML trial data
(v1.0.2, `ko_trial_data.csv.gz`).

The target 배 is a related target twice but has only one unrelated pair.

`02_finalize_stimuil.Rmd` writes `ko_trials_final.csv`; it does not create
`ko_trials_final2.csv`.
