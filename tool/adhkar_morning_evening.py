"""Morning and evening adhkar, curated from Hisn al-Muslim chapter 27.

The book gives one list for both times and notes the evening wording inside
brackets, e.g. [وإذا أمسى قال: أمسينا وأمسى الملك لله]. Here each item says
whether it is said in the morning, the evening or both, and how the evening
wording differs, using only what the book itself states:

  "evening_subs": exact replacements applied to the morning text, taken from
                  the book's note (e.g. أصبحتُ -> أمسيتُ). The build fails if a
                  replacement does not match, so nothing changes silently.
  "evening_text": the full evening wording when the book spells it out.
  "parts":        Quran passages, written verse by verse with their numbers.

Text is taken from the API item (`hisn`) and cleaned by build_adhkar.clean.
"""

BASMALA = "بِسْمِ اللَّهِ الرَّحْمَنِ الرَّحِيمِ"

SPEC = [
    {
        "hisn": 75, "title": "آية الكرسي", "when": "both", "repeat": 1,
        "quran": {"before": "أَعُوذُ بِاللَّهِ مِنَ الشَّيْطَانِ الرَّجِيمِ", "first_verse": 255},
    },
    {
        "hisn": 76, "title": "سورة الإخلاص", "when": "both", "repeat": 3,
        "quran": {"sura": 0, "basmala": True, "first_verse": 1},
    },
    {
        "hisn": 76, "title": "سورة الفلق", "when": "both", "repeat": 3,
        "quran": {"sura": 1, "basmala": True, "first_verse": 1},
    },
    {
        "hisn": 76, "title": "سورة الناس", "when": "both", "repeat": 3,
        "quran": {"sura": 2, "basmala": True, "first_verse": 1},
    },
    {
        "hisn": 77, "title": "أصبحنا وأصبح الملك لله", "evening_title": "أمسينا وأمسى الملك لله",
        "when": "both", "repeat": 1,
        "evening_subs": [
            ("أَصْبَحْنَا وَأَصْبَحَ", "أَمْسَيْنَا وَأَمْسَى"),
            ("خَيْرَ مَا فِي هَذَا الْيَوْمِ وَخَيرَ مَا بَعْدَهُ", "خَيْرَ مَا فِي هَذِهِ اللَّيْلَةِ وَخَيْرَ مَا بَعْدَهَا"),
            ("شَرِّ مَا فِي هَذَا الْيَوْمِ وَشَرِّ مَا بَعْدَهُ", "شَرِّ مَا فِي هَذِهِ اللَّيْلَةِ وَشَرِّ مَا بَعْدَهَا"),
        ],
    },
    {
        "hisn": 78, "title": "اللهم بك أصبحنا", "evening_title": "اللهم بك أمسينا",
        "when": "both", "repeat": 1,
        "evening_text": "اللَّهُمَّ بِكَ أَمْسَيْنَا، وَبِكَ أَصْبَحْنَا، وَبِكَ نَحْيَا، وَبِكَ نَمُوتُ، وَإِلَيْكَ الْمَصِيرُ",
    },
    {"hisn": 79, "title": "سيد الاستغفار", "when": "both", "repeat": 1},
    {
        "hisn": 80, "title": "اللهم إني أصبحت أشهدك", "evening_title": "اللهم إني أمسيت أشهدك",
        "when": "both", "repeat": 4,
        "evening_subs": [("أَصْبَحْتُ", "أَمْسَيْتُ")],
    },
    {
        "hisn": 81, "title": "شكر النعمة", "when": "both", "repeat": 1,
        "evening_subs": [("مَا أَصْبَحَ بِي", "مَا أَمْسَى بِي")],
    },
    {"hisn": 82, "title": "سؤال العافية في البدن", "when": "both", "repeat": 3},
    # The book says "سبع مرات"; the API's REPEAT field says 1.
    {"hisn": 83, "title": "حسبي الله", "when": "both", "repeat": 7},
    {"hisn": 84, "title": "العفو والعافية", "when": "both", "repeat": 1},
    {"hisn": 85, "title": "اللهم عالم الغيب والشهادة", "when": "both", "repeat": 1},
    {"hisn": 86, "title": "بسم الله الذي لا يضر مع اسمه شيء", "when": "both", "repeat": 3},
    {"hisn": 87, "title": "رضيت بالله ربًّا", "when": "both", "repeat": 3},
    {"hisn": 88, "title": "يا حي يا قيوم", "when": "both", "repeat": 1},
    {
        "hisn": 89, "title": "خير هذا اليوم", "evening_title": "خير هذه الليلة",
        "when": "both", "repeat": 1,
        "evening_text": (
            "أَمْسَيْنَا وَأَمْسَى الْمُلْكُ لِلَّهِ رَبِّ الْعَالَمِينَ، اللَّهُمَّ إِنِّي أَسْأَلُكَ خَيْرَ هَذِهِ اللَّيْلَةِ: "
            "فَتْحَهَا، وَنَصْرَهَا، وَنُورَهَا، وَبَرَكَتَهَا، وَهُدَاهَا، وَأَعُوذُ بِكَ مِنْ شَرِّ مَا فِيهَا وَشَرِّ مَا بَعْدَهَا"
        ),
    },
    {
        "hisn": 90, "title": "أصبحنا على فطرة الإسلام", "evening_title": "أمسينا على فطرة الإسلام",
        "when": "both", "repeat": 1,
        "evening_subs": [("أَصْبَحْنا عَلَى", "أَمْسَيْنَا عَلَى")],
    },
    {"hisn": 91, "title": "سبحان الله وبحمده", "when": "both", "repeat": 100},
    {
        "hisn": 92, "title": "التهليل", "when": "both", "repeat": 10,
        "note": "عشر مرات، أو مرة واحدة عند الكسل",
    },
    {"hisn": 93, "title": "التهليل مئة مرة", "when": "morning", "repeat": 100},
    {"hisn": 94, "title": "سبحان الله وبحمده عدد خلقه", "when": "morning", "repeat": 3},
    {"hisn": 95, "title": "علمًا نافعًا ورزقًا طيبًا", "when": "morning", "repeat": 1},
    {
        "hisn": 96, "title": "الاستغفار", "when": "morning", "repeat": 100,
        "note": "مئة مرة في اليوم",
    },
    {"hisn": 97, "title": "أعوذ بكلمات الله التامات", "when": "evening", "repeat": 3},
    {"hisn": 98, "title": "الصلاة على النبي ﷺ", "when": "both", "repeat": 10},
]

# Filled in by build_adhkar from SPEC and the chapter file.
MORNING = []
EVENING = []
