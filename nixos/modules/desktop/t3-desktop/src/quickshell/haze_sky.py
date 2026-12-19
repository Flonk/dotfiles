#!/usr/bin/env python3
import json
import sys

data, out = sys.argv[1], sys.argv[2]
stars = []
for f in json.load(open(f"{data}/stars.6.json"))["features"]:
    mag = f["properties"]["mag"]
    ra, dec = f["geometry"]["coordinates"]
    if mag <= 4.2 and dec > -60:
        stars.append([round(ra % 360, 2), round(dec, 2), round(mag, 1)])
segments = []
for f in json.load(open(f"{data}/constellations.lines.json"))["features"]:
    for line in f["geometry"]["coordinates"]:
        for p, q in zip(line, line[1:]):
            if p[1] > -60 and q[1] > -60:
                segments.append([round(p[0] % 360, 2), round(p[1], 2), round(q[0] % 360, 2), round(q[1], 2)])
with open(out, "w") as fh:
    fh.write(".pragma library\n")
    fh.write("var stars = " + json.dumps(stars, separators=(",", ":")) + ";\n")
    fh.write("var lines = " + json.dumps(segments, separators=(",", ":")) + ";\n")
print(len(stars), "stars,", len(segments), "segments")
