"""Make Tamil nonwords for ta_translated_final.xlsx (Tamil only).

Usage, from ML-One-Network/:
    python3 01-Translation/02_stimuli_translation/new_language/make_fakes_ta.py VOCAB [--all]

make_fakes.R splits words into Unicode code points. A Tamil letter is a
consonant plus a vowel sign (or pulli), so that script makes broken strings
(கு்பட்டை, a pulli after a vowel sign). This script works on letters instead,
like Wuggy works on syllable parts:

  - a word is split into letters: an independent vowel, ஃ, or a consonant
    with its vowel sign or pulli;
  - one part of one letter is changed (its consonant, or its vowel sign);
    words of 4+ letters get two changes in two different letters;
  - words of 1-3 letters fall back to two changes when every one-change
    candidate is real, and then to one letter longer (almost every short
    Tamil letter string is a real word);
  - no new word-initial ட ண ற ன ள ழ ங ஞ, and no new word-final pulli
    other than ண் ன் ம் ல் ள் ர் ழ் ய்;
  - a pulli stays a pulli, so consonant clusters keep their shape, and
    Grantha letters (ஜ ஷ ஸ ஹ) are only used if the word already has one;
  - every pair of neighbouring letters (with the word edges) must occur in
    VOCAB, a list of real Tamil word forms (one per line; the vocabulary of
    the words2many ta vectors), and candidates with commoner pairs rank first;
  - a candidate is dropped if it is in VOCAB, starts 5+ VOCAB words
    (a verb or noun root: விழு in விழுந்து), in the hunspell dictionary
    (ta/dictionary/ta_IN), in ta_fake_blocklist.txt, a stimulus, or already
    the fake of another word.

Fills only blank fakes unless --all. Seeded, so reruns give the same result.
"""
import itertools
import random
import re
import subprocess
import sys
import collections
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
TA = ROOT / "04_final_languages" / "ta"
XLSX = TA / "ta_translated_final.xlsx"

V_IND = "அஆஇஈஉஊஎஏஐஒஓஔ"
NATIVE = "கஙசஞடணதநபமயரலவழளறன"
GRANTHA = "ஜஷஸஹ"
SIGNS = ["", "ா", "ி", "ீ", "ு", "ூ", "ெ", "ே", "ை", "ொ", "ோ", "ௌ"]
PULLI = "்"
BAD_START = "டணறனளழஙஞ"
STEM_MAX = 5  # a string that starts 5+ real words is likely a root (விழு: விழுந்து...)
GOOD_END = {c + PULLI for c in "ணனமலளரழய"}
LETTER = re.compile(r"[க-ஹ][ா-்ௗ]?|[அ-ஔ]|ஃ|.")


def letters(w):
    return LETTER.findall(w)


def split(l):
    """letter -> (consonant or '', vowel sign/pulli or independent vowel)."""
    if l[0] in NATIVE + GRANTHA:
        return l[0], l[1:]
    return "", l


def pairs(ls):
    a = ["^"] + ls + ["$"]
    return list(zip(a, a[1:]))


def variants(l, cons_set):
    c, v = split(l)
    out = set()
    if c:
        for c2 in cons_set:
            if c2 != c:
                out.add(c2 + v)
        if v != PULLI:
            for v2 in SIGNS:
                if v2 != v:
                    out.add(c + v2)
    elif l in V_IND:
        out.update(x for x in V_IND if x != l)
    return out


def legal_edges(new, old):
    """Native Tamil words do not start with ட ண ற ன ள ழ ங ஞ and end, if in a
    pulli, only in ண் ன் ம் ல் ள் ர் ழ் ய். Allowed anyway where the real word does."""
    first, last = new[0], new[-1]
    if first[0] in BAD_START and first[0] != old[0][0]:
        return False
    if last.endswith(PULLI) and last not in GOOD_END and last != old[-1]:
        return False
    return True


def _ranked(ls, big, n_change, min_gap):
    cons_set = NATIVE + (GRANTHA if any(g in "".join(ls) for g in GRANTHA) else "")
    opts = {i: variants(l, cons_set) for i, l in enumerate(ls)}
    scored = []
    for pos in itertools.combinations(range(len(ls)), n_change):
        if n_change == 2 and pos[1] - pos[0] < min_gap:
            continue  # two changes in neighbouring letters change too much
        for repl in itertools.product(*(opts[p] for p in pos)):
            new = list(ls)
            for p, r in zip(pos, repl):
                new[p] = r
            if not legal_edges(new, ls):
                continue
            counts = [big.get(x, 0) for x in pairs(new)]
            if min(counts) < 5:
                continue
            scored.append((min(counts), "".join(new)))
    rng = random.Random("".join(ls))
    rng.shuffle(scored)
    # among well-attested candidates, keep random order (not always the commonest pattern)
    return [w for s, w in scored if s >= 50] or [w for s, w in sorted(scored, reverse=True)]


def candidates(word, big, top=40):
    """Ranked candidates. Short words (1-3 letters) try one change first; most
    of those are real, so two changes (in any two letters) follow."""
    ls = letters(word)
    if len(ls) >= 4:
        return _ranked(ls, big, 2, 2)[:top]
    out = _ranked(ls, big, 1, 0)[:top]
    if len(ls) >= 2:
        out += _ranked(ls, big, 2, 1)[:top]
    # last resort: one letter longer (one change plus an inserted letter)
    cons_set = NATIVE + (GRANTHA if any(g in word for g in GRANTHA) else "")
    extra = []
    for base in [ls] + [letters(w) for w in _ranked(ls, big, 1, 0)[:10]]:
        for i in range(1, len(base) + 1):
            for c in NATIVE:
                for v in SIGNS:
                    new = base[:i] + [c + v] + base[i:]
                    if not legal_edges(new, ls):
                        continue
                    counts = [big.get(x, 0) for x in pairs(new)]
                    if min(counts) >= 50:
                        extra.append((min(counts), "".join(new)))
    random.Random(word + "+").shuffle(extra)
    return out + [w for _, w in extra][:top]


def hunspell_real(words):
    """True for words the ta_IN dictionary accepts (R hunspell)."""
    f = TA / ".hun_tmp.txt"
    f.write_text("\n".join(words), encoding="utf-8")
    r = subprocess.run(
        ["Rscript", "--no-init-file", "-e",
         'library(hunspell); d <- dictionary(commandArgs(TRUE)[1]); '
         'w <- readLines(commandArgs(TRUE)[2], encoding="UTF-8"); '
         'cat(as.integer(hunspell_check(w, dict = d)), sep="\\n")',
         str(TA / "dictionary" / "ta_IN.dic"), str(f)],
        capture_output=True, text=True, check=True)
    f.unlink()
    return dict(zip(words, (x == "1" for x in r.stdout.split())))


def main(vocab_path, redo_all=False):
    vocab = set(Path(vocab_path).read_text(encoding="utf-8").split("\n"))
    big = collections.Counter()
    stem = collections.Counter()  # real words starting with this string
    for w in vocab:
        if re.fullmatch("[஀-௿]+", w):
            ls = letters(w)
            big.update(pairs(ls))
            for k in range(2, len(ls)):
                stem["".join(ls[:k])] += 1
    block_f = TA / "ta_fake_blocklist.txt"
    block = set(block_f.read_text(encoding="utf-8").split()) if block_f.exists() else set()

    d = pd.read_excel(XLSX, keep_default_na=False)
    stim = set(d.ta_cue_trans) | set(d.ta_target_trans)
    cols = [("ta_cue_trans", "ta_fake_cue_trans"), ("ta_target_trans", "ta_fake_target_trans")]
    if redo_all:
        for _, fc in cols:
            d[fc] = ""
    # one fake per word: reuse a word's fake where it already has one
    fake_of = {}
    for wc, fc in cols:
        for w, f in zip(d[wc], d[fc]):
            if f:
                fake_of.setdefault(w, f)
    need = sorted({w for wc, fc in cols for w, f in zip(d[wc], d[fc]) if not f} - set(fake_of))
    print("words needing a fake:", len(need))

    cands = {w: candidates(w, big) for w in need}
    allc = sorted({c for cs in cands.values() for c in cs})
    real = hunspell_real(allc) if allc else {}
    used = set(fake_of.values())
    missing = []
    for w in need:
        pick = next((c for c in cands[w]
                     if c not in vocab and not real.get(c) and c not in block
                     and stem[c] < STEM_MAX
                     and c not in stim and c not in used), None)
        if pick is None:
            missing.append(w)
            continue
        fake_of[w] = pick
        used.add(pick)
    for wc, fc in cols:
        d[fc] = [f or fake_of.get(w, "") for w, f in zip(d[wc], d[fc])]
        d[fc] = d[fc].replace("", None)
    d["ta_notes"] = d["ta_notes"].replace("", None)
    d.to_excel(XLSX, index=False, sheet_name="ta_translate")
    print("chosen:", len(need) - len(missing), "of", len(need))
    if missing:
        print("no candidate (hand-write these):", missing)


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if a != "--all"]
    main(args[0], "--all" in sys.argv)
