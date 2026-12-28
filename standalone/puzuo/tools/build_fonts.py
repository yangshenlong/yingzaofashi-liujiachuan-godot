"""Rebuild the three bundled font subsets from their SIL OFL sources.

The interface can only draw characters that exist in these subsets; anything
else renders as an empty box on every platform. Every change to the interface
text therefore ends with this script (the touch suite audits the result).

The sources are not kept in the repository. Download them from Google Fonts:

    NotoSerifSC-VF.ttf        https://fonts.google.com/noto/specimen/Noto+Serif+SC
    NotoSansSC-VF.ttf         https://fonts.google.com/noto/specimen/Noto+Sans+SC
    MaShanZheng-Regular.ttf   https://fonts.google.com/specimen/Ma+Shan+Zheng

SHA256 of the files the current subsets were built from:

    050080d9255a86808f2945bffac582b31ef32bc36411ce29563b4961670c66f9  NotoSerifSC-VF.ttf
    a3041811a78c361b1de50f953c805e0244951c21c5bd412f7232ef0d899af0da  NotoSansSC-VF.ttf
    6d2546bb189c732a8ca29af9e22457b152387d158aa459e4ac2ce1e51788b7fb  MaShanZheng-Regular.ttf

Usage (needs `pip install fonttools`):

    python tools/build_fonts.py --sources <dir>            # rewrite project/assets/*.ttf
    python tools/build_fonts.py --sources <dir> --check    # report only, non-zero if stale

The character set is the union of every string literal in project/scripts/*.gd,
the member names in project/assets/joinery.json, and what the current subsets
already cover, so rebuilding never drops a character the Windows build draws.
"""
import argparse
import hashlib
import json
import pathlib
import re
import sys

try:
    from fontTools import subset
    from fontTools.ttLib import TTFont
    from fontTools.varLib import instancer
except ImportError:  # pragma: no cover - the message is the whole point
    sys.exit("fonttools is required: pip install fonttools")

ROOT = pathlib.Path(__file__).resolve().parent.parent
ASSETS = ROOT / "project" / "assets"
SCRIPTS = ROOT / "project" / "scripts"

# The two variable faces are pinned to the weights the interface was designed with.
FONTS = {
    "serif": ("NotoSerifSC-VF.ttf", 650),
    "sans": ("NotoSansSC-VF.ttf", 470),
    "brush": ("MaShanZheng-Regular.ttf", None),
}
SOURCES = {
    "NotoSerifSC-VF.ttf": "050080d9255a86808f2945bffac582b31ef32bc36411ce29563b4961670c66f9",
    "NotoSansSC-VF.ttf": "a3041811a78c361b1de50f953c805e0244951c21c5bd412f7232ef0d899af0da",
    "MaShanZheng-Regular.ttf": "6d2546bb189c732a8ca29af9e22457b152387d158aa459e4ac2ce1e51788b7fb",
}
# Drawn by the interface without appearing in a literal: digits, the space that
# separates columns of a title, and the punctuation the fonts carry in full width.
EXTRA = "".join(chr(c) for c in range(0x20, 0x7F)) + "　！（）＋，／：？～"
LITERAL = re.compile(r'"((?:[^"\\]|\\.)*)"')
COMMENT = re.compile(r"#[^\n]*")


def drawn_characters() -> set:
    """Every character a script or the member data can hand to the fonts."""
    chars = set(EXTRA)
    for script in sorted(SCRIPTS.glob("*.gd")):
        for literal in LITERAL.finditer(COMMENT.sub("", script.read_text(encoding="utf-8"))):
            chars.update(literal.group(1))
    data = json.loads((ASSETS / "joinery.json").read_text(encoding="utf-8"))
    for record in data:
        chars.update(record["name"])
    chars.discard("\n")
    return chars


def covered(font_path: pathlib.Path) -> set:
    return {chr(cp) for cp in TTFont(font_path).getBestCmap()} if font_path.exists() else set()


def build(key: str, source_dir: pathlib.Path, chars: set) -> TTFont:
    file_name, weight = FONTS[key]
    font = TTFont(source_dir / file_name)
    # Keep the source's own timestamp: a rebuild from the same inputs gives the
    # same bytes, so a face that gained nothing stays out of the diff.
    font.recalcTimestamp = False
    if weight is not None:
        # Leaves the name table alone, as the published subsets do, and only
        # updates the weight class: the names still read "ExtraLight" / "Thin".
        instancer.instantiateVariableFont(font, {"wght": weight}, inplace=True)
    # pyftsubset's defaults otherwise: the standard layout features (so vertical
    # forms and punctuation spacing still work) and the English name records.
    options = subset.Options()
    options.hinting = False            # mobile renderers ignore it; saves a third of the file
    options.name_IDs = ["*"]           # keep the licence and version strings
    options.notdef_outline = True
    subsetter = subset.Subsetter(options)
    subsetter.populate(unicodes={ord(c) for c in chars})
    subsetter.subset(font)
    return font


def main() -> int:
    sys.stdout.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--sources", required=True, type=pathlib.Path, help="directory holding the three source fonts")
    parser.add_argument("--check", action="store_true", help="report whether the subsets cover the text; write nothing")
    args = parser.parse_args()
    for name, digest in SOURCES.items():
        path = args.sources / name
        if not path.exists():
            sys.exit(f"missing source font: {path}")
        actual = hashlib.sha256(path.read_bytes()).hexdigest()
        if actual != digest:
            sys.exit(f"{name} is not the recorded source ({actual[:12]}...); update SOURCES if the change is intended")
    drawn = drawn_characters()
    print(f"characters drawn by the interface: {len(drawn)}")
    if args.check:
        # Same rule as the in-app audit: a character must be in the serif or the sans
        # face. The brush face only ever draws a few fixed titles.
        have = set()
        for key in ("serif", "sans"):
            have |= covered(ASSETS / f"{key}.ttf")
        missing = sorted(drawn - have)
        print(f"TEXT_AUDIT missing={len(missing)} {''.join(missing)}")
        return 1 if missing else 0
    # Never drop a character the current subsets already cover.
    for key in FONTS:
        drawn |= covered(ASSETS / f"{key}.ttf")
    for key in FONTS:
        target = ASSETS / f"{key}.ttf"
        font = build(key, args.sources, drawn)
        missing = sorted(c for c in drawn if ord(c) not in font.getBestCmap())
        if missing and key != "brush":
            sys.exit(f"{key}: the source font lacks {len(missing)} needed characters: {''.join(missing)}")
        if missing:
            print(f"{key}: {len(missing)} characters are not in this source font: {''.join(missing)}")
        font.save(target)
        print(f"{key}: wrote {target.name} ({target.stat().st_size} bytes, {len(font.getGlyphOrder())} glyphs)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
