#!/usr/bin/env python3
"""Makes art/ui/fonts/GodseedSans.ttf, the interface's body letters, from Alegreya Sans Medium (SIL OFL 1.1,
github.com/huertatipografica/Alegreya-Sans, no reserved font name): Latin only, lining figures of one width as the
default, 14% larger on the same size number (its small letters are low beside Cinzel).
python3 tools/ui/make_font.py AlegreyaSans-Medium.ttf out.ttf      (needs fonttools)"""
import sys
from fontTools import subset
from fontTools.ttLib import TTFont

f = TTFont(sys.argv[1])
gsub, maps = f["GSUB"].table, {}
for fr in gsub.FeatureList.FeatureRecord:
    if fr.FeatureTag in ("lnum", "tnum"):
        for li in fr.Feature.LookupListIndex:
            for st in gsub.LookupList.Lookup[li].SubTable:
                st = getattr(st, "ExtSubTable", st)
                if hasattr(st, "mapping"):
                    maps.setdefault(fr.FeatureTag, {}).update(st.mapping)
cm = f.getBestCmap()
new = {}
for c in "0123456789":
    g = maps["lnum"].get(cm[ord(c)], cm[ord(c)])
    new[ord(c)] = maps["tnum"].get(g, g)
for t in f["cmap"].tables:
    if t.isUnicode():
        t.cmap.update({k: v for k, v in new.items() if k in t.cmap})
for r in f["name"].names:
    if r.nameID in (1, 3, 4, 6, 16):
        r.string = "Godseed Sans" if r.nameID != 6 else "GodseedSans"
f["head"].unitsPerEm = int(round(f["head"].unitsPerEm / 1.14))
o = subset.Options()
o.layout_features, o.name_IDs, o.notdef_outline = ["kern", "liga", "mark", "mkmk", "ccmp", "locl"], ["*"], True
s = subset.Subsetter(o)
s.populate(unicodes=list(range(0x20, 0x250)) + list(range(0x2010, 0x2040)) + [0x20AC, 0x2122, 0x2212, 0x2264, 0x2265])
s.subset(f)
f.save(sys.argv[2])
