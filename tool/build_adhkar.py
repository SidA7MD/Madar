"""Builds assets/adhkar/adhkar.json from Hisn al-Muslim.

Source: the official API, https://www.hisnmuslim.com/api/ar/<chapter>.json, one file
per chapter, and husn_ar.json for the chapter list.

What this does, so that nothing is a blind copy:
  * The spoken words, inside (( )) in the book, become the dhikr text, word for word.
    Brackets inside them mark extra wording from other narrations and stay as text.
  * Instructions outside them ("يبدأ برجله اليمنى", "ثلاث مرات", notes in [ ]) move
    to `note`; counts written in words become `repeat`.
  * Morning and evening are curated in adhkar_morning_evening.py, using the evening
    wording the book itself gives.
  * Items that need judgement are fixed by hand in adhkar_overrides.py.
  * Chapters that are narrations about virtues or etiquette are left out.
  * Every word of every text must appear in that item's source text (ignoring
    diacritics), or the build fails. Diacritic differences are listed for review.

A person with religious knowledge must still review every text, count and source
before release; "reviewed" stays false until then.

Usage:
    python -I tool/build_adhkar.py <dir with chapter json files> assets/adhkar/adhkar.json
    python -I tool/build_adhkar.py <dir> <out> --report    # items and words to look at
"""

import io
import json
import os
import re
import sys
import unicodedata

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from adhkar_morning_evening import BASMALA, SPEC  # noqa: E402
from adhkar_overrides import OVERRIDES, TITLES  # noqa: E402

EASTERN = str.maketrans("0123456789", "٠١٢٣٤٥٦٧٨٩")
OPEN, CLOSE = chr(0xFD3F), chr(0xFD3E)  # the ornate bracket before a verse, and after it

SKIP_CHAPTERS = {
    27,   # morning and evening: curated in adhkar_morning_evening.py
    50,   # فضل عيادة المريض
    107,  # فضل الصلاة على النبي
    108,  # إفشاء السلام
    130,  # فضل التسبيح والتحميد: the phrases are in other chapters
    131,  # كيف كان النبي يسبح
    132,  # من أنواع الخير والآداب الجامعة
}

SECTIONS = [
    ("أذكار اليوم", ["morning", "evening", 28, 1, 25]),
    ("الصلاة", [15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 26, 32, 33]),
    ("المسجد", [12, 13, 14]),
    ("الطهارة والمنزل واللباس", [6, 7, 8, 9, 10, 11, 2, 3, 4, 5]),
    ("النوم والليل", [29, 30, 31, 110, 111]),
    ("الطعام والصيام", [69, 70, 71, 72, 73, 74, 68, 75, 76]),
    ("السفر", [95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105]),
    ("الهم والكرب والشدائد", [34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 126, 128, 106]),
    ("المرض والموت", [49, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 124, 125, 83]),
    ("المطر والطبيعة", [61, 62, 63, 64, 65, 66, 67]),
    ("الحج والعمرة", [115, 116, 117, 118, 119, 120, 121, 127]),
    ("الاستغفار والتوبة", [129, 85, 92]),
    ("المعاملة والمناسبات", [47, 48, 77, 78, 79, 80, 81, 82, 84, 86, 87, 89, 90, 91, 93, 94,
                             109, 112, 113, 114, 122, 123, 88]),
]

COUNT_WORDS = [
    ("مائة|مئة", 100),
    ("ثلاثا وثلاثين", 33),
    ("اربعا وثلاثين", 34),
    ("عشر", 10),
    ("سبع", 7),
    ("اربع", 4),
    ("ثلاث", 3),
    ("مرتين", 2),
]

INSTRUCTION = re.compile(r"(^|\s)(يقول|ويقول|فيقول|يقرا|ثم|يبدا|يدعو|يصلي|يجمع|ينفث|يضع|يمسح|يفعل|رواه|قال)(\s|:|$)")
MARKS = "ً-ٰٟ"


def nfc(s):
    return unicodedata.normalize("NFC", s)


def bare(s):
    """Letters only: no diacritics or tatweel; alef forms unified."""
    s = re.sub(f"[{MARKS}ـ]", "", nfc(s))
    return re.sub("[إأآٱ]", "ا", s)


def words(s, keep_marks=False):
    s = nfc(s).replace("ـ", "")
    s = re.sub(f"{OPEN}[٠-٩]+{CLOSE}", " ", s)
    s = re.sub(f"[^\\w{MARKS}]+", " ", s)
    toks = [t for t in s.split() if not t.isdigit()]
    return toks if keep_marks else [bare(t) for t in toks]


def parse_repeat(note):
    plain = bare(note)
    for pattern, n in COUNT_WORDS:
        if re.search(pattern, plain):
            return n
    return None


def tidy(s):
    s = nfc(s).replace("ـ", "")
    s = re.sub(r":(?=\S)", ": ", s)
    s = re.sub(r"\s+", " ", s).strip()
    s = re.sub(r"\s+([،,.:؛])", r"\1", s)
    s = re.sub(r"([،,])(\s*[،,])+", r"\1", s)
    return s.strip(" .،,")


def clean(raw):
    """Returns (text, notes) for a raw ARABIC_TEXT."""
    t = re.sub(r"\s+", " ", raw).strip()
    notes = []
    if "((" in t:
        spoken = [re.sub(r"\[\s*([^\]]*?)\s*\]", r"\1", s) for s in re.findall(r"\(\((.*?)\)\)", t)]
        outside = re.sub(r"\(\(.*?\)\)", " ", t)
        text = "، ".join(tidy(s) for s in spoken)
        notes.extend(re.findall(r"\[([^\]]*)\]", outside))
        outside = re.sub(r"\[[^\]]*\]", " ", outside)
        notes.extend(re.findall(r"\(([^()]*)\)", outside))
        rest = tidy(re.sub(r"\([^()]*\)", " ", outside))
        rest = re.sub(r"^(و?يَ?قُولُ|و?يقول|فيقول)[:\s]*", "", rest).strip(" ،,.:")
        if rest and bare(rest) not in ("ويقول", "يقول"):
            notes.append(rest)
    else:
        text = re.sub(r"\[\s*([^\]]*?)\s*\]", r"\1", t)
        m = re.fullmatch(r"\((.*)\)\s*\.?", text)
        if m and m.group(1).count("(") == m.group(1).count(")"):
            text = m.group(1)
        tail = re.search(r"\(([^()]*)\)\s*\.?\s*$", text)
        if tail and parse_repeat(tail.group(1)) is not None:
            notes.append(tail.group(1))
            text = text[: tail.start()]
    return tidy(text), [n for n in (tidy(n) for n in notes) if n]


def verse_marker(n):
    return f"{OPEN}{str(n).translate(EASTERN)}{CLOSE}"


def quran(passage, first_verse):
    """A passage with '*' between verses -> each verse followed by its number."""
    verses = [tidy(v) for v in passage.split("*")]
    return " ".join(f"{v} {verse_marker(first_verse + i)}" for i, v in enumerate(verses))


def quran_text(raw, passages, before=""):
    found = re.findall(f"{OPEN}(.*?){CLOSE}", raw, flags=re.S)
    parts = []
    for index, first, basmala in passages:
        text = quran(found[index], first)
        parts.append(f"{BASMALA} {text}" if basmala else text)
    text = " ".join(parts)
    return f"{before}. {text}" if before else text


def apply_replacements(hisn_id, text, replacements):
    for old, new in replacements:
        old, new = nfc(old), nfc(new)
        if old not in text:
            sys.exit(f"hisn {hisn_id}: replacement not found: {old!r}")
        text = text.replace(old, new)
    return tidy(text)


def from_item(hisn_id, raw, api_repeat):
    """The cleaned item before any override."""
    text, notes = clean(raw)
    repeat = api_repeat if isinstance(api_repeat, int) and api_repeat > 0 else 1
    for n in notes:
        r = parse_repeat(n)
        if r:
            repeat = r
    if "((" in raw:
        after = raw.rsplit("))", 1)[-1]
        r = parse_repeat(re.sub(r"\(.*?\)|\[.*?\]", "", after))
        if r:
            repeat = r
    # Drop notes that only restate the count ("ثلاث مرات").
    notes = [n for n in notes if not (parse_repeat(n) and len(words(n)) <= 3)]
    return {"text": text, "repeat": repeat, "note": "؛ ".join(notes), "source_id": hisn_id, "raw": raw}


def build_item(item):
    hisn_id, raw = item["ID"], item["ARABIC_TEXT"]
    override = OVERRIDES.get(hisn_id)
    if override == "skip":
        return []
    if isinstance(override, list):
        out = []
        for n, part in enumerate(override, 1):
            entry = {"repeat": 1, "note": "", "source_id": hisn_id, "raw": raw, "id": f"hisn_{hisn_id}_{n}"}
            entry.update({k: (nfc(v) if isinstance(v, str) else v) for k, v in part.items()})
            entry["text"] = tidy(entry["text"])
            out.append(entry)
        return out
    entry = dict(from_item(hisn_id, raw, item.get("REPEAT")), id=f"hisn_{hisn_id}")
    if isinstance(override, dict):
        o = dict(override)
        if "quran" in o:
            q = o.pop("quran")
            entry["text"] = quran_text(raw, q["passages"], q.get("before", ""))
        if "replace" in o:
            entry["text"] = apply_replacements(hisn_id, entry["text"], o.pop("replace"))
        if "cut_after" in o:
            # Drop everything after this phrase (e.g. other narrations kept in the note).
            end = nfc(o.pop("cut_after"))
            if end not in entry["text"]:
                sys.exit(f"hisn {hisn_id}: cut_after not found: {end!r}")
            entry["text"] = entry["text"][: entry["text"].index(end) + len(end)]
        if "text" in o:
            entry["text"] = tidy(o.pop("text"))
        entry.update({k: (nfc(v) if isinstance(v, str) else v) for k, v in o.items()})
    return [entry]


def morning_evening(by_id):
    morning, evening = [], []
    for spec in SPEC:
        raw = by_id[spec["hisn"]]["ARABIC_TEXT"]
        if "quran" in spec:
            q = spec["quran"]
            text = quran_text(raw, [(q.get("sura", 0), q["first_verse"], q.get("basmala", False))], q.get("before", ""))
        else:
            text, _ = clean(raw)
        base = {"title": spec["title"], "repeat": spec["repeat"], "note": spec.get("note", ""),
                "source_id": spec["hisn"], "raw": raw}
        if spec["when"] in ("both", "morning"):
            morning.append(dict(base, text=text, id=f"morning_{len(morning) + 1}"))
        if spec["when"] in ("both", "evening"):
            if "evening_text" in spec:
                etext = tidy(spec["evening_text"])
            else:
                etext = apply_replacements(spec["hisn"], text, spec.get("evening_subs", []))
            evening.append(dict(base, text=etext, title=spec.get("evening_title", spec["title"]),
                                id=f"evening_{len(evening) + 1}"))
    return morning, evening


def check_words(entry):
    """Every word must come from the source. Returns (unknown words, diacritic differences)."""
    source_bare = set(words(entry["raw"]))
    source_marked = set(words(entry["raw"], keep_marks=True))
    unknown, marks = [], []
    for marked in words(entry["text"], keep_marks=True):
        if bare(marked) not in source_bare:
            unknown.append(marked)
        elif marked not in source_marked:
            marks.append(marked)
    return unknown, marks


def needs_look(text):
    reasons = []
    if re.search(r"[()\[\]]", text):
        reasons.append("brackets")
    if "*" in text:
        reasons.append("verse stars")
    if INSTRUCTION.search(bare(text)):
        reasons.append("instruction words")
    if "..." in text or "…" in text:
        reasons.append("ellipsis")
    return reasons


def source_label(hisn_id):
    return f"حصن المسلم، رقم {str(hisn_id).translate(EASTERN)}"


def load(src, cid):
    with io.open(f"{src}/{cid}.json", encoding="utf-8-sig") as f:
        (title, items), = json.load(f).items()
    return title, items


def main(src, out, report=False):
    with io.open(f"{src}/husn_ar.json", encoding="utf-8-sig") as f:
        index = list(json.load(f).values())[0]
    titles = {c["ID"]: c["TITLE"] for c in index}

    categories, problems, review = {}, [], []

    def finish(cat_id, title, entries):
        items = []
        for e in entries:
            kind = e.get("kind", "dhikr")
            items.append({
                "id": e["id"],
                "kind": kind,
                "title": e.get("title", ""),
                "text": e["text"],
                "repeat": 1 if kind == "guidance" else e.get("repeat", 1),
                "note": e.get("note", ""),
                "virtue": e.get("virtue", ""),
                "source": source_label(e["source_id"]),
            })
            unknown, marks = check_words(e)
            if unknown:
                problems.append(f"{e['id']} (hisn {e['source_id']}): words not in source: {' '.join(unknown)}")
            if marks:
                review.append(f"{e['id']}: diacritics differ from source: {' '.join(marks)}")
            if kind == "dhikr":
                reasons = needs_look(e["text"])
                if reasons:
                    review.append(f"{e['id']}: {', '.join(reasons)}: {e['text'][:120]}")
        categories[cat_id] = {"id": cat_id, "title": title, "items": items}

    _, ch27 = load(src, 27)
    morning, evening = morning_evening({i["ID"]: i for i in ch27})
    finish("morning", "أذكار الصباح", morning)
    finish("evening", "أذكار المساء", evening)

    for c in index:
        cid = c["ID"]
        if cid in SKIP_CHAPTERS:
            continue
        _, items = load(src, cid)
        entries = [e for item in items for e in build_item(item)]
        if not entries:
            continue
        title = TITLES.get(cid) or re.sub(r"\s+", " ", unicodedata.normalize("NFKC", titles[cid])).replace("ُ", "").strip()
        finish(f"c{cid}", title, entries)

    def key(k):
        return k if isinstance(k, str) else f"c{k}"

    placed, sections = set(), []
    for name, ids in SECTIONS:
        keys = [key(k) for k in ids if key(k) in categories]
        placed.update(keys)
        sections.append({"title": name, "categories": [categories[k] for k in keys]})
    others = [v for k, v in categories.items() if k not in placed]
    if others:
        sections.append({"title": "أحوال أخرى", "categories": others})

    ids = [i["id"] for s in sections for c in s["categories"] for i in c["items"]]
    dupes = sorted({i for i in ids if ids.count(i) > 1})
    if dupes:
        problems.append(f"duplicate ids: {dupes}")

    if report:
        sys.stdout.reconfigure(encoding="utf-8")
        print("\n".join(problems + review))
        print(f"{len(problems)} problems, {len(review)} to review")
        return
    if problems:
        sys.stdout.reconfigure(encoding="utf-8")
        sys.exit("\n".join(problems))

    doc = {
        "version": 2,
        "source": "حصن المسلم من أذكار الكتاب والسنة، سعيد بن علي بن وهف القحطاني (hisnmuslim.com)",
        "reviewed": False,
        "sections": sections,
    }
    with io.open(out, "w", encoding="utf-8", newline="\n") as f:
        json.dump(doc, f, ensure_ascii=False, indent=2)
        f.write("\n")
    n_cat = sum(len(s["categories"]) for s in sections)
    print(f"wrote {len(sections)} sections, {n_cat} categories, {len(ids)} items ({len(review)} notes for review)")


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if len(args) != 2:
        sys.exit(__doc__)
    main(args[0], args[1], report="--report" in sys.argv)
