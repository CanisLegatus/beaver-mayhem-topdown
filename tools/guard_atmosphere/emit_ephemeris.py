"""Convert the verified midsummer reference calculation into Godot data."""
import json
import sys

def row(value):
    if isinstance(value, list):
        return "[" + ",".join(map(row, value)) + "]"
    return f"{value:.9f}"

data = json.load(sys.stdin)
assert len(data) == 157
print("extends RefCounted")
print("## Astronomy Engine 2.1.19: 55.8N 38E 140m, 20 June 2026 20:00–09:00 MSK.")
print("## Five civil minutes per sample. See guard SCIENCE-CREDITS.txt.")
print("const EPHEMERIS := [")
for value in data:
    print(" " + row(value) + ",")
print("]")
