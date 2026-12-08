"""Second-corpus passages for words that have fewer than 2 passages in the subtitle text.

Reads the words with a blank `semd` from <lang>_semantic_diversity.csv, looks each one up in
Wikipedia, Wiktionary and Wikisource (full-text search through their public API), keeps the
pages where the word really appears as a token, and writes up to 5 passages per word to
<lang>/<lang>_second_corpus.csv. 03_diversity.rmd reads that file and places the passages in
the same semantic space as the subtitle passages (flagged by the `extra_passages` column).

    python3 04_second_corpus.py uk el fi

Run from this folder. Needs only the Python standard library.
"""
import csv, json, os, re, sys, time, urllib.parse, urllib.request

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

def passages_for(lang, word):
    pat = re.compile(r"(?<!\w)" + re.escape(word) + r"(?!\w)", re.I)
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
            m = pat.search(text)
            if not m: continue
            a, b = max(0, m.start() - WINDOW), min(len(text), m.end() + WINDOW)
            found.append(dict(word=word, source=site, title=t,
                              url=f"https://{lang}.{site}.org/wiki/" + urllib.parse.quote(t.replace(" ", "_")),
                              passage=re.sub(r"\s+", " ", text[a:b]).strip()))
    return found

if __name__ == "__main__":
    for lang in sys.argv[1:]:
        src = f"{lang}/{lang}_semantic_diversity.csv"
        rows = list(csv.DictReader(open(src, encoding="utf-8-sig")))
        words = sorted({r["term"].replace("\xa0", " ").strip() for r in rows
                        if r["semd"] in ("", "NA") and " " not in r["term"].replace("\xa0", " ").strip()
                        and r["term"].strip("\xa0 ").replace("-", "").isalpha()})
        # keep the passages already collected: a word that got its value from them
        # is no longer blank, and would otherwise lose them on the next run
        dest = f"{lang}/{lang}_second_corpus.csv"
        out = []
        if os.path.exists(dest):
            out = list(csv.DictReader(open(dest, encoding="utf-8")))
        have = {r["word"] for r in out}
        for w in (w for w in words if w not in have):
            got = passages_for(lang, w)
            print(lang, w, len(got), flush=True)
            out += got
        with open(f"{lang}/{lang}_second_corpus.csv", "w", newline="", encoding="utf-8") as f:
            wr = csv.DictWriter(f, fieldnames=["word", "source", "title", "url", "passage"])
            wr.writeheader(); wr.writerows(out)
