"""Extract Johnson V magnitude/B-V and J2000 coordinates, not synthetic stars.
Pass d3-celestial data/stars.6.json (blob e427a4dfd5e59dabfa6428944064d988eaae30f4).
See included BSD data notice and XHIP source in docs/guard-scientific-sky.md.
"""
import json,sys
def bv(s):
    try:
        return float(s)
    except (ValueError,TypeError):
        return .65

rows=[]
for row in json.load(open(sys.argv[1]))["features"]:
    p=row["properties"]
    if p["mag"]<5.4:
        rgb=bv(p.get("bv",None))
        rows.append([*row["geometry"]["coordinates"],p["mag"],rgb if rgb else .65])
print(json.dumps(rows, separators=(",",":")))
