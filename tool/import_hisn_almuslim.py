"""Builds assets/adhkar/adhkar.json from Hisn al-Muslim chapter files.

The text is copied verbatim from the official API (https://www.hisnmuslim.com/api/ar/<id>.json);
only surrounding whitespace is trimmed. Each item cites its number in Hisn al-Muslim.
A person with religious knowledge must still review every text, count and source
before the app ships (see "Adhkar content" in the build documentation).

Usage:
    curl -o <dir>/<id>.json https://www.hisnmuslim.com/api/ar/<id>.json   (for each id below)
    python -I tool/import_hisn_almuslim.py <dir> assets/adhkar/adhkar.json
"""

import io
import json
import sys

# (category id, title, [chapter ids]) in display order.
CATEGORIES = [
    ("morning_evening", "أذكار الصباح والمساء", [27]),
    ("after_prayer", "الأذكار بعد الصلاة", [25]),
    ("sleep", "أذكار النوم", [28]),
    ("waking", "أذكار الاستيقاظ", [1]),
    ("mosque", "أذكار المسجد", [12, 13, 14]),
    ("food", "أذكار الطعام", [69, 70]),
    ("travel", "أذكار السفر", [96, 102, 104, 105]),
]

EASTERN_DIGITS = str.maketrans("0123456789", "٠١٢٣٤٥٦٧٨٩")


def load_chapter(path):
    with io.open(path, encoding="utf-8-sig") as f:
        data = json.load(f)
    if not isinstance(data, dict) or len(data) != 1:
        raise ValueError(f"{path}: expected one chapter")
    (title, items), = data.items()
    if not isinstance(items, list) or not items:
        raise ValueError(f"{path}: no items")
    return title, items


def main(src_dir, out_path):
    categories = []
    seen = set()
    for cat_id, cat_title, chapters in CATEGORIES:
        out_items = []
        for chapter in chapters:
            chapter_title, items = load_chapter(f"{src_dir}/{chapter}.json")
            for n, item in enumerate(items, 1):
                hisn_id = item["ID"]
                if not isinstance(hisn_id, int):
                    raise ValueError(f"chapter {chapter}: bad ID {hisn_id!r}")
                text = str(item["ARABIC_TEXT"]).strip()
                repeat = item.get("REPEAT")
                if not text:
                    raise ValueError(f"item {hisn_id}: empty text")
                if not isinstance(repeat, int) or repeat < 1:
                    repeat = 1
                item_id = f"hisn_{hisn_id}"
                if item_id in seen:
                    continue
                seen.add(item_id)
                label = chapter_title if len(chapters) > 1 else f"الذكر {str(n).translate(EASTERN_DIGITS)}"
                out_items.append({
                    "id": item_id,
                    "label": label,
                    "text": text,
                    "repeat": repeat,
                    "source": f"حصن المسلم، رقم {str(hisn_id).translate(EASTERN_DIGITS)}",
                })
        categories.append({"id": cat_id, "title": cat_title, "items": out_items})

    doc = {
        "version": 1,
        "source": "حصن المسلم من أذكار الكتاب والسنة، سعيد بن علي بن وهف القحطاني (hisnmuslim.com)",
        "reviewed": False,
        "categories": categories,
    }
    with io.open(out_path, "w", encoding="utf-8", newline="\n") as f:
        json.dump(doc, f, ensure_ascii=False, indent=2)
        f.write("\n")
    total = sum(len(c["items"]) for c in categories)
    print(f"wrote {len(categories)} categories, {total} items to {out_path}")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
