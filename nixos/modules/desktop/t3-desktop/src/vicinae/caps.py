import sys
from fontTools.ttLib import TTFont

src, out = sys.argv[1], sys.argv[2]
font = TTFont(src)
for table in font["cmap"].tables:
    if not table.isUnicode():
        continue
    cmap = table.cmap
    for cp in list(cmap):
        upper = chr(cp).upper()
        if len(upper) == 1 and ord(upper) != cp and ord(upper) in cmap:
            cmap[cp] = cmap[ord(upper)]
names = font["name"]
for rec in names.names:
    if rec.nameID in (1, 4, 16):
        rec.string = str(rec.toUnicode()).replace("Departure Mono", "Departure Mono Caps")
    elif rec.nameID == 6:
        rec.string = str(rec.toUnicode()).replace("DepartureMono", "DepartureMonoCaps")
font.save(out)
