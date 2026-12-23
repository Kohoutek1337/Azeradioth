#!/usr/bin/env python3
"""Which WoW Forever versions are live and on the test realm, from Blizzard's public patch servers
(the same ones the Battle.net app asks), and does the addon's TOC cover them?

  game_versions.py --show    print every WoW product the patch servers know, with versions
  game_versions.py --check   fail when the TOC's "## Interface" misses the live version;
                             warn when it misses the test realm's
"""
import pathlib, re, sys, urllib.request

SUMMARY = "https://us.version.battle.net/v2/summary"
VERSIONS = "https://us.version.battle.net/v2/products/{}/versions"
TOC = pathlib.Path(__file__).resolve().parent.parent / "addon/Azeradioth/Azeradioth.toc"

def get(url):
    with urllib.request.urlopen(url, timeout=20) as r:
        return r.read().decode("utf-8", "replace")

def products():
    out = []
    for line in get(SUMMARY).splitlines():
        if line.startswith("#") or "|" not in line or line.startswith("Product"):
            continue
        p = line.split("|")[0]
        if p.startswith("wow") and p not in out:
            out.append(p)
    return out

def version_of(product):
    """'1.60.1.71139' for the us region (or the first row)."""
    rows = [l.split("|") for l in get(VERSIONS.format(product)).splitlines() if "|" in l and not l.startswith(("#", "Region"))]
    for r in rows:
        if r[0] == "us":
            return r[5] if len(r) > 5 else None
    return rows[0][5] if rows and len(rows[0]) > 5 else None

def interface(v):
    a, b, c = (int(x) for x in v.split(".")[:3])
    return a * 10000 + b * 100 + c

def main():
    if "--show" in sys.argv:
        for p in products():
            try:
                print(f"{p:28} {version_of(p)}")
            except Exception as e:
                print(f"{p:28} ? ({e})")
        return
    toc = re.search(r"^## Interface:\s*(.+)$", TOC.read_text(encoding="utf-8"), re.M).group(1)
    have = {int(x) for x in re.findall(r"\d+", toc)}
    live, ptr = version_of("wow_forever"), version_of("wow_forever_ptr")
    print(f"TOC Interface: {toc.strip()} | live: {live} | test realm: {ptr}")
    if live and interface(live) not in have:
        print(f"::error::The TOC lacks the live game's interface {interface(live)} ({live}): the addon would show as out of date. Add it to '## Interface' in {TOC.name}.")
        sys.exit(1)
    if ptr and interface(ptr) not in have:
        print(f"::warning::The TOC lacks the test realm's interface {interface(ptr)} ({ptr}).")

if __name__ == "__main__":
    main()
