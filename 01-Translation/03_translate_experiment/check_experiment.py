"""Check a translated LANG_experiment.csv and fix its apostrophes.

Usage, from ML-One-Network/:
    python3 01-Translation/03_translate_experiment/check_experiment.py LANG

LANG_experiment.csv (in 04_final_languages/LANG/) has the columns English,
translation and back_translation, one row per string in
task_translation_template.xlsx. This script:
  - stops if an English string is missing, extra, or changed from the template
    (the build only replaces text that matches the pages exactly),
  - stops if a translation is empty, or if a placeholder (${...}), tag
    (<kbd>, <b>, <strong>), the e-mail address, BeSample or the arrow is lost,
  - turns straight apostrophes in the translation into typographic ones
    ('n -> ’n, 'soet' -> ‘soet’). The build finds text inside JavaScript by
    pairing quote marks, so a straight apostrophe cuts a string short and
    leaves it in English.
It rewrites the file only when it changed something.
"""
import re
import sys
from pathlib import Path

import pandas as pd

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent / "04_final_languages"
KEEP = r"\$\{[^}]*\}|</?(?:kbd|b|strong)>|semanticpriming@harrisburgu\.edu|BeSample|→"


def keep(t):
    # spaces inside ${ } do not matter to JavaScript
    return sorted(re.sub(r"\s", "", k) for k in re.findall(KEEP, t))


def curly(t):
    t = re.sub(r"(?<![\w’])'([^'\s][^']*?)'(?!\w)", r"‘\1’", t)
    return t.replace("'", "’")


def main(lang):
    path = ROOT / lang / f"{lang}_experiment.csv"
    df = pd.read_csv(path, keep_default_na=False)
    template = set(pd.read_excel(HERE / "task_translation_template.xlsx").English)
    english = set(df.English)
    problems = [f"not in the template: {e!r}" for e in english - template]
    problems += [f"missing: {e!r}" for e in template - english]
    for e, t in zip(df.English, df.translation):
        if not t.strip():
            problems.append(f"empty translation: {e!r}")
        elif keep(e) != keep(t):
            problems.append(f"placeholder or tag changed: {e!r} -> {t!r}")
    if problems:
        sys.exit("\n".join(problems))

    fixed = df.translation.map(curly)
    n = int((fixed != df.translation).sum())
    if n:
        df["translation"] = fixed
        df.to_csv(path, index=False)
    print(f"{path.name}: {len(df)} rows OK; apostrophes fixed in {n}")


if __name__ == "__main__":
    main(sys.argv[1])
