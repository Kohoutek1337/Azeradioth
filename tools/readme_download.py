#!/usr/bin/env python3
"""Point the README's download button at a version.  Usage: readme_download.py X.Y.Z [note]"""
import pathlib
import re
import sys

version = sys.argv[1]
note = sys.argv[2] if len(sys.argv) > 2 else ""
p = pathlib.Path(__file__).resolve().parent.parent / "README.md"
text = p.read_text(encoding="utf-8")
block = (
    "<!-- download:start -->\n"
    f"**[⬇ Download Azeradioth {version} (addon + helper)]"
    f"(https://github.com/Kohoutek1337/Azeradioth/releases/download/v{version}/v.{version}-Azeradioth-with-Helper.zip)**{note}\n\n"
    "[All versions and checksums](https://github.com/Kohoutek1337/Azeradioth/releases)\n"
    "<!-- download:end -->"
)
new = re.sub(r"<!-- download:start -->.*?<!-- download:end -->", block, text, flags=re.S)
p.write_text(new, encoding="utf-8")
