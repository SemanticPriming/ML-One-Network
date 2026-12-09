"""Passages from CC-100 web text for words no other source had.

Last step of the rare-word supplement, after the subtitles and 03_second_corpus.py. Run by
hand, only when 03_diversity.rmd reports words that still have fewer than 2 passages; then run
03_diversity.rmd again.
Reads CC-100 text on standard input, so the (large) file need not be kept:

    curl -sS https://data.statmt.org/cc-100/el.txt.xz | xz -dc | \
        python3 03_cc100_passages.py el word1 word2 ...

Adds up to 5 passages per word (the paragraph around the hit, cut to 1,000
characters each side) to <lang>/<lang>_second_corpus.csv with source "cc100",
which 03_diversity.rmd reads. A word with fewer than 2 passages there is searched and
topped up to 5; a word with 2 or more is skipped.
Prints how often each word occurred.
"""
import csv, os, re, sys, unicodedata
from collections import Counter

MAX_PASSAGES = 5
MIN_PASSAGES = 2   # what 03_diversity.rmd needs for a value
WINDOW = 1000

def whole(text, m):
    # \w leaves out vowel signs, so also check no mark touches the match
    near = text[max(0, m.start() - 1):m.start()] + text[m.end():m.end() + 1]
    return not any(unicodedata.category(c)[0] == "M" for c in near)

lang, words = sys.argv[1], sys.argv[2:]
dest = f"{lang}/{lang}_second_corpus.csv"
rows = list(csv.DictReader(open(dest, encoding="utf-8"))) if os.path.exists(dest) else []
nfc = lambda s: unicodedata.normalize("NFC", s)
have = Counter(nfc(r["word"]) for r in rows)
words = [nfc(w) for w in words if have[nfc(w)] < MIN_PASSAGES]
pats = {w: re.compile(r"(?<!\w)" + re.escape(w.lower()) + r"(?!\w)") for w in words}
count = dict.fromkeys(words, 0)
got = {w: [] for w in words}
seen = {(nfc(r["word"]), r["passage"]) for r in rows}
n = 0
for line in sys.stdin:
    n += 1
    low = nfc(line).lower()
    for w in words:
        if w.lower() not in low:
            continue
        hits = [m for m in pats[w].finditer(low) if whole(low, m)]
        if not hits:
            continue
        m = hits[0]
        count[w] += len(hits)
        if have[w] + len(got[w]) < MAX_PASSAGES:
            text = re.sub(r"\s+", " ", low[max(0, m.start() - WINDOW):m.end() + WINDOW]).strip()
            if (w, text) not in seen:
                seen.add((w, text))
                got[w].append(dict(word=w, source="cc100", title=f"line {n}",
                                   url=f"https://data.statmt.org/cc-100/{lang}.txt.xz", passage=text))

for w in words:
    rows += got[w]
    print(w, "occurrences:", count[w], "passages:", len(got[w]))
print("lines read:", n)
with open(dest, "w", newline="", encoding="utf-8") as f:
    wr = csv.DictWriter(f, fieldnames=["word", "source", "title", "url", "passage"])
    wr.writeheader()
    wr.writerows(rows)
