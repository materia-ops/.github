#!/usr/bin/env python3
"""Writes palette.css from palette.json and fonts.json.

Usage: palette/build.py           check the colours, then write palette.css
       palette/build.py --check   check the colours and that palette.css is up
                                  to date, and change nothing

Ends with exit code 1 and a list of what is wrong when a colour is not written
as #RRGGBB, when two colours that belong together have too little contrast
(WCAG 2.2: 4.5 for text, 3 for icons, edges and charts), or, with --check, when
palette.css does not match the two files it is made from.
"""
import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
MODES = ("dark", "light")
GROUNDS = ["bg-sunken", "bg-page", "bg-raised", "bg-hover", "bg-overlay", "bg-selected"]
STATES = ["danger", "warning", "success", "info"]
SYNTAX = ["keyword", "string", "number", "function", "variable", "comment"]


def pairs():
    """Every (colour, background, lowest contrast) the palette promises."""
    for name in ["text-heading", "text-body", "text-muted", "link", "link-hover", "accent-text"]:
        yield from ((name, ground, 4.5) for ground in GROUNDS)
    for state in STATES:
        box = f"{state}-bg"
        yield from ((f"{state}-text", ground, 4.5) for ground in ["bg-page", "bg-raised", "bg-overlay", box])
        yield from ((f"{state}-mark", ground, 3) for ground in ["bg-page", "bg-raised", box])
        yield from ((name, box, 4.5) for name in ["text-heading", "text-body", "link-in-box", "link-in-box-hover"])
    for name in ["brand", *(f"syntax-{kind}" for kind in SYNTAX)]:
        yield from ((name, ground, 4.5) for ground in ["bg-sunken", "bg-page", "bg-raised"])
    for fill in ["accent", "danger"]:
        yield from ((f"on-{fill}", ground, 4.5) for ground in [f"{fill}-fill", f"{fill}-fill-hover"])
    charts = [f"chart-{n}" for n in range(1, 7)]
    for name in ["accent-fill", "border-control", "focus", "chart-other", *charts]:
        yield from ((name, ground, 3) for ground in ["bg-page", "bg-raised"])


def luminance(colour):
    channels = [int(colour[i : i + 2], 16) / 255 for i in (1, 3, 5)]
    linear = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in channels]
    return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]


def contrast(one, other):
    low, high = sorted((luminance(one), luminance(other)))
    return (high + 0.05) / (low + 0.05)


def problems(palette):
    wrong = [
        f"{name}: {mode} is not a #RRGGBB colour"
        for name, colour in palette.items()
        for mode in MODES
        if not re.fullmatch(r"#[0-9A-F]{6}", colour.get(mode, ""))
    ]
    missing = {name for pair in pairs() for name in pair[:2]} - palette.keys()
    wrong += [f"{name}: missing" for name in sorted(missing)]
    if wrong:
        return wrong
    for name, ground, least in pairs():
        for mode in MODES:
            ratio = contrast(palette[name][mode], palette[ground][mode])
            if ratio < least:
                wrong.append(f"{name} on {ground}, {mode}: contrast {ratio:.2f}, needs {least}")
    return wrong


def css(palette, fonts):
    def block(selector, mode, first=()):
        lines = [*first, *(f"  --materia-{name}: {colour[mode]};" for name, colour in palette.items())]
        return "\n".join([f"{selector} {{", f"  color-scheme: {mode};", *lines, "}"])

    note = "/* Made by build.py from palette.json and fonts.json. Change them there. */"
    families = [f"  --materia-font-{name}: {font['css']};" for name, font in fonts.items()]
    return "\n\n".join([note, block(":root", "dark", families), block(':root[data-theme="light"]', "light")]) + "\n"


def main():
    if sys.argv[1:] not in ([], ["--check"]):
        sys.exit(__doc__)
    palette, fonts = (json.loads((HERE / name).read_text(encoding="utf-8")) for name in ("palette.json", "fonts.json"))
    wrong = problems(palette)
    if wrong:
        sys.exit("\n".join(wrong))
    made, target = css(palette, fonts), HERE / "palette.css"
    if not sys.argv[1:]:
        target.write_text(made, encoding="utf-8", newline="\n")
    elif not target.exists() or target.read_text(encoding="utf-8") != made:
        sys.exit("palette.css does not match palette.json and fonts.json: run palette/build.py")
    print(f"ok: {len(palette)} colours, {len(list(pairs()))} pairs, dark and light; {len(fonts)} fonts")


if __name__ == "__main__":
    main()
