#!/usr/bin/env python3
"""The words of the game, written once (plan step 4.2).

Reads ios/JerusalemCat/Localizable.xcstrings - the one place every player text
is written, English as the key itself (the source language) and Hebrew beside
it - and writes Android's two strings.xml from it:

    <out>/values/strings.xml      English
    <out>/values-iw/strings.xml   Hebrew (iw is Android's old code for he)

A text that only the Android trial has (its loading line, its speed line) lives
in android_only_texts.json beside this script, in both languages, and is
written into the same two files. Nothing else may be written by hand into a
strings.xml: the build makes them, into the build folder, and they are not
kept in the repository.

Every key must have both languages, and the same things to fill in (%@, %lld)
in both, or this fails and so does the build. Apple fill-ins become Android's
numbered ones (%1$s, %1$d) in the order they stand, so a translation may put
them where its grammar wants them.

Run by hand to check, without writing:
    python3 android/tools/words.py --check
"""

import argparse
import hashlib
import json
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path
from xml.sax.saxutils import escape

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
DEFAULT_XCSTRINGS = REPO / "ios" / "JerusalemCat" / "Localizable.xcstrings"
DEFAULT_EXTRAS = HERE / "android_only_texts.json"

# What a resource is called in code. "Jerusalem Cat" is the app's name, which
# the manifest already asks for by that name.
FIXED_NAMES = {"Jerusalem Cat": "app_name"}

APPLE_SPECIFIER = re.compile(r"%(@|lld|ld|d|f)|%%")


def specifiers(text):
    """The fill-ins of a text, as Android kinds: s, d or f, in order."""
    kinds = []
    for match in APPLE_SPECIFIER.finditer(text):
        if match.group(0) == "%%":
            continue
        kinds.append({"@": "s", "lld": "d", "ld": "d", "d": "d", "f": "f"}[match.group(1)])
    return kinds


def to_android(text):
    """Apple fill-ins to Android's numbered ones; everything else as it stands."""
    number = 0

    def replace(match):
        nonlocal number
        if match.group(0) == "%%":
            return "%%"
        number += 1
        kind = {"@": "s", "lld": "d", "ld": "d", "d": "d", "f": "f"}[match.group(1)]
        return f"%{number}${kind}"

    return APPLE_SPECIFIER.sub(replace, text)


def resource_name(key):
    if key in FIXED_NAMES:
        return FIXED_NAMES[key]
    # The fill-ins are not part of the name: "Streak %lld" is R.string.streak.
    bare = APPLE_SPECIFIER.sub(" ", key)
    name = re.sub(r"[^a-z0-9]+", "_", bare.lower()).strip("_")
    if not name:
        name = "text"
    if name[0].isdigit():
        name = "t_" + name
    if len(name) > 48:
        name = name[:41].rstrip("_") + "_" + hashlib.sha1(key.encode()).hexdigest()[:6]
    return name


def android_value(text):
    """A text as Android's resource compiler wants it, inside the XML escaping."""
    text = to_android(text)
    text = text.replace("\\", "\\\\").replace("\n", "\\n").replace("\t", "\\t")
    text = text.replace("'", "\\'").replace('"', '\\"')
    if text[:1] in "@?":
        text = "\\" + text
    if text != text.strip():
        text = '"' + text + '"'
    return escape(text)


def read_texts(xcstrings_path, extras_path):
    """Every text as (name, english, hebrew, where it came from). Fails loudly."""
    catalog = json.loads(Path(xcstrings_path).read_text(encoding="utf-8"))
    if catalog.get("sourceLanguage") != "en":
        raise SystemExit(f"{xcstrings_path}: source language is not en; the keys are not the English")
    texts = []
    problems = []
    for key, entry in catalog["strings"].items():
        localizations = entry.get("localizations", {})
        english = localizations.get("en", {}).get("stringUnit", {}).get("value", key)
        hebrew = localizations.get("he", {}).get("stringUnit", {}).get("value")
        if not english.strip():
            problems.append(f"{key!r}: no English")
        if not hebrew or not hebrew.strip():
            problems.append(f"{key!r}: no Hebrew")
            continue
        if specifiers(english) != specifiers(hebrew):
            problems.append(
                f"{key!r}: fill-ins differ, English {specifiers(english)} Hebrew {specifiers(hebrew)}"
            )
            continue
        texts.append((resource_name(key), english, hebrew, key))

    extras = json.loads(Path(extras_path).read_text(encoding="utf-8"))
    for name, pair in extras.items():
        english, hebrew = pair.get("en"), pair.get("he")
        if not english or not hebrew:
            problems.append(f"android-only {name!r}: needs both en and he")
            continue
        # These are already written the Android way (%1$d), so they are checked as they stand.
        if sorted(re.findall(r"%(\d+)\$([sdf])", english)) != sorted(re.findall(r"%(\d+)\$([sdf])", hebrew)):
            problems.append(f"android-only {name!r}: fill-ins differ")
            continue
        texts.append((name, english, hebrew, f"android-only {name}"))

    by_name = {}
    for name, english, hebrew, source in texts:
        if name in by_name and by_name[name] != source:
            # Two texts that slug to one name (say, with and without "!") each
            # get a short mark of their own key, so neither steals the name.
            marked = name[:41].rstrip("_") + "_" + hashlib.sha1(source.encode()).hexdigest()[:6]
            texts[texts.index((name, english, hebrew, source))] = (marked, english, hebrew, source)
            first = next(t for t in texts if t[0] == name)
            marked_first = name[:41].rstrip("_") + "_" + hashlib.sha1(first[3].encode()).hexdigest()[:6]
            texts[texts.index(first)] = (marked_first, first[1], first[2], first[3])
            by_name[marked] = source
            by_name[marked_first] = first[3]
            del by_name[name]
        else:
            by_name[name] = source

    names = [name for name, _, _, _ in texts]
    if len(names) != len(set(names)):
        problems.append("two texts still share a resource name")
    for name in names:
        if not re.fullmatch(r"[a-z][a-z0-9_]*", name):
            problems.append(f"{name!r} is not a name Android takes")
    if problems:
        raise SystemExit("words: " + "\nwords: ".join(problems))
    return texts


def render(texts, language):
    lines = [
        '<?xml version="1.0" encoding="utf-8"?>',
        "<!-- Made by android/tools/words.py from ios/JerusalemCat/Localizable.xcstrings",
        "     and android/tools/android_only_texts.json. Do not edit; write the text there. -->",
        "<resources>",
    ]
    for name, english, hebrew, source in texts:
        value = english if language == "en" else hebrew
        if source.startswith("android-only "):
            # Already Android's fill-ins; only the escaping is still to do.
            value = value.replace("\\", "\\\\").replace("\n", "\\n").replace("'", "\\'").replace('"', '\\"')
            rendered = escape(value)
        else:
            rendered = android_value(value)
        lines.append(f'    <string name="{name}">{rendered}</string>')
    lines.append("</resources>")
    return "\n".join(lines) + "\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--xcstrings", default=str(DEFAULT_XCSTRINGS))
    parser.add_argument("--extras", default=str(DEFAULT_EXTRAS))
    parser.add_argument("--out", help="folder to write values/ and values-iw/ into")
    parser.add_argument("--check", action="store_true", help="check both languages, write nothing")
    args = parser.parse_args()

    texts = read_texts(args.xcstrings, args.extras)
    from_catalog = sum(1 for t in texts if not t[3].startswith("android-only "))
    print(
        f"words: {from_catalog} texts from Localizable.xcstrings, "
        f"{len(texts) - from_catalog} Android-only, every one in English and Hebrew"
    )
    if args.check or not args.out:
        # Both files must at least be whole XML before the build trusts them.
        for language in ("en", "he"):
            ET.fromstring(render(texts, language))
        print("words: both strings.xml are whole XML; nothing written")
        return 0
    out = Path(args.out)
    for folder, language in (("values", "en"), ("values-iw", "he")):
        path = out / folder / "strings.xml"
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(render(texts, language), encoding="utf-8")
        print(f"words: wrote {path} ({len(texts)} strings)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
