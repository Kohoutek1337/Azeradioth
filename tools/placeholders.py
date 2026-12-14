#!/usr/bin/env python3
"""Create the empty image files the helper overwrites at runtime.

WoW only finds files that exist when the game starts, so every slot ships as an
empty 8x8 transparent TGA:
  np_00..59  now-playing atlas per second
  ia_00..59, ib_00..59  size channel (text width, track serial)
  chat_00..19  song line images for chat
"""
import pathlib
import sys

HEADER = bytes([0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 8, 0, 8, 0, 32, 8])
BLANK = HEADER + bytes(8 * 8 * 4)

media = pathlib.Path(sys.argv[1])
media.mkdir(parents=True, exist_ok=True)
for i in range(60):
    for prefix in ("np", "ia", "ib"):
        (media / f"{prefix}_{i:02d}.tga").write_bytes(BLANK)
for i in range(20):
    (media / f"chat_{i:02d}.tga").write_bytes(BLANK)
