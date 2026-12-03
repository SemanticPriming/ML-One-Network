# Ukrainian priming stimulus fixes (2026-10-18)

These target words had very low "word" accuracy in the live priming data, so
they were replaced in `uk_trials_final.csv`. The replacements match the words
used in the SPAML Russian data, so items line up across datasets. No pairs
were dropped. Each word was replaced in every trial it appears in (related,
unrelated, and mixed word/nonword), 20 trials in total.

| English | Old Ukrainian | New Ukrainian | SPAML Russian |
|---|---|---|---|
| ming → ling | мін → лін | рік → кіт | год → кот |
| illusion → hallucination | галюкування | галюцинація | галлюцинация |
| kilo → gram | гран | грам | грамм |
| crack → hole | отворити | діра | дыра |
| palace → castle | замку | замок | замок |
| key → lock | замок | засув | задвижка |

мера (mayor) and черевний (abdominal) were also on the low side (about 57–59%
correct), but they were left alone. 

The copy the pipeline reads, `spaml2-private/R/wordLists/uk_trials_final.csv`,
was updated to match.