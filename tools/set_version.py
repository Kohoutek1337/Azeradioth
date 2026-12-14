#!/usr/bin/env python3
"""Write the version from ./VERSION into every file that carries it.

Usage: python3 tools/set_version.py [X.Y.Z]   (an argument also updates ./VERSION)
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent


def sub(path, pattern, repl):
    p = ROOT / path
    text = p.read_text(encoding="utf-8")
    new, n = re.subn(pattern, repl, text, count=1, flags=re.M)
    if n == 0:
        sys.exit(f"set_version: pattern not found in {path}: {pattern}")
    p.write_text(new, encoding="utf-8", newline="")


def main():
    if len(sys.argv) > 1:
        (ROOT / "VERSION").write_text(sys.argv[1].strip() + "\n", encoding="utf-8")
    version = (ROOT / "VERSION").read_text(encoding="utf-8").strip()
    m = re.fullmatch(r"(\d+)\.(\d+)\.(\d+)", version)
    if not m:
        sys.exit(f"set_version: VERSION must look like 1.2.3, got {version!r}")
    a, b, c = m.groups()

    sub("addon/Azeradioth/Azeradioth.toc", r"^## Version: .*$", f"## Version: {version}")
    sub("addon/Azeradioth/Azeradioth.lua", r"^-- Azeradioth \S+", f"-- Azeradioth {version}")
    sub("addon/Azeradioth/Azeradioth.lua", r'^local VERSION = "[^"]*"', f'local VERSION = "{version}"')
    (ROOT / "addon/Azeradioth/Helper/version.txt").write_text(version, encoding="utf-8")
    sub("helper/Cargo.toml", r'^version = "[^"]*"', f'version = "{version}"')
    sub("helper/app.rc", r"^FILEVERSION .*$", f"FILEVERSION {a},{b},{c},0")
    sub("helper/app.rc", r"^PRODUCTVERSION .*$", f"PRODUCTVERSION {a},{b},{c},0")
    sub("helper/app.rc", r'"FileVersion", "[^"]*"', f'"FileVersion", "{version}"')
    sub("helper/app.rc", r'"ProductVersion", "[^"]*"', f'"ProductVersion", "{version}"')
    sub("helper/app.manifest", r'name="Azeradioth.Helper" version="[^"]*"', f'name="Azeradioth.Helper" version="{a}.{b}.{c}.0"')
    print(version)


if __name__ == "__main__":
    main()
