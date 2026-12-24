"""Keeps only the characters the app needs from Inter (Latin, digits, symbols),
so the first download on a phone is smaller. Arabic comes from Vazirmatn.

Run from the project root:

    python -I tool/subset_fonts.py make <folder with the full Inter .ttf files>
    python -I tool/subset_fonts.py check

`make` writes assets/fonts/Inter/ (source: Inter 4.1, extras/ttf in the
official release zip, or the files in git before version 1.2.1), then runs
`check`. `check` fails if a character used by the app is in no bundled font.

Requires fontTools. Inter's licence (OFL 1.1, no reserved name) allows this.
"""

import pathlib
import re
import sys

from fontTools import subset
from fontTools.ttLib import TTFont

INTER = pathlib.Path('assets/fonts/Inter')
VAZIRMATN = pathlib.Path('assets/fonts/Vazirmatn')
WEIGHTS = ('Regular', 'Medium', 'SemiBold', 'Bold')

RANGES = (
    (0x0020, 0x007E),  # basic Latin
    (0x00A0, 0x017F),  # accented Latin, ± × ² ° ·
    (0x2000, 0x206F),  # dashes, quotes, bullets, ellipsis, direction marks
    (0x2070, 0x209F),  # superscripts and subscripts
    (0x20AC, 0x20AC),  # euro
    (0x2122, 0x2122),  # trade mark
    (0x2190, 0x2199),  # arrows
    (0x2212, 0x2212),  # minus
    (0x2248, 0x2248),  # almost equal
    (0x2260, 0x2265),  # not equal, less/greater or equal
    (0x2713, 0x2713),  # check mark
    (0xFFFD, 0xFFFD),  # replacement character
)

# Text sources: the app, the calculation package and the web loading screen.
SOURCES = ('lib/**/*.dart', 'packages/malnutrition_zscore/lib/**/*.dart',
           'web/index.html')


def make(source):
    options = subset.Options()
    options.layout_features = subset.Options().layout_features + ['tnum', 'case']
    options.hinting = False  # phones and the web renderer do not use it
    options.name_IDs = ['*']
    options.notdef_outline = True
    unicodes = [c for lo, hi in RANGES for c in range(lo, hi + 1)]
    for weight in WEIGHTS:
        name = f'Inter-{weight}.ttf'
        before = source / name
        font = subset.load_font(str(before), options)
        subsetter = subset.Subsetter(options)
        subsetter.populate(unicodes=unicodes)
        subsetter.subset(font)
        subset.save_font(font, str(INTER / name), options)
        print(f'{name}: {before.stat().st_size // 1024} KB -> '
              f'{(INTER / name).stat().st_size // 1024} KB')


def used_characters():
    used = set()
    for pattern in SOURCES:
        for path in pathlib.Path('.').glob(pattern):
            text = path.read_text(encoding='utf-8')
            used.update(ord(c) for c in text)
            for code in re.findall(r'\\u\{?([0-9A-Fa-f]{4,6})', text):
                used.add(int(code, 16))
    return {c for c in used if c >= 0x20}


def check():
    used = used_characters()
    failed = False
    for weight in WEIGHTS:
        inter = TTFont(INTER / f'Inter-{weight}.ttf')
        vazirmatn = TTFont(VAZIRMATN / f'Vazirmatn-NL-{weight}.ttf')
        if 'tnum' not in {r.FeatureTag for r in
                          inter['GSUB'].table.FeatureList.FeatureRecord}:
            failed = True
            print(f'Inter-{weight}: tabular digits (tnum) missing')
        missing = used - set(inter.getBestCmap()) - set(vazirmatn.getBestCmap())
        if missing:
            failed = True
            print(f'{weight}: not in any bundled font: '
                  + ' '.join(f'U+{c:04X}' for c in sorted(missing)))
    if failed:
        sys.exit(1)
    print(f'OK: all {len(used)} characters used by the app are in the fonts')


if __name__ == '__main__':
    if len(sys.argv) == 3 and sys.argv[1] == 'make':
        make(pathlib.Path(sys.argv[2]))
        check()
    elif len(sys.argv) == 2 and sys.argv[1] == 'check':
        check()
    else:
        sys.exit(__doc__)
