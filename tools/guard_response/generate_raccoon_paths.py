#!/usr/bin/env python3
"""Rebuild or verify the small navigation lookup fields for the guard yard.

The immutable source samples come from the game's actual static guard colliders
at two body heights. This utility only computes reverse BFS and a conservative
shortcut mask from those samples; no external assets, no runtime dependency.
"""
from __future__ import annotations

import argparse
import base64
import math
from collections import deque
from pathlib import Path
import re
import zlib

ROOT = Path(__file__).resolve().parents[2]
STATE = ROOT / "scripts/jobs/guard_raccoon_state.gd"


def encoded(data: bytes) -> str:
    return base64.b64encode(zlib.compress(data, 9)).decode("ascii")


def fields(rows: list[str]) -> list[str]:
    width, height, spacing, x0, z0 = 51, 61, 0.30, -7.5, -18.3
    assert len(rows) == height and all(len(row) == width for row in rows)
    axis = [(1, 0), (0, 1), (-1, 0), (0, -1)]
    side_lanes = [-17.70, -17.10, -16.50, -15.90, -15.30]
    north_lanes = [-5.70, -3.90, -1.20, 0.60, 2.40, 3.30]
    goals = [(side * 7.2, z) for side in (-1, 1) for z in side_lanes]
    goals.extend((x, -17.7) for x in north_lanes)
    results = []
    for lane, (x, z) in enumerate(goals):
        c = round((x - x0) / spacing), round((z - z0) / spacing)
        assert rows[c[1]][c[0]] == ".", c
        data = bytearray([255] * (width * height))
        data[c[1] * width + c[0]] = 4
        queue = deque([c])
        while queue:
            x, y = queue.popleft()
            for i in range(4):
                direction = (lane + i) % 4
                dx, dy = axis[direction]
                nx, ny = x + dx, y + dy
                if not (0 <= nx < width and 0 <= ny < height):
                    continue
                if rows[ny][nx] != "." or data[ny * width + nx] != 255:
                    continue
                data[ny * width + nx] = (direction + 2) % 4
                queue.append((nx, ny))
        results.append(encoded(data))
    return results


def fine_mask(rows: list[str]) -> str:
    # Match the game's positive-index round-to-nearest and clamp.
    def clear(x: float, z: float) -> bool:
        ix = max(0, min(50, math.floor((x + 7.5) / 0.30 + 0.5)))
        iz = max(0, min(60, math.floor((z + 18.3) / 0.30 + 0.5)))
        return rows[iz][ix] == "."

    offsets = [(0, 0), (0.12, 0), (-0.12, 0), (0, 0.12), (0, -0.12)]
    data = bytearray()
    for j in range(241):
        z = -18.3 + j * 0.075
        for i in range(201):
            x = -7.5 + i * 0.075
            data.append(int(all(clear(x + dx, z + dz) for dx, dz in offsets)))
    return encoded(data)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true", help="update state constants")
    args = parser.parse_args()
    source = STATE.read_text()
    rows = re.findall(r'"([.#]{51})"', source)
    field_text = 'const YARD_ROUTE_FIELDS:=[\n' + ",\n".join(f' "{f}"' for f in fields(rows)) + "]"
    new_source = re.sub(r"const YARD_ROUTE_FIELDS:=\[.*?\]", field_text, source, flags=re.S)
    new_source = re.sub(r'const YARD_FINE_MASK:="[^"]*"', f'const YARD_FINE_MASK:="{fine_mask(rows)}"', new_source)
    if args.write:
        STATE.write_text(new_source)
    elif new_source != source:
        raise SystemExit("Navigation data mismatch; run --write after reviewing geometry.")
    print("Verified 16 route fields and 201x241 shortcut mask.")


if __name__ == "__main__":
    main()
