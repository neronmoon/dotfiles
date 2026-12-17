#!/usr/bin/env python3
"""SF Pro Shell: SF Pro Text one weight lighter, for the Omarchy shell (quickshell).

The shell asks for bold everywhere (weights picked for JetBrains Mono); SF Pro Bold
is much heavier, and Qt picks the face itself, past fontconfig, so a fontconfig weight
rule can't soften it. This family maps the shell's weights onto lighter faces, as macOS
menus use Semibold: Regular -> Regular, Medium/DemiBold -> Medium, Bold -> Semibold.
Built from the installed apple-fonts package into ~/.local/share/fonts (not in git:
Apple's licence). Run by setup.sh; fontconfig maps the shell to it (49-zz-apple.conf).
"""
import os
from fontTools.ttLib import TTFont

SRC = "/usr/share/fonts/apple-fonts"
OUT = os.path.expanduser("~/.local/share/fonts/sf-pro-shell")
FAMILY = "SF Pro Shell"
# (source file, weight class, style name)
FACES = [
    ("SF-Pro-Text-Regular.otf", 400, "Regular"),
    ("SF-Pro-Text-Medium.otf", 500, "Medium"),
    ("SF-Pro-Text-Medium.otf", 600, "SemiBold"),
    ("SF-Pro-Text-Semibold.otf", 700, "Bold"),
]

os.makedirs(OUT, exist_ok=True)
for src, weight, style in FACES:
    f = TTFont(os.path.join(SRC, src))
    ps = (FAMILY + "-" + style).replace(" ", "")
    names = {1: FAMILY if style in ("Regular", "Bold") else f"{FAMILY} {style}",
             2: style if style in ("Regular", "Bold") else "Regular",
             3: ps, 4: f"{FAMILY} {style}", 6: ps, 16: FAMILY, 17: style}
    name = f["name"]
    for nid in (1, 2, 3, 4, 6, 16, 17, 21, 22):
        name.removeNames(nameID=nid)
    for nid, value in names.items():
        name.setName(value, nid, 3, 1, 0x409)
        name.setName(value, nid, 1, 0, 0)
    os2 = f["OS/2"]
    os2.usWeightClass = weight
    sel = os2.fsSelection & ~((1 << 0) | (1 << 5) | (1 << 6))
    sel |= (1 << 5) if style == "Bold" else (1 << 6) if style == "Regular" else 0
    os2.fsSelection = sel
    f["head"].macStyle = (f["head"].macStyle & ~1) | (1 if style == "Bold" else 0)
    if "CFF " in f:
        cff = f["CFF "].cff
        cff.fontNames = [ps]
        top = cff.topDictIndex[0]
        top.FamilyName, top.FullName, top.Weight = FAMILY, f"{FAMILY} {style}", style
    f.save(os.path.join(OUT, ps + ".otf"))
print("built", OUT)
