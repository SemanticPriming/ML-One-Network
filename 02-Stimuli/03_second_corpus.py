"""Second-corpus passages for words that have fewer than 2 passages in the subtitle text.

03_diversity.rmd runs this itself, giving it the words that need passages. Each word is looked
up in Wikipedia, Wiktionary and Wikisource (full-text search through their public API), keeps the
pages where the word really appears as a token, and writes up to 5 passages per word to
<lang>/<lang>_second_corpus.csv. 03_diversity.rmd reads that file and places the passages in
the same semantic space as the subtitle passages (flagged by the `extra_passages` column).

    python3 03_second_corpus.py uk --words words.txt   # one word per line (what 03_diversity does)
    python3 03_second_corpus.py uk el fi               # words with a blank semd in the last results

Run from this folder. Needs only the Python standard library.
"""
import csv, json, os, re, sys, time, unicodedata, urllib.parse, urllib.request

MAX_PASSAGES = 5      # per word
WINDOW = 1000         # characters on each side of the hit
SITES = ("wikipedia", "wiktionary", "wikisource")
UA = "word-passage-research/1.0"
_last = [0.0]

def api(lang, site, **params):
    params.update(action="query", format="json")
    url = f"https://{lang}.{site}.org/w/api.php?" + urllib.parse.urlencode(params)
    for attempt in range(6):
        wait = 1.2 - (time.time() - _last[0])
        if wait > 0: time.sleep(wait)
        _last[0] = time.time()
        try:
            return json.load(urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": UA}), timeout=60))
        except Exception as e:
            time.sleep(5 * (attempt + 1))
    return None

def is_word(w):
    # letters and their vowel signs or marks (isalpha() rejects the marks, which
    # dropped Hindi and other words), with hyphens, apostrophes and joiners
    return bool(w) and all(unicodedata.category(c)[0] in "LM" or c in "-'\u2019\u200c\"" for c in w)

def whole(text, m):
    # \w leaves out vowel signs, so also check no mark touches the match
    near = text[max(0, m.start() - 1):m.start()] + text[m.end():m.end() + 1]
    return not any(unicodedata.category(c)[0] == "M" for c in near)

def passages_for(lang, word):
    # Japanese has no spaces around words; 03_diversity checks the segmentation
    edges = ("", "") if lang == "ja" else (r"(?<!\w)", r"(?!\w)")
    pat = re.compile(edges[0] + re.escape(word) + edges[1], re.I)
    found, seen = [], set()
    for site in SITES:
        d = api(lang, site, list="search", srsearch=f'"{word}"', srlimit=20, srnamespace=0)
        if not d: continue
        if "query" not in d: continue
        titles = [x["title"] for x in d["query"]["search"]]
        for t in titles:
            if len(found) >= MAX_PASSAGES: return found
            if (site, t) in seen: continue
            seen.add((site, t))
            p = api(lang, site, prop="extracts", explaintext=1, exsectionformat="plain", titles=t)
            if not p: continue
            if "query" not in p: continue
            page = next(iter(p["query"]["pages"].values()))
            text = page.get("extract", "")
            m = next((m for m in pat.finditer(text) if whole(text, m)), None)
            if not m: continue
            a, b = max(0, m.start() - WINDOW), min(len(text), m.end() + WINDOW)
            found.append(dict(word=word, source=site, title=t,
                              url=f"https://{lang}.{site}.org/wiki/" + urllib.parse.quote(t.replace(" ", "_")),
                              passage=re.sub(r"\s+", " ", text[a:b]).strip()))
    return found

if __name__ == "__main__":
    args, words_file = sys.argv[1:], None
    if "--words" in args:
        i = args.index("--words")
        words_file = args[i + 1]
        del args[i:i + 2]
    clean = lambda w: w.replace("\xa0", " ").strip()
    key = lambda w: unicodedata.normalize("NFC", w).casefold()
    for lang in args:
        if words_file:
            terms = open(words_file, encoding="utf-8").read().splitlines()
        else:
            src = f"{lang}/{lang}_semantic_diversity.csv"
            terms = [r["term"] for r in csv.DictReader(open(src, encoding="utf-8-sig"))
                     if r["semd"] in ("", "NA")]
        words = sorted({clean(w) for w in terms if " " not in clean(w) and is_word(clean(w))})
        # keep the passages already collected: a word that got its value from them
        # is no longer blank, and would otherwise lose them on the next run
        dest = f"{lang}/{lang}_second_corpus.csv"
        out = []
        if os.path.exists(dest):
            out = list(csv.DictReader(open(dest, encoding="utf-8")))
        have = {key(r["word"]) for r in out}
        new = []
        for w in (w for w in words if key(w) not in have):
            got = passages_for(lang, w)
            print(lang, w, len(got), flush=True)
            new += got
        if not new:
            continue
        with open(dest, "w", newline="", encoding="utf-8") as f:
            wr = csv.DictWriter(f, fieldnames=["word", "source", "title", "url", "passage"])
            wr.writeheader(); wr.writerows(out + new)
