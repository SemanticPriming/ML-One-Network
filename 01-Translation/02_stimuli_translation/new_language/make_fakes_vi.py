"""Make Vietnamese nonwords for vi_translated_final.xlsx (Vietnamese only).

Usage, from ML-One-Network/:
    python3 01-Translation/02_stimuli_translation/new_language/make_fakes_vi.py VOCAB [--all]

Vietnamese has no hyphenation rules, and its words are written one syllable
at a time (am nhac is two syllables, one word), so make_fakes.R cannot be
used. This script works like Wuggy on syllables:

  - each syllable is split into onset, rhyme and tone (âm nhạc ->
    ''+âm+level, nh+ac+nặng);
  - one syllable of the word gets a new onset, a new vowel or a new final
    consonant (one of the three), keeping its tone; the other syllables stay as they are;
  - the onset must occur before the rhyme's first letter in real syllables
    (so c/k, g/gh and ng/ngh are spelled as Vietnamese spells them), and
    the rhyme must be a Vietnamese rhyme (vowel nucleus
    plus c, ch, m, n, ng, nh, p or t) that occurs with that tone (a rhyme ending in p, t, c or ch
    takes only the sắc or nặng tone);
  - the new syllable must not be a real one: neither it nor any spelling
    of the same onset + rhyme + tone (hoà/hòa) is in VOCAB, a list of real
    Vietnamese words (one per line; the vocabulary of the words2many vi
    vectors, which has single syllables only);
  - if every such syllable is real or taken (short level-tone syllables:
    bang, tăng), the syllable gets a new onset and a new vowel or final;
  - a loanword syllable that does not parse (jazz, video) gets one letter
    swapped for another consonant or vowel instead;
  - a candidate is dropped if it is a stimulus, in vi_fake_blocklist.txt,
    or already the fake of another word.

Tone marks are written where VOCAB most often writes them for that rhyme.
Fills only blank fakes unless --all. Seeded, so reruns give the same result.
"""
import collections
import random
import re
import sys
import unicodedata as ud
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
VI = ROOT / "04_final_languages" / "vi"
XLSX = VI / "vi_translated_final.xlsx"

TONE_MARKS = {"̀": "huyen", "́": "sac", "̃": "nga",
              "̉": "hoi", "̣": "nang"}
ONSETS = ["ngh", "ng", "gh", "gi", "kh", "nh", "ph", "th", "tr", "ch", "qu",
          "b", "c", "d", "đ", "g", "h", "k", "l", "m", "n", "p", "r", "s",
          "t", "v", "x", ""]
NEW_ONSETS = [o for o in ONSETS if o not in ("p",)]  # p- is loanwords only
VOWELS = "aăâeêioôơuưy"
STOP_FINALS = ("p", "t", "c", "ch")
# vowel nuclei of Vietnamese rhymes (toneless): those that end a syllable,
# and those that take a final consonant (ă, â, iê, uô, ươ... need one)
OPEN_NUCLEI = set("a e ê i o ô ơ u ư y ai ao au ay âu ây eo êu ia iu oa oe oi ôi ơi "
                  "ua uê ui ưa ưi ưu uy uơ oai oay uây uôi ươi ươu uya iêu yêu oeo uyu".split())
CLOSED_NUCLEI = set("a ă â e ê i o ô ơ u ư oa oă oe uâ uê uy iê yê uô ươ uyê".split())
FRONT = "eêiy"  # k, gh, ngh before these; c, g, ng elsewhere
FREQ_TOP = 40000   # VOCAB is sorted by frequency; patterns come from the top
MIN_RHYME = 5      # a rhyme must occur in 5+ frequent syllables
MIN_EDGE = 10      # an onset must occur before this first letter 10+ times


def nfc(s):
    return ud.normalize("NFC", s)


def tone_split(syl):
    """syllable -> (toneless syllable, tone)."""
    d = ud.normalize("NFD", syl)
    tone = "ngang"
    keep = []
    for ch in d:
        if ch in TONE_MARKS:
            tone = TONE_MARKS[ch]
        else:
            keep.append(ch)
    return nfc("".join(keep)), tone


def parse(syl):
    """syllable -> (onset, rhyme, tone, surface rhyme) or None if not Vietnamese."""
    base, tone = tone_split(syl)
    if not re.fullmatch(f"[bcdđghklmnpqrstvx]*[{VOWELS}]+[cghmnpt]*", base):
        return None
    for o in ONSETS:
        if base.startswith(o):
            rest = base[len(o):]
            if o in ("gi", "qu") and (not rest or rest[0] not in VOWELS):
                continue  # gì, gìn: g + i
            if not rest or rest[0] not in VOWELS:
                continue
            surf = nfc(syl)[len(o):]
            return o, rest, tone, surf
    return None


def load_vocab(path):
    words = [w for w in Path(path).read_text(encoding="utf-8").split("\n") if w]
    words = [nfc(w.lower()) for w in words]
    real_keys = set()
    rhymes = collections.Counter()
    rhyme_tone = collections.Counter()
    edges = collections.Counter()
    surface = collections.defaultdict(collections.Counter)
    for i, w in enumerate(words):
        p = parse(w)
        if not p:
            continue
        o, r, t, surf = p
        real_keys.add((o, r, t))
        if i < FREQ_TOP:
            rhymes[r] += 1
            rhyme_tone[(r, t)] += 1
            edges[(o, r[0])] += 1
            if o not in ("gi", "qu"):
                surface[(r, t)][surf] += 1
    surf = {k: c.most_common(1)[0][0] for k, c in surface.items()}
    return set(words), real_keys, rhymes, rhyme_tone, edges, surf


def nucleus_final(r):
    m = re.fullmatch(f"([{VOWELS}]+)(c|ch|m|n|ng|nh|p|t)?", r)
    return (m.group(1), m.group(2) or "") if m else (r, "")


def respell(o, r):
    """iê after an onset is yê with none (tiêu, yêu)."""
    if o == "" and r.startswith("iê"):
        return "yê" + r[2:]
    if o != "" and r.startswith("yê"):
        return "iê" + r[2:]
    return r


def vietnamese_rhyme(r):
    m = re.fullmatch(f"([{VOWELS}]+)(c|ch|m|n|ng|nh|p|t)?", r)
    if not m:
        return False
    nuc, fin = m.group(1), m.group(2) or ""
    return nuc in (CLOSED_NUCLEI if fin else OPEN_NUCLEI)


def spelled_right(o, r):
    """c/k/q, g/gh and ng/ngh spelling, and qu/gi before a vowel."""
    front = r[0] in FRONT
    if r.startswith("iê") and o == "":
        return False  # written yê with no onset
    if r.startswith("yê") and o != "":
        return False
    if o == "c" and r.startswith(("oa", "oă", "oe", "uâ", "uê", "uy", "uơ")):
        return False  # written qu
    if o in ("k", "gh", "ngh"):
        return front
    if o in ("c", "g", "ng"):
        return not front
    if o == "qu":
        return not r.startswith(("u", "o"))
    if o == "gi":
        return not r.startswith("i")
    return True


def legal(o, r, t, V):
    _, _, rhymes, rhyme_tone, edges, surf = V
    if not vietnamese_rhyme(r) or not spelled_right(o, r):
        return False
    if rhymes[r] < MIN_RHYME or rhyme_tone[(r, t)] < 1 or (r, t) not in surf:
        return False
    if r.endswith(STOP_FINALS) and t not in ("sac", "nang"):
        return False
    return edges[(o, r[0])] >= MIN_EDGE


def syllable_options(syl, V, rng):
    vocab, real_keys, rhymes, _, _, surf = V
    p = parse(syl)
    out = []
    if p:
        o, r, t, _ = p
        for o2 in NEW_ONSETS:
            r2 = respell(o2, r)
            if o2 != o and legal(o2, r2, t, V) and (o2, r2, t) not in real_keys:
                out.append(o2 + surf[(r2, t)])
        nuc, fin = nucleus_final(r)
        for r2 in rhymes:
            n2, f2 = nucleus_final(r2)
            if (n2 == nuc) == (f2 == fin):
                continue  # change the vowel or the final consonant, not both
            if legal(o, r2, t, V) and (o, r2, t) not in real_keys:
                out.append(o + surf[(r2, t)])
    else:
        # loanword syllable: swap one letter for another of the same kind
        cons = "bcdghklmnprstvx"
        for i, ch in enumerate(syl):
            pool = VOWELS[:1] + "eiou" if ch in "aeiouy" else cons if ch in cons else ""
            for c2 in pool:
                if c2 != ch:
                    out.append(syl[:i] + c2 + syl[i + 1:])
    out = [x for x in dict.fromkeys(out) if x not in vocab]
    rng.shuffle(out)
    return out


def two_change_options(syl, V, rng):
    """New onset and new vowel or final: for short level-tone syllables, where
    nearly every one-change syllable is a real word (bang, bông, tăng)."""
    vocab, real_keys, rhymes, _, _, surf = V
    p = parse(syl)
    if not p:
        return []
    o, r, t, _ = p
    nuc, fin = nucleus_final(r)
    out = []
    for o2 in NEW_ONSETS:
        if o2 == o:
            continue
        for r1 in rhymes:
            if r1 == r:
                continue
            n2, f2 = nucleus_final(r1)
            if (n2 == nuc) == (f2 == fin):
                continue
            r2 = respell(o2, r1)
            if legal(o2, r2, t, V) and (o2, r2, t) not in real_keys:
                out.append(o2 + surf[(r2, t)])
    out = [x for x in dict.fromkeys(out) if x not in vocab]
    rng.shuffle(out)
    return out


def candidates(word, V, top=60):
    """One-change candidates first; two changes in one syllable only after
    every one-change candidate is real or taken."""
    syls = word.split(" ")
    rng = random.Random(word)
    order = list(range(len(syls)))
    rng.shuffle(order)
    out = []
    for i in order:
        for s in syllable_options(syls[i], V, rng)[:top]:
            out.append(" ".join(syls[:i] + [s] + syls[i + 1:]))
    for i in order:
        for s in two_change_options(syls[i], V, rng)[:top]:
            out.append(" ".join(syls[:i] + [s] + syls[i + 1:]))
    return out


def main(vocab_path, redo_all=False):
    V = load_vocab(vocab_path)
    block_f = VI / "vi_fake_blocklist.txt"
    block = set()
    if block_f.exists():
        block = {nfc(l.strip()) for l in block_f.read_text(encoding="utf-8").split("\n") if l.strip()}

    d = pd.read_excel(XLSX, keep_default_na=False)
    stim = set(d.vi_cue_trans) | set(d.vi_target_trans)
    cols = [("vi_cue_trans", "vi_fake_cue_trans"), ("vi_target_trans", "vi_fake_target_trans")]
    if redo_all:
        for _, fc in cols:
            d[fc] = ""
    fake_of = {}
    for wc, fc in cols:
        for w, f in zip(d[wc], d[fc]):
            if f:
                fake_of.setdefault(w, f)
    need = sorted({w for wc, fc in cols for w, f in zip(d[wc], d[fc]) if not f} - set(fake_of))
    print("words needing a fake:", len(need))

    used = set(fake_of.values())
    missing = []
    for w in need:
        pick = next((c for c in candidates(nfc(w), V)
                     if c not in stim and c not in used and c not in block), None)
        if pick is None:
            missing.append(w)
            continue
        fake_of[w] = pick
        used.add(pick)
    for wc, fc in cols:
        d[fc] = [f or fake_of.get(w, "") for w, f in zip(d[wc], d[fc])]
        d[fc] = d[fc].replace("", None)
    d["vi_notes"] = d["vi_notes"].replace("", None)
    d.to_excel(XLSX, index=False, sheet_name="vi_translate")
    print("chosen:", len(need) - len(missing), "of", len(need))
    if missing:
        print("no candidate (hand-write these):", missing)


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if a != "--all"]
    main(args[0], "--all" in sys.argv)
