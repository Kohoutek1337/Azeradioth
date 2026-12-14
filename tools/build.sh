#!/usr/bin/env bash
# Builds the helper and both release ZIPs into ./dist.
#   dist/v.X.Y.Z-CozyTunes.zip              -> CurseForge (no .exe allowed there)
#   dist/v.X.Y.Z-CozyTunes-with-Helper.zip  -> GitHub Releases (helper inside the addon folder)
#   dist/CozyTunesHelper.exe, dist/SHA256SUMS.txt, dist/RELEASE_NOTES.md
# Needs: python3, zip, x86_64-w64-mingw32-gcc / windres (apt install gcc-mingw-w64-x86-64)
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION=$(python3 tools/set_version.py)
echo "Building CozyTunes $VERSION"

rm -rf build dist
mkdir -p build dist

# --- helper -------------------------------------------------------------
x86_64-w64-mingw32-windres helper/app.rc -O coff -o build/app.res.o
x86_64-w64-mingw32-gcc -municode -mwindows -Os -s -static \
  -Wall -Wextra -Wno-unused-parameter -Wno-missing-field-initializers \
  -ffunction-sections -fdata-sections -Wl,--gc-sections \
  helper/main.c build/app.res.o -o build/CozyTunesHelper.exe \
  -lgdi32 -luser32 -lshell32 -ladvapi32

# --- addon folder -------------------------------------------------------
cp -r addon/CozyTunes build/CozyTunes
cp CHANGELOG.md build/CozyTunes/CHANGELOG.md
python3 tools/placeholders.py build/CozyTunes/Media

(cd build && zip -qrX "../dist/v.${VERSION}-CozyTunes.zip" CozyTunes)
cp build/CozyTunesHelper.exe build/CozyTunes/Helper/
(cd build && zip -qrX "../dist/v.${VERSION}-CozyTunes-with-Helper.zip" CozyTunes)
cp build/CozyTunesHelper.exe dist/

python3 tools/changelog_section.py "$VERSION" > dist/RELEASE_NOTES.md
(cd dist && sha256sum CozyTunesHelper.exe *.zip > SHA256SUMS.txt)

echo "Done:"
ls -l dist
