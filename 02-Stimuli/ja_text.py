"""Japanese text handling shared by 01_subs_count, 02_phonemizer and 03_diversity.

Japanese is written without spaces and is cut into pieces by fugashi (MeCab, unidic-lite).
All three steps use this file so that they cut text the same way.

Many study words are cut into several pieces (お金 -> お + 金). Such a word is also counted
as one unit wherever a run of whole pieces spells it. The pieces are still counted as
before, so other words' counts do not change.

espeak-ng cannot read kanji, so pronunciations are made from each word's kana reading.
"""
import collections
import csv
import gzip
import os
import re
import unicodedata

import fugashi

_tagger = fugashi.Tagger()
_letter = re.compile(r"[^\W\d_]")
_kana = re.compile(r"^[ぁ-ゖァ-ヺー]+$")
_kanji = re.compile(r"[㐀-鿿豈-﫿々]")


def tokens(line):
    """The pieces of one line, lower case, keeping only those with a letter."""
    found = (w.surface.lower() for w in _tagger(unicodedata.normalize("NFC", line)))
    return [t for t in found if _letter.search(t)]


def _as_list(x):
    return [x] if isinstance(x, str) else list(x)


def _unit_index(study_words):
    words = {unicodedata.normalize("NFC", w.strip().lower()) for w in _as_list(study_words)}
    starts = {w[:i] for w in words for i in range(1, len(w) + 1)}
    return words, starts


def _spans(toks, words, starts):
    """(last piece, word) for every study word spelled by two or more whole pieces."""
    for i, joined in enumerate(toks):
        j = i + 1
        while joined in starts and j < len(toks):
            joined += toks[j]
            if joined in words:
                yield j, joined
            j += 1


def _with_units(toks, words, starts):
    after = collections.defaultdict(list)
    for j, word in _spans(toks, words, starts):
        after[j].append(word)
    out = []
    for j, t in enumerate(toks):
        out.append(t)
        out.extend(after.get(j, ()))
    return out


def segment_lines(lines, study_words):
    """Each line as space-separated pieces, with split study words added as units."""
    words, starts = _unit_index(study_words)
    return [" ".join(_with_units(tokens(l), words, starts)) for l in _as_list(lines)]


def count_corpus(txt_path, count_path, units_path, study_words):
    """Write the piece counts, and the count of each study word as a split unit."""
    words, starts = _unit_index(study_words)
    pieces = collections.Counter()
    units = collections.Counter()
    with open(txt_path, encoding="utf-8", errors="replace") as f:
        for n, line in enumerate(f, 1):
            toks = tokens(line)
            pieces.update(toks)
            units.update(word for _, word in _spans(toks, words, starts))
            if n % 1000000 == 0:
                print(f"processed {n} lines", flush=True)
    with gzip.open(count_path, "wt", encoding="utf-8", newline="") as f:
        out = csv.writer(f)
        out.writerow(["unigram", "unigram_freq"])
        out.writerows(pieces.most_common())
    with open(units_path, "w", encoding="utf-8", newline="") as f:
        out = csv.writer(f)
        out.writerow(["unigram", "unigram_freq"])
        out.writerows((w, units[w]) for w in sorted(words))


def reading(word):
    """Kana reading of a word, or None if part of it cannot be read."""
    if _kana.match(word):
        return word
    parts = []
    for w in _tagger(word):
        part = w.surface
        if not _kana.match(part):
            part = getattr(w.feature, "kana", None) or part
            if part == "*":
                part = w.surface
        parts.append(part)
    out = "".join(parts)
    return None if _kanji.search(out) else out


def readings(words, override_path=None):
    """reading() for each word; a word,reading file of hand corrections comes first."""
    fixed = {}
    if override_path and os.path.exists(override_path):
        with open(override_path, encoding="utf-8-sig", newline="") as f:
            fixed = {row["word"]: row["reading"] for row in csv.DictReader(f)}
    return [fixed.get(w) or reading(w) for w in _as_list(words)]
