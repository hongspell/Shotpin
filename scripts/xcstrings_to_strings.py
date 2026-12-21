#!/usr/bin/env python3
"""Convert Localizable.xcstrings into <lang>.lproj/Localizable.strings.

Only used by the SwiftPM build (scripts/build-app.sh); Xcode compiles .xcstrings natively.
Usage: xcstrings_to_strings.py <Localizable.xcstrings> <Resources dir>
"""
import json
import os
import sys


def escape(text):
    return text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")


def main():
    source, out_dir = sys.argv[1], sys.argv[2]
    with open(source, encoding="utf-8") as handle:
        catalog = json.load(handle)
    tables = {}
    for key, entry in catalog["strings"].items():
        for lang, loc in entry.get("localizations", {}).items():
            tables.setdefault(lang, {})[key] = loc["stringUnit"]["value"]
    for lang, table in tables.items():
        lproj = os.path.join(out_dir, lang + ".lproj")
        os.makedirs(lproj, exist_ok=True)
        with open(os.path.join(lproj, "Localizable.strings"), "w", encoding="utf-8") as handle:
            for key in sorted(table):
                handle.write('"%s" = "%s";\n' % (escape(key), escape(table[key])))


if __name__ == "__main__":
    main()
