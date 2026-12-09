"""Make LANG_translated_final.xlsx from LANG_translate.csv and LANG_edits.py.

Usage, from ML-One-Network/:
    python3 01-Translation/02_stimuli_translation/new_language/apply_edits.py LANG [--overwrite] [languages folder]

LANG_edits.py (in 04_final_languages/LANG/) holds one dictionary:
    EDITS = {row: (new_cue or None, new_target or None, note)}
with 0-based rows in LANG_translate.csv order. Rules for the edits:
cue != target; real, frequent words; same part of speech when feasible;
one word when feasible. Words may repeat across trials.

A changed word gets a blank fake (LANG_fake_*_trans), so make_fakes.R makes
a new one. Running this again starts from the
original file and throws away the fakes chosen since, so it refuses to
replace an existing xlsx without --overwrite (then rerun the fake scripts).
"""
import importlib.util
import sys
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[1].parent / "04_final_languages"


def main(lang, overwrite=False, root=ROOT):
    d = Path(root) / lang
    out = d / f"{lang}_translated_final.xlsx"
    if out.exists() and not overwrite:
        sys.exit(f"{out} exists; pass --overwrite to rebuild it (fakes are then remade)")
    spec = importlib.util.spec_from_file_location("edits", d / f"{lang}_edits.py")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    edits = mod.EDITS

    src = pd.read_csv(d / f"{lang}_translate.csv", keep_default_na=False)
    df = pd.DataFrame({
        "en_cue": src.en_cue,
        f"{lang}_cue": src[f"{lang}_cue"],
        f"{lang}_cue_trans": src[f"{lang}_cue"],
        f"{lang}_fake_cue": src[f"{lang}_fake_cue"],
        f"{lang}_fake_cue_trans": src[f"{lang}_fake_cue"],
        "en_target": src.en_target,
        f"{lang}_target": src[f"{lang}_target"],
        f"{lang}_target_trans": src[f"{lang}_target"],
        f"{lang}_fake_target": src[f"{lang}_fake_target"],
        f"{lang}_fake_target_trans": src[f"{lang}_fake_target"],
        f"{lang}_notes": "",
    })
    bad = [r for r in edits if not 0 <= r < len(df)]
    if bad:
        sys.exit(f"rows out of range: {bad}")
    for r, (cue, target, note) in edits.items():
        if cue is not None:
            df.at[r, f"{lang}_cue_trans"] = cue
            df.at[r, f"{lang}_fake_cue_trans"] = None
        if target is not None:
            df.at[r, f"{lang}_target_trans"] = target
            df.at[r, f"{lang}_fake_target_trans"] = None
        df.at[r, f"{lang}_notes"] = note

    same = df[df[f"{lang}_cue_trans"].str.lower() == df[f"{lang}_target_trans"].str.lower()]
    if len(same):
        print("WARNING cue == target on rows:", same.index.tolist())
    df[f"{lang}_notes"] = df[f"{lang}_notes"].replace("", None)
    df.to_excel(out, index=False, sheet_name=f"{lang}_translate")
    print(f"wrote {out.name}: {len(edits)} rows edited")


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if a != "--overwrite"]
    main(args[0], "--overwrite" in sys.argv, *(args[1:2]))
